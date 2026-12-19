--[[
	Barras de vida.

	  Propia (own): va encima de la barra de habilidades. Al recibir daño el relleno baja
	  al instante y una "barra fantasma" clara marca lo que se acaba de perder; se vacía
	  GHOST_DELAY segundos después del último golpe, así un combo se ve entero. Mientras
	  el personaje está aturdido aparece "ATURDIDO" encima.

	  Rival (arriba al centro): al pegarle a alguien muestra su héroe, nombre y vida (con
	  fantasma), siguiendo su vida en vivo. Se va TARGET_HIDE segundos después del último
	  golpe; si cae, muestra "K.O." antes de irse.

	  HealthBars.new(deps) -> { own: Frame } (own se ubica donde lo diga App)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Status = require(Shared:WaitForChild("Status"))

local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local OWN_HEIGHT = 16
local TARGET_WIDTH = 330
local TARGET_HEIGHT = 54
local TARGET_TOP = 8
local TARGET_HIDE = 4
local TARGET_HIDE_AFTER_KO = 1.4
local GHOST_DELAY = 0.45
local FILL = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GHOST = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local SLIDE = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

type Bar = {
	frame: Frame,
	fill: Frame,
	ghost: Frame,
	label: TextLabel,
	ratio: number,
	token: number,
}

local HealthBars = {}

local function healthColor(ratio: number): Color3
	local colors = Theme.Health
	if ratio > 0.5 then
		return colors.Mid:Lerp(colors.High, (ratio - 0.5) / 0.5)
	end
	return colors.Low:Lerp(colors.Mid, ratio / 0.5)
end

local function makeBar(props: { [string]: any }, textSize: number): Bar
	local frame = create("Frame", {
		BackgroundColor3 = Theme.Colors.Track,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, { Corner = Components.corner(4) })
	for key, value in props do
		(frame :: any)[key] = value
	end
	local ghost = create("Frame", {
		Name = "Ghost",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Ghost,
		BorderSizePixel = 0,
		Parent = frame,
	}, { Corner = Components.corner(4) })
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Health.High,
		BorderSizePixel = 0,
		Parent = frame,
	}, { Corner = Components.corner(4) })
	local label = Components.label({
		Name = "Amount",
		FontFace = Theme.Fonts.Bold,
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		ZIndex = 2,
		Parent = frame,
	})
	return { frame = frame, fill = fill, ghost = ghost, label = label, ratio = 1, token = 0 }
end

local function setHealth(bar: Bar, health: number, max: number, instant: boolean?)
	local ratio = math.clamp(health / math.max(max, 1), 0, 1)
	local previous = bar.ratio
	bar.ratio = ratio
	bar.token += 1
	bar.fill.BackgroundColor3 = healthColor(ratio)
	bar.label.Text = string.format("%d / %d", math.ceil(math.max(health, 0)), math.floor(max + 0.5))

	local size = UDim2.fromScale(ratio, 1)
	if instant then
		bar.fill.Size = size
		bar.ghost.Size = size
		return
	end
	TweenService:Create(bar.fill, FILL, { Size = size }):Play()
	if ratio >= previous then
		bar.ghost.Size = size -- al curarse no hay nada que marcar
		return
	end
	local token = bar.token
	task.delay(GHOST_DELAY, function()
		if bar.token == token then
			TweenService:Create(bar.ghost, GHOST, { Size = size }):Play()
		end
	end)
end

-- Barra propia ------------------------------------------------------------------------

local function makeOwn(width: number): Frame
	local player = Players.LocalPlayer
	local bar = makeBar({
		Name = "OwnHealth",
		Size = UDim2.fromOffset(width, OWN_HEIGHT),
	}, 11)
	bar.frame.ClipsDescendants = false -- "ATURDIDO" va por fuera, encima

	local stunned = Components.label({
		Name = "Stunned",
		Text = "ATURDIDO",
		FontFace = Theme.Fonts.Title,
		TextSize = 18,
		TextColor3 = Theme.Colors.Danger,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(200, 20),
		Visible = false,
		Parent = bar.frame,
	})

	local function onCharacterAdded(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		setHealth(bar, humanoid.Health, humanoid.MaxHealth, true)
		humanoid.HealthChanged:Connect(function(health)
			setHealth(bar, health, humanoid.MaxHealth)
		end)
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			setHealth(bar, humanoid.Health, humanoid.MaxHealth, true)
		end)
	end
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local isStunned = character ~= nil and Status.isStunned(character)
		stunned.Visible = isStunned
		if isStunned then
			stunned.Rotation = math.sin(os.clock() * 40) * 3
		end
	end)

	return bar.frame
end

-- Barra del rival ---------------------------------------------------------------------

local function makeTarget(parent: Instance, combat: any)
	local panel = create("Frame", {
		Name = "TargetHealth",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -TARGET_HEIGHT - 10),
		Size = UDim2.fromOffset(TARGET_WIDTH, TARGET_HEIGHT),
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = Theme.Transparency.Panel,
		BorderSizePixel = 0,
		Visible = false,
		Parent = parent,
	}, {
		Corner = Components.corner(8),
		Stroke = create("UIStroke", {
			Color = Theme.Colors.Stroke,
			Transparency = Theme.Transparency.Stroke,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
	local scale = create("UIScale", { Parent = panel })
	local name = Components.label({
		Name = "TargetName",
		FontFace = Theme.Fonts.Bold,
		Position = UDim2.fromOffset(56, 6),
		Size = UDim2.new(1, -66, 0, 18),
		Parent = panel,
	})
	local bar = makeBar({
		Name = "Bar",
		Position = UDim2.fromOffset(56, 30),
		Size = UDim2.new(1, -66, 0, 16),
		Parent = panel,
	}, 11)
	local knockout = Components.label({
		Name = "KnockOut",
		Text = "K.O.",
		FontFace = Theme.Fonts.Title,
		TextSize = 28,
		TextColor3 = Theme.Colors.Danger,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(80, 30),
		ZIndex = 3,
		Visible = false,
		Parent = panel,
	})
	local knockoutScale = create("UIScale", { Parent = knockout })

	local current: Model? = nil
	local tile: GuiObject? = nil
	local connections: { RBXScriptConnection } = {}
	local hideToken = 0
	local shown = false

	local function hide()
		if not shown then
			return
		end
		shown = false
		local tween = TweenService:Create(panel, SLIDE, { Position = UDim2.new(0.5, 0, 0, -TARGET_HEIGHT - 10) })
		tween.Completed:Once(function()
			if not shown then
				panel.Visible = false
			end
		end)
		tween:Play()
	end

	local function scheduleHide(seconds: number)
		hideToken += 1
		local token = hideToken
		task.delay(seconds, function()
			if token == hideToken then
				hide()
			end
		end)
	end

	local function show()
		if not shown then
			shown = true
			panel.Visible = true
			TweenService:Create(panel, SLIDE, { Position = UDim2.new(0.5, 0, 0, TARGET_TOP) }):Play()
		end
		Motion.pop(scale, 1.04)
	end

	local function bind(model: Model, humanoid: Humanoid)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		current = model

		local owner = Players:GetPlayerFromCharacter(model)
		local hero = if owner then Heroes.get(owner:GetAttribute(Config.HERO_ATTRIBUTE)) else nil
		if owner then
			name.Text = owner.DisplayName
		else
			name.Text = if humanoid.DisplayName ~= "" then humanoid.DisplayName else model.Name
		end
		if tile then
			tile:Destroy()
		end
		local newTile = Components.iconTile(
			if hero then hero.icon else Theme.Icons.Dummy,
			if hero then hero.color else Theme.Colors.Disabled,
			42
		)
		newTile.Position = UDim2.fromOffset(6, 6)
		newTile.Parent = panel
		tile = newTile

		knockout.Visible = false
		setHealth(bar, humanoid.Health, humanoid.MaxHealth, true)
		table.insert(
			connections,
			humanoid.HealthChanged:Connect(function(health)
				setHealth(bar, health, humanoid.MaxHealth)
			end)
		)
		table.insert(
			connections,
			humanoid.Died:Connect(function()
				knockout.Visible = true
				Motion.pop(knockoutScale, 2.2, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
				scheduleHide(TARGET_HIDE_AFTER_KO)
			end)
		)
		table.insert(
			connections,
			model.AncestryChanged:Connect(function()
				if not model:IsDescendantOf(game) and current == model then
					hide()
				end
			end)
		)
	end

	combat.hitConfirmed:Connect(function(target: Model)
		local humanoid = target:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		if target ~= current then
			bind(target, humanoid)
		end
		show()
		if humanoid.Health > 0 then
			scheduleHide(TARGET_HIDE)
		end
	end)
end

function HealthBars.new(deps: { top: Instance, width: number, combat: any? })
	if deps.combat then
		makeTarget(deps.top, deps.combat)
	end
	return {
		own = makeOwn(deps.width),
	}
end

return HealthBars

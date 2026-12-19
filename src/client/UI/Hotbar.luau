--[[
	Barra de habilidades inferior: nombre del héroe equipado, el dash, sus 4
	habilidades con la tecla asignada y el despertar con su barra de carga.

	Al pulsar la tecla (o tocar la casilla en móvil) se dispara `activated` con el
	número de habilidad (1-4) o "awaken". El sistema de combate se conecta a esa señal;
	la barra no ejecuta habilidades. Antes de dispararla le pregunta a `combat.canUse`
	para responder al instante: destello si sale, temblor en rojo si está en cooldown.

	Con `combat` (cooldown(casilla) -> restante, total) y `movement` (dashCooldown()),
	oscurece cada casilla en cooldown de abajo hacia arriba, muestra los segundos que
	faltan y destella cuando vuelve a estar lista.

	El despertar: cuando la barra se llena, el borde late, un brillo recorre la casilla
	y se dispara `awakenReady`. Mientras está activo, la barra se vacía con el tiempo
	que le queda.

	Hotbar.WIDTH es el ancho de la barra (para alinear otras piezas con ella).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local State = require(Shared:WaitForChild("State"))
local Status = require(Shared:WaitForChild("Status"))

local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sfx)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local MOVE_KEYS = { "keyMove1", "keyMove2", "keyMove3", "keyMove4" }
local DASH_WIDTH = 58
local SLOT_WIDTH = 78
local AWAKEN_WIDTH = 104
local SLOT_HEIGHT = 64
local SLOT_GAP = 6
local SLOT_PADDING_Y = 5
local SLOT_PADDING_X = 4
local BAR_WIDTH = DASH_WIDTH + SLOT_WIDTH * 4 + AWAKEN_WIDTH + SLOT_GAP * 5

local READY_FLASH = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PULSE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local SHINE = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, false, 0.5)

type Slot = {
	button: TextButton,
	scale: UIScale,
	keyLabel: TextLabel,
	nameLabel: TextLabel,
	cooldown: Frame,
	cooldownLabel: TextLabel,
	cooling: boolean, -- estaba en cooldown en el cuadro anterior
}

local Hotbar = {
	WIDTH = BAR_WIDTH,
}

-- Marco que cubre la casilla entera (se corre el padding).
local function overlay(props: { [string]: any }): Frame
	local defaults = {
		Position = UDim2.fromOffset(-SLOT_PADDING_X, -SLOT_PADDING_Y),
		Size = UDim2.new(1, SLOT_PADDING_X * 2, 1, SLOT_PADDING_Y * 2),
		BorderSizePixel = 0,
	}
	for key, value in props do
		defaults[key] = value
	end
	return create("Frame", defaults, { Corner = Components.corner(6) })
end

local function makeSlot(parent: Instance, order: number, width: number): Slot
	local button = create("TextButton", {
		Name = "Slot" .. order,
		Size = UDim2.fromOffset(width, SLOT_HEIGHT),
		BackgroundColor3 = Theme.Colors.SlotBackground,
		BackgroundTransparency = Theme.Transparency.Slot,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		Parent = parent,
	}, {
		Corner = Components.corner(6),
		Padding = Components.padding(SLOT_PADDING_Y, SLOT_PADDING_X),
	})
	local scale = create("UIScale", { Parent = button })
	local keyLabel = Components.label({
		Name = "Key",
		FontFace = Theme.Fonts.Bold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 16),
		Parent = button,
	})
	local nameLabel = Components.label({
		Name = "MoveName",
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Position = UDim2.fromOffset(0, 19),
		Size = UDim2.new(1, 0, 1, -19),
		Parent = button,
	})
	-- Sombra del cooldown: crece desde abajo; la altura se fija en cada cuadro.
	local cooldown = overlay({
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -SLOT_PADDING_X, 1, SLOT_PADDING_Y),
		Size = UDim2.new(1, SLOT_PADDING_X * 2, 0, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 2,
		Parent = button,
	})
	local cooldownLabel = Components.label({
		Name = "CooldownTime",
		FontFace = Theme.Fonts.Bold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Visible = false,
		ZIndex = 3,
		Parent = button,
	})
	return {
		button = button,
		scale = scale,
		keyLabel = keyLabel,
		nameLabel = nameLabel,
		cooldown = cooldown,
		cooldownLabel = cooldownLabel,
		cooling = false,
	}
end

function Hotbar.new(deps: { parent: Instance, heroes: any, settings: any, combat: any?, movement: any? })
	local heroes, settings, combat, movement = deps.heroes, deps.settings, deps.combat, deps.movement
	local player = Players.LocalPlayer
	local activated = State.Signal.new()
	local awakenReady = State.Signal.new()

	local root = create("Frame", {
		Name = "Hotbar",
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = deps.parent,
	}, {
		Layout = Components.list({
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})

	local title = Components.label({
		Name = "HeroName",
		FontFace = Theme.Fonts.Title,
		TextSize = 26,
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(BAR_WIDTH, 30),
		LayoutOrder = 1,
		Parent = root,
	})

	create("Frame", {
		Name = "Divider",
		Size = UDim2.fromOffset(BAR_WIDTH, 2),
		BackgroundColor3 = Theme.Colors.Text,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = root,
	}, {
		Fade = create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.3),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local slotRow = create("Frame", {
		Name = "Slots",
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = root,
	}, {
		Layout = Components.list({
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, SLOT_GAP),
		}),
	})

	local dashSlot = makeSlot(slotRow, 0, DASH_WIDTH)
	dashSlot.nameLabel.Text = "Dash"
	local slots: { Slot } = {}
	for i = 1, #MOVE_KEYS do
		slots[i] = makeSlot(slotRow, i, SLOT_WIDTH)
	end
	local awaken = makeSlot(slotRow, #MOVE_KEYS + 1, AWAKEN_WIDTH)
	awaken.nameLabel.FontFace = Theme.Fonts.Bold
	awaken.nameLabel.Size = UDim2.new(1, 0, 1, -27)

	local awakenStroke = create("UIStroke", {
		Color = Theme.Colors.Accent,
		Thickness = 2,
		Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = awaken.button,
	})
	-- Brillo que recorre la casilla con el despertar listo. ZIndex 0: debajo del texto.
	local shine = overlay({
		Name = "Shine",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 0,
		Parent = awaken.button,
	})
	local shineGradient = create("UIGradient", {
		Rotation = 25,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.6),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = shine,
	})
	local meter = create("Frame", {
		Name = "Meter",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Theme.Colors.Track,
		BorderSizePixel = 0,
		Parent = awaken.button,
	}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local meterFill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = meter,
	}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })

	-- Dibujo -----------------------------------------------------------------------

	local function render()
		local hero = Heroes.get(heroes.heroId:get())
		root.Visible = hero ~= nil and settings.get("showHotbar")
		if not hero then
			return
		end
		title.Text = Components.upper(hero.name)
		dashSlot.keyLabel.Text = Components.formatKey(settings.get("keyDash"))
		for i, slot in slots do
			slot.keyLabel.Text = Components.formatKey(settings.get(MOVE_KEYS[i]))
			slot.nameLabel.Text = hero.moves[i].name
		end
		awaken.keyLabel.Text = Components.formatKey(settings.get("keyAwaken"))
		awaken.nameLabel.Text = hero.awaken.name
		meterFill.BackgroundColor3 = hero.color
		awakenStroke.Color = hero.color
	end

	-- Despertar ----------------------------------------------------------------------

	local ready = false
	local awakenActive = false
	local started = false -- el primer dibujo no anuncia nada
	local pulse = TweenService:Create(awakenStroke, PULSE, { Transparency = 0.75 })
	local shineTween = TweenService:Create(shineGradient, SHINE, { Offset = Vector2.new(1, 0) })

	local function setReady(value: boolean)
		if value == ready then
			return
		end
		ready = value
		shine.Visible = value
		if value then
			awakenStroke.Transparency = 0
			pulse:Play()
			shineGradient.Offset = Vector2.new(-1, 0)
			shineTween:Play()
			if started then
				Motion.pop(awaken.scale, 1.25)
				awakenReady:Fire()
			end
		else
			pulse:Cancel()
			shineTween:Cancel()
			awakenStroke.Transparency = if awakenActive then 0 else 1
		end
	end

	local function renderMeter()
		if awakenActive then
			return -- mientras dura, la barra muestra el tiempo que queda
		end
		local value = player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
		local alpha = if typeof(value) == "number" then math.clamp(value / 100, 0, 1) else 0
		TweenService:Create(meterFill, Theme.Tween.Normal, { Size = UDim2.fromScale(alpha, 1) }):Play()
		setReady(alpha >= 1)
	end

	local function updateAwaken()
		local character = player.Character
		local endsAt = character and character:GetAttribute(Status.AWAKEN_END)
		local remaining = if typeof(endsAt) == "number" then endsAt - Workspace:GetServerTimeNow() else 0
		local active = remaining > 0
		if active ~= awakenActive then
			awakenActive = active
			if active then
				setReady(false)
				awakenStroke.Transparency = 0
			else
				awakenStroke.Transparency = 1
				renderMeter()
			end
		end
		if active then
			meterFill.Size = UDim2.fromScale(math.clamp(remaining / Config.AWAKEN_DURATION, 0, 1), 1)
		end
	end

	heroes.heroId.changed:Connect(function()
		-- Los cooldowns son por héroe: que el cambio no se confunda con "habilidad lista".
		for _, slot in slots do
			slot.cooling = false
		end
		render()
	end)
	for _, id in { "showHotbar", "keyAwaken", "keyDash", table.unpack(MOVE_KEYS) } do
		settings.observe(id, render)
	end
	player:GetAttributeChangedSignal(Config.AWAKEN_ATTRIBUTE):Connect(renderMeter)
	renderMeter()
	started = true

	-- Activación -------------------------------------------------------------------

	local function deny(slot: Slot)
		Motion.flash(slot.button, Theme.Colors.Danger, Theme.Colors.SlotBackground)
		Motion.wobble(slot.button, 7)
		Sfx.play("Denied")
	end

	local function activate(index: number | string, slot: Slot)
		local hero = Heroes.get(heroes.heroId:get())
		if not hero then
			return
		end
		local availability = if combat then combat.canUse(index) else "ok"
		if availability == "ok" then
			Motion.flash(slot.button, hero.color, Theme.Colors.SlotBackground)
			Motion.pop(slot.scale, 0.88)
		elseif availability == "cooldown" then
			deny(slot)
		end
		activated:Fire(index)
	end

	for i, slot in slots do
		slot.button.Activated:Connect(function()
			activate(i, slot)
		end)
	end
	awaken.button.Activated:Connect(function()
		activate("awaken", awaken)
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or settings.capturing:get() then
			return
		end
		local key = input.KeyCode.Name
		for i, id in MOVE_KEYS do
			if settings.get(id) == key then
				activate(i, slots[i])
				return
			end
		end
		if settings.get("keyAwaken") == key then
			activate("awaken", awaken)
		end
	end)

	-- El dash lo maneja MovementController (también su tecla); acá solo se refleja.
	if movement then
		dashSlot.button.Activated:Connect(movement.dash)
		movement.dashing.changed:Connect(function(dashing)
			if dashing then
				Motion.flash(dashSlot.button, Theme.Colors.Text, Theme.Colors.SlotBackground)
				Motion.pop(dashSlot.scale, 0.88)
			end
		end)
	end

	-- Cooldowns ----------------------------------------------------------------------

	local function readyFlash(slot: Slot, sound: boolean)
		Motion.flash(slot.button, Theme.Colors.Text, Theme.Colors.SlotBackground, READY_FLASH)
		Motion.pop(slot.scale, 1.15)
		if sound then
			Sfx.play("Ready")
		end
	end

	local function updateCooldown(slot: Slot, remaining: number, total: number, sound: boolean)
		local active = remaining > 0 and total > 0
		slot.cooldown.Visible = active
		slot.cooldownLabel.Visible = active
		if active then
			slot.cooldown.Size = UDim2.new(1, SLOT_PADDING_X * 2, 0, SLOT_HEIGHT * remaining / total)
			slot.cooldownLabel.Text = if remaining >= 1
				then tostring(math.ceil(remaining))
				else string.format("%.1f", remaining)
		elseif slot.cooling then
			readyFlash(slot, sound)
		end
		slot.cooling = active
	end

	RunService.RenderStepped:Connect(function()
		updateAwaken()
		if not root.Visible then
			return
		end
		if combat then
			for i, slot in slots do
				local remaining, total = combat.cooldown(i)
				updateCooldown(slot, remaining, total, true)
			end
		end
		if movement then
			local remaining, total = movement.dashCooldown()
			updateCooldown(dashSlot, remaining, total, false)
		end
	end)

	return {
		root = root,
		activated = activated,
		awakenReady = awakenReady,
	}
end

return Hotbar

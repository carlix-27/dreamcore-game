--[[
	Barra de habilidades inferior: nombre del héroe equipado, sus 4 habilidades
	con la tecla asignada y el despertar con su barra de carga.

	Al pulsar la tecla (o tocar la casilla en móvil) la casilla destella y se
	dispara `activated` con el número de habilidad (1-4) o "awaken". El sistema
	de combate se conecta a esa señal; la barra no ejecuta habilidades.

	Si recibe `combat` (con cooldown(casilla) -> restante, total), oscurece cada
	casilla en cooldown de abajo hacia arriba y muestra los segundos que faltan.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local State = require(Shared:WaitForChild("State"))

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local MOVE_KEYS = { "keyMove1", "keyMove2", "keyMove3", "keyMove4" }
local SLOT_WIDTH = 78
local AWAKEN_WIDTH = 104
local SLOT_HEIGHT = 64
local SLOT_GAP = 6
local SLOT_PADDING_Y = 5
local SLOT_PADDING_X = 4
local BAR_WIDTH = SLOT_WIDTH * 4 + AWAKEN_WIDTH + SLOT_GAP * 4

type Slot = {
	button: TextButton,
	keyLabel: TextLabel,
	nameLabel: TextLabel,
	cooldown: Frame,
	cooldownLabel: TextLabel,
}

local Hotbar = {}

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
	-- Sombra del cooldown: crece desde abajo. Se corre el padding de la casilla para
	-- cubrirla entera; la altura se fija en cada cuadro.
	local cooldown = create("Frame", {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -SLOT_PADDING_X, 1, SLOT_PADDING_Y),
		Size = UDim2.new(1, SLOT_PADDING_X * 2, 0, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
		Parent = button,
	}, { Corner = Components.corner(6) })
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
		keyLabel = keyLabel,
		nameLabel = nameLabel,
		cooldown = cooldown,
		cooldownLabel = cooldownLabel,
	}
end

function Hotbar.new(deps: { parent: Instance, heroes: any, settings: any, combat: any? })
	local heroes, settings, combat = deps.heroes, deps.settings, deps.combat
	local player = Players.LocalPlayer
	local activated = State.Signal.new()

	local root = create("Frame", {
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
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
		for i, slot in slots do
			slot.keyLabel.Text = Components.formatKey(settings.get(MOVE_KEYS[i]))
			slot.nameLabel.Text = hero.moves[i].name
		end
		awaken.keyLabel.Text = Components.formatKey(settings.get("keyAwaken"))
		awaken.nameLabel.Text = hero.awaken.name
		meterFill.BackgroundColor3 = hero.color
		awakenStroke.Color = hero.color
	end

	local function renderMeter()
		local value = player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
		local alpha = if typeof(value) == "number" then math.clamp(value / 100, 0, 1) else 0
		TweenService:Create(meterFill, Theme.Tween.Normal, { Size = UDim2.fromScale(alpha, 1) }):Play()
		awakenStroke.Transparency = if alpha >= 1 then 0 else 1 -- borde encendido: despertar listo
	end

	heroes.heroId.changed:Connect(render)
	for _, id in { "showHotbar", "keyAwaken", table.unpack(MOVE_KEYS) } do
		settings.observe(id, render)
	end
	player:GetAttributeChangedSignal(Config.AWAKEN_ATTRIBUTE):Connect(renderMeter)
	renderMeter()

	-- Activación -------------------------------------------------------------------

	local function activate(slot: number | string, button: TextButton)
		local hero = Heroes.get(heroes.heroId:get())
		if not hero then
			return
		end
		button.BackgroundColor3 = hero.color
		TweenService:Create(button, Theme.Tween.Normal, { BackgroundColor3 = Theme.Colors.SlotBackground }):Play()
		activated:Fire(slot)
	end

	for i, slot in slots do
		slot.button.Activated:Connect(function()
			activate(i, slot.button)
		end)
	end
	awaken.button.Activated:Connect(function()
		activate("awaken", awaken.button)
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or settings.capturing:get() then
			return
		end
		local key = input.KeyCode.Name
		for i, id in MOVE_KEYS do
			if settings.get(id) == key then
				activate(i, slots[i].button)
				return
			end
		end
		if settings.get("keyAwaken") == key then
			activate("awaken", awaken.button)
		end
	end)

	-- Cooldowns ----------------------------------------------------------------------

	if combat then
		RunService.RenderStepped:Connect(function()
			if not root.Visible then
				return
			end
			for i, slot in slots do
				local remaining, total = combat.cooldown(i)
				local active = remaining > 0 and total > 0
				slot.cooldown.Visible = active
				slot.cooldownLabel.Visible = active
				if active then
					slot.cooldown.Size = UDim2.new(1, SLOT_PADDING_X * 2, 0, SLOT_HEIGHT * remaining / total)
					slot.cooldownLabel.Text = if remaining >= 1
						then tostring(math.ceil(remaining))
						else string.format("%.1f", remaining)
				end
			end
		end)
	end

	return {
		root = root,
		activated = activated,
	}
end

return Hotbar

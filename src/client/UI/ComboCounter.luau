--[[
	Contador de combo, a la izquierda de la pantalla.

	  combo.add(daño) -> golpes   suma un golpe no bloqueado y devuelve cuántos lleva el combo

	Se muestra desde el segundo golpe. Cada golpe lo hace rebotar; al pasar un tramo de
	Theme.Combo cambia de color y muestra su título ("¡BRUTAL!"...). Una barrita marca
	cuánto queda para seguir el combo: si pasan Config.COMBO_WINDOW segundos sin golpes,
	termina, queda un momento y se desvanece.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local WIDTH = 240
local TIMER_WIDTH = 130
local HOLD_AFTER_END = 0.8 -- segundos que queda el resumen al terminar

local ComboCounter = {}

local function tierFor(hits: number): number
	local index = 1
	for i, tier in Theme.Combo do
		if hits >= tier.hits then
			index = i
		end
	end
	return index
end

function ComboCounter.new(deps: { parent: Instance })
	local root = create("Frame", {
		Name = "ComboCounter",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 28, 0.45, 0),
		Size = UDim2.fromOffset(WIDTH, 132),
		BackgroundTransparency = 1,
		Parent = deps.parent,
	})
	local scale = create("UIScale", { Parent = root })

	local title = Components.label({
		Name = "Title",
		FontFace = Theme.Fonts.Title,
		TextSize = 24,
		TextStrokeTransparency = 0.4,
		Size = UDim2.new(1, 0, 0, 26),
		Parent = root,
	})
	local count = Components.label({
		Name = "Count",
		FontFace = Theme.Fonts.Title,
		TextSize = 64,
		TextStrokeTransparency = 0.3,
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 64),
		Parent = root,
	})
	local hitsLabel = Components.label({
		Name = "Hits",
		Text = "GOLPES",
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextStrokeTransparency = 0.5,
		Position = UDim2.fromOffset(4, 88),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = root,
	})
	local damageLabel = Components.label({
		Name = "Damage",
		TextSize = Theme.TextSize.Small + 1,
		TextColor3 = Theme.Colors.TextMuted,
		TextStrokeTransparency = 0.6,
		Position = UDim2.fromOffset(4, 105),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = root,
	})
	local timer = create("Frame", {
		Name = "Timer",
		Position = UDim2.fromOffset(4, 125),
		Size = UDim2.fromOffset(TIMER_WIDTH, 3),
		BackgroundColor3 = Theme.Colors.Text,
		BorderSizePixel = 0,
		Parent = root,
	}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })

	local parts = { title, count, hitsLabel, damageLabel, timer }
	Motion.fade(parts, false)
	local shown = false

	local hits = 0
	local total = 0
	local lastHitAt = -math.huge
	local tier = 0
	local token = 0

	local function setShown(value: boolean, info: TweenInfo?)
		if shown ~= value then
			shown = value
			Motion.fade(parts, value, info)
		end
	end

	local function render(tierChanged: boolean)
		local current = Theme.Combo[tier]
		count.Text = tostring(hits)
		count.TextColor3 = current.color
		hitsLabel.TextColor3 = current.color
		timer.BackgroundColor3 = current.color
		damageLabel.Text = string.format("%d de daño", math.floor(total + 0.5))
		if tierChanged then
			title.Text = current.title or ""
			title.TextColor3 = current.color
		end
		setShown(true)
		Motion.pop(scale, if tierChanged then 1.6 else 1.25)
	end

	local function finish()
		local finished = token
		task.delay(HOLD_AFTER_END, function()
			if token == finished then
				setShown(false, Theme.Tween.Fade)
			end
		end)
	end

	RunService.RenderStepped:Connect(function()
		if not shown then
			return
		end
		local remaining = math.max(Config.COMBO_WINDOW - (os.clock() - lastHitAt), 0)
		timer.Size = UDim2.fromOffset(TIMER_WIDTH * remaining / Config.COMBO_WINDOW, 3)
	end)

	local combo = {}

	function combo.add(damage: number): number
		local now = os.clock()
		if now - lastHitAt > Config.COMBO_WINDOW then
			-- Combo nuevo: el resumen del anterior se va si todavía estaba en pantalla.
			hits, total, tier = 0, 0, 0
			setShown(false)
		end
		hits += 1
		total += damage
		lastHitAt = now
		token += 1
		local current = token

		if hits >= Theme.Combo[1].hits then
			local newTier = tierFor(hits)
			local changed = newTier ~= tier
			tier = newTier
			render(changed)
		end
		task.delay(Config.COMBO_WINDOW, function()
			if token == current then
				finish()
			end
		end)
		return hits
	end

	return combo
end

return ComboCounter

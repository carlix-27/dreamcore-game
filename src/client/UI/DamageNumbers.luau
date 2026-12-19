--[[
	Números de daño sobre los golpes que confirma el servidor.

	  DamageNumbers.show(objetivo, daño, info, colorDelHéroe?)

	Cuanto más daño, más grande el número. Entran con un "pop", suben y se desvanecen.
	  - Bloqueado: gris, chico, con "BLOQUEADO".
	  - Guardia rota: con "¡GUARDIA ROTA!".
	  - Con el despertar activo: del color del héroe.
	  - Golpe que derriba: rojo, con "K.O.".
]]
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

export type HitInfo = {
	blocked: boolean,
	guardBreak: boolean,
	awakened: boolean,
	knockout: boolean,
}

local LIFETIME = 0.9
local RISE = 2.5
local MIN_SIZE = 20
local MAX_SIZE = 44
local BIG_DAMAGE = 25 -- desde este daño el número tiene el tamaño máximo
local HEAVY_COLOR = Color3.fromRGB(255, 140, 50)
local POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local DamageNumbers = {}

function DamageNumbers.show(target: Model, damage: number, info: HitInfo, heroColor: Color3?)
	local adornee = target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")
	if not (adornee and adornee:IsA("BasePart")) then
		return
	end

	local weight = math.clamp(damage / BIG_DAMAGE, 0, 1)
	local size = if info.blocked then MIN_SIZE else math.floor(MIN_SIZE + (MAX_SIZE - MIN_SIZE) * weight)
	local color = Theme.Colors.Accent
	local tag = nil
	if info.knockout then
		color, tag = Theme.Colors.Danger, "K.O."
	elseif info.blocked then
		color, tag = Theme.Colors.TextMuted, "BLOQUEADO"
	elseif info.guardBreak then
		color, tag = HEAVY_COLOR, "¡GUARDIA ROTA!"
	elseif info.awakened and heroColor then
		color = heroColor
	elseif weight >= 0.6 then
		color = HEAVY_COLOR
	end

	local offset = Vector3.new((math.random() - 0.5) * 2.4, 2, 0)
	local gui = create("BillboardGui", {
		Name = "DamageNumber",
		Adornee = adornee,
		Size = UDim2.fromOffset(200, 80),
		StudsOffset = offset,
		AlwaysOnTop = true,
		LightInfluence = 0,
	})
	local holder = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local scale = create("UIScale", { Parent = holder })
	local labels = {
		create("TextLabel", {
			Name = "Amount",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.62),
			Size = UDim2.new(1, 0, 0, size + 4),
			FontFace = Theme.Fonts.Title,
			TextSize = size,
			TextColor3 = color,
			TextStrokeTransparency = 0.3,
			Text = tostring(math.floor(damage + 0.5)),
			Parent = holder,
		}),
	}
	if tag then
		table.insert(
			labels,
			create("TextLabel", {
				Name = "Tag",
				BackgroundTransparency = 1,
				Position = UDim2.fromScale(0, 0.62),
				Size = UDim2.new(1, 0, 0, 16),
				FontFace = Theme.Fonts.Bold,
				TextSize = 13,
				TextColor3 = color,
				TextStrokeTransparency = 0.4,
				Text = tag,
				Parent = holder,
			})
		)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	Motion.pop(scale, if info.knockout or weight >= 0.6 then 0.2 else 0.5, POP)
	local rise = TweenInfo.new(LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffset = offset + Vector3.new(0, RISE, 0) }):Play()
	-- Se queda nítido la primera mitad y después se desvanece.
	local fade = TweenInfo.new(LIFETIME * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, LIFETIME * 0.5)
	for _, label in labels do
		TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	Debris:AddItem(gui, LIFETIME)
end

return DamageNumbers

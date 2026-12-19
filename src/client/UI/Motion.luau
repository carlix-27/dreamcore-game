--[[
	Animaciones cortas de feedback que comparten varios módulos.

	  Motion.pop(uiScale, desde)        salta a `desde` y vuelve a 1 pasándose un poco
	  Motion.wobble(gui, grados)        tiembla rotando (sirve dentro de un UIListLayout)
	  Motion.flash(gui, color, base)    pinta el fondo de `color` y vuelve a `base`
	  Motion.fade(objetos, visible, info) muestra u oculta fondos, textos y bordes a la vez
]]
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local WOBBLE_STEP = TweenInfo.new(0.045, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local INSTANT = TweenInfo.new(0)

local wobbling: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any

local Motion = {}

function Motion.pop(scale: UIScale, from: number, info: TweenInfo?)
	scale.Scale = from
	TweenService:Create(scale, info or Theme.Tween.Pop, { Scale = 1 }):Play()
end

function Motion.wobble(gui: GuiObject, degrees: number)
	local token = (wobbling[gui] or 0) + 1
	wobbling[gui] = token
	task.spawn(function()
		for _, factor in { 1, -1, 0.6, -0.6, 0.25, 0 } do
			if wobbling[gui] ~= token then
				return
			end
			local tween = TweenService:Create(gui, WOBBLE_STEP, { Rotation = degrees * factor })
			tween:Play()
			tween.Completed:Wait()
		end
	end)
end

function Motion.flash(gui: GuiObject, color: Color3, base: Color3, info: TweenInfo?)
	gui.BackgroundColor3 = color
	TweenService:Create(gui, info or Theme.Tween.Normal, { BackgroundColor3 = base }):Play()
end

-- Transparencias "visibles" de cada objeto, guardadas la primera vez que se ve.
local shown: { [Instance]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

local FADE_PROPERTIES = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "TextTransparency", "TextStrokeTransparency", "BackgroundTransparency" },
	TextButton = { "TextTransparency", "BackgroundTransparency" },
	ImageLabel = { "ImageTransparency", "BackgroundTransparency" },
	UIStroke = { "Transparency" },
}

-- Muestra (visible = true) u oculta todos los objetos a la vez, recordando la transparencia
-- original de cada uno para volver a ella. Sin `info`, el cambio es instantáneo.
-- La primera llamada sobre un objeto toma sus transparencias de ese momento como las
-- "visibles": conviene crearlo visible y ocultarlo enseguida con fade(objetos, false).
function Motion.fade(objects: { Instance }, visible: boolean, info: TweenInfo?)
	for _, object in objects do
		local properties = FADE_PROPERTIES[object.ClassName]
		if not properties then
			continue
		end
		local original = shown[object]
		if not original then
			original = {}
			for _, property in properties do
				original[property] = (object :: any)[property]
			end
			shown[object] = original
		end
		local goal = {}
		for _, property in properties do
			goal[property] = if visible then original[property] else 1
		end
		if not info then
			for property, value in goal do
				(object :: any)[property] = value
			end
		end
		-- Siempre con un tween (aunque sea instantáneo): así se cancela uno anterior que
		-- siga en curso y que, si no, pisaría el valor.
		TweenService:Create(object, info or INSTANT, goal):Play()
	end
end

return Motion

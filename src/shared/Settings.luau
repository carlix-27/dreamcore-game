--[[
	Esquema de ajustes del jugador: qué ajustes existen, su tipo, valor por
	defecto y límites. Lo usan:
	  - el cliente, para dibujar el menú de ajustes y aplicar los valores;
	  - el servidor, para validar lo que manda el cliente antes de guardarlo.

	Para agregar un ajuste alcanza con sumarlo a una sección. Tipos:
	  toggle  -> boolean
	  slider  -> number entre min y max, redondeado a step
	  keybind -> nombre de un Enum.KeyCode ("Q", "One", "ButtonX"...)
	  choice  -> uno de los textos de options
]]

export type Kind = "toggle" | "slider" | "keybind" | "choice"

export type Setting = {
	id: string,
	label: string,
	kind: Kind,
	default: any,
	-- slider
	min: number?,
	max: number?,
	step: number?,
	suffix: string?,
	-- choice
	options: { string }?,
}

export type Section = {
	id: string,
	title: string,
	items: { Setting },
}

export type Values = { [string]: any }

local sections: { Section } = {
	{
		id = "gameplay",
		title = "Jugabilidad",
		items = {
			{ id = "autoRun", label = "Correr automáticamente", kind = "toggle", default = false },
			{ id = "autoSkipEmote", label = "Omitir automáticamente el emote", kind = "toggle", default = false },
			{ id = "disableFriendAttacks", label = "Desactivar ataques a amigos", kind = "toggle", default = true },
			{ id = "damageNumbers", label = "Mostrar números de daño", kind = "toggle", default = true },
		},
	},
	{
		id = "controls",
		title = "Controles",
		items = {
			{ id = "keyMove1", label = "Habilidad 1", kind = "keybind", default = "One" },
			{ id = "keyMove2", label = "Habilidad 2", kind = "keybind", default = "Two" },
			{ id = "keyMove3", label = "Habilidad 3", kind = "keybind", default = "Three" },
			{ id = "keyMove4", label = "Habilidad 4", kind = "keybind", default = "Four" },
			{ id = "keyAwaken", label = "Despertar", kind = "keybind", default = "G" },
			{ id = "keyDash", label = "Dash", kind = "keybind", default = "Q" },
			{ id = "keyBlock", label = "Bloquear", kind = "keybind", default = "F" },
		},
	},
	{
		id = "camera",
		title = "Cámara y gráficos",
		items = {
			{
				id = "fieldOfView",
				label = "Campo de visión",
				kind = "slider",
				default = 70,
				min = 60,
				max = 110,
				step = 1,
				suffix = "°",
			},
			{ id = "cameraShake", label = "Sacudida de cámara", kind = "toggle", default = true },
			{
				id = "effectsQuality",
				label = "Calidad de efectos",
				kind = "choice",
				default = "Alta",
				options = { "Baja", "Media", "Alta" },
			},
		},
	},
	{
		id = "interface",
		title = "Interfaz",
		items = {
			{
				id = "uiScale",
				label = "Escala de la interfaz",
				kind = "slider",
				default = 100,
				min = 70,
				max = 130,
				step = 5,
				suffix = "%",
			},
			{ id = "showHotbar", label = "Mostrar barra de habilidades", kind = "toggle", default = true },
			-- Viñeta roja al recibir daño y destellos de pantalla completa (despertar, K.O.).
			{ id = "screenFlashes", label = "Destellos de pantalla", kind = "toggle", default = true },
		},
	},
	{
		id = "audio",
		title = "Audio",
		items = {
			{
				id = "musicVolume",
				label = "Volumen de la música",
				kind = "slider",
				default = 50,
				min = 0,
				max = 100,
				step = 5,
				suffix = "%",
			},
			{
				id = "sfxVolume",
				label = "Volumen de los efectos",
				kind = "slider",
				default = 80,
				min = 0,
				max = 100,
				step = 5,
				suffix = "%",
			},
		},
	},
}

-- Teclas que no se pueden asignar: las usa Roblox (menú, chat, consola, lista de jugadores...).
local RESERVED_KEYS = {
	Unknown = true,
	Escape = true,
	Slash = true,
	Tab = true,
	Backquote = true,
	F9 = true,
	F11 = true,
	LeftSuper = true,
	RightSuper = true,
	ButtonStart = true,
	ButtonSelect = true,
}

local byId: { [string]: Setting } = {}
for _, section in sections do
	for _, setting in section.items do
		assert(byId[setting.id] == nil, "Ajuste duplicado: " .. setting.id)
		byId[setting.id] = setting
	end
end

local function isAssignableKey(name: string): boolean
	if RESERVED_KEYS[name] then
		return false
	end
	local ok, keyCode = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return ok and keyCode ~= nil
end

local Settings = {
	sections = sections,
	byId = byId,
}

-- Devuelve el valor saneado para ese ajuste, o nil si el valor no se puede usar.
function Settings.clean(id: string, value: any): any
	local setting = byId[id]
	if not setting then
		return nil
	end

	if setting.kind == "toggle" then
		return if typeof(value) == "boolean" then value else nil
	elseif setting.kind == "slider" then
		if typeof(value) ~= "number" or value ~= value then -- value ~= value descarta NaN
			return nil
		end
		local min = setting.min :: number
		local max = setting.max :: number
		local step = setting.step or 1
		local snapped = min + math.floor((value - min) / step + 0.5) * step
		return math.clamp(snapped, min, max)
	elseif setting.kind == "keybind" then
		return if typeof(value) == "string" and isAssignableKey(value) then value else nil
	elseif setting.kind == "choice" then
		local options = setting.options :: { string }
		return if typeof(value) == "string" and table.find(options, value) then value else nil
	end
	return nil
end

function Settings.defaults(): Values
	local values = {}
	for id, setting in byId do
		values[id] = setting.default
	end
	return values
end

-- Combina datos sin validar (DataStore, red) con los defaults. Las claves desconocidas se descartan.
function Settings.sanitize(raw: any): Values
	local values = Settings.defaults()
	if typeof(raw) ~= "table" then
		return values
	end
	for id in byId do
		local clean = Settings.clean(id, raw[id])
		if clean ~= nil then
			values[id] = clean
		end
	end
	return values
end

return Settings

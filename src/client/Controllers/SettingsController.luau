--[[
	Ajustes del jugador local. Hay un Value por cada ajuste de Settings.sections;
	la UI y los sistemas del juego leen y observan esos valores.

	  get(id) / observe(id, fn) / set(id, valor) / reset()
	  load():     trae los ajustes guardados del servidor (bloquea hasta que responde).
	  capturing:  Value en true mientras el menú espera una tecla para reasignar, para
	              que esa pulsación no active nada más.

	Los cambios se envían al servidor agrupados, SETTINGS_SAVE_DELAY segundos
	después del último.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Settings = require(Shared:WaitForChild("Settings"))
local State = require(Shared:WaitForChild("State"))

local saveRemote = Remotes.get("SaveSettings") :: RemoteEvent
local getRemote = Remotes.get("GetSettings") :: RemoteFunction

local values: { [string]: State.Value } = {}
for id, setting in Settings.byId do
	values[id] = State.Value.new(setting.default)
end

local saveToken = 0

local function snapshot(): Settings.Values
	local data = {}
	for id, value in values do
		data[id] = value:get()
	end
	return data
end

local function scheduleSave()
	saveToken += 1
	local token = saveToken
	task.delay(Config.SETTINGS_SAVE_DELAY, function()
		if token == saveToken then
			saveRemote:FireServer(snapshot())
		end
	end)
end

local function getValue(id: string): State.Value
	local value = values[id]
	assert(value, "Ajuste desconocido: " .. tostring(id))
	return value
end

local SettingsController = {
	capturing = State.Value.new(false),
}

function SettingsController.get(id: string): any
	return getValue(id):get()
end

function SettingsController.observe(id: string, callback: (any) -> ()): State.Connection
	return getValue(id):observe(callback)
end

-- Cambia un ajuste. Devuelve false si el valor no es válido (por ejemplo, una tecla reservada).
function SettingsController.set(id: string, value: any): boolean
	local clean = Settings.clean(id, value)
	if clean == nil then
		return false
	end

	local target = getValue(id)
	if target:get() == clean then
		return true
	end

	if Settings.byId[id].kind == "keybind" then
		-- Si la tecla ya la usa otra acción, las dos intercambian teclas.
		local previous = target:get()
		for otherId, other in values do
			if otherId ~= id and Settings.byId[otherId].kind == "keybind" and other:get() == clean then
				other:set(previous)
			end
		end
	end

	target:set(clean)
	scheduleSave()
	return true
end

function SettingsController.reset()
	for id, setting in Settings.byId do
		values[id]:set(setting.default)
	end
	scheduleSave()
end

function SettingsController.load()
	local ok, data = pcall(getRemote.InvokeServer, getRemote)
	if not ok then
		warn("[Settings] No se pudieron cargar los ajustes guardados:", data)
		return
	end
	for id, value in Settings.sanitize(data) do
		values[id]:set(value)
	end
end

return SettingsController

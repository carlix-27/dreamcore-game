--[[
	Perfil persistente de cada jugador: héroe elegido, ajustes y progreso (maestría,
	desafíos diarios y mejores marcas; ver shared/Progress).

	Se carga al entrar, vive en memoria mientras juega y se guarda al salir, cada
	AUTOSAVE_INTERVAL segundos si cambió algo, y al cerrar el servidor. Si el DataStore no está disponible (por ejemplo, en Studio
	sin "Enable Studio Access to API Services") se usan valores por defecto y no se
	guarda nada. Si una carga falla, tampoco se guarda ese perfil, para no pisar
	datos buenos con valores por defecto.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Progress = require(Shared:WaitForChild("Progress"))
local Settings = require(Shared:WaitForChild("Settings"))

export type Profile = {
	heroId: string,
	settings: Settings.Values,
	progress: Progress.Data,
}

local RETRIES = 3
local CLOSE_TIMEOUT = 25
local AUTOSAVE_INTERVAL = 120

local profiles: { [Player]: Profile } = {}
local dirty: { [Player]: boolean } = {}
local canSave: { [Player]: boolean } = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.PROFILE_STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[PlayerProfiles] DataStore no disponible; los perfiles no se guardarán:", result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function withRetries(callback: () -> any): (boolean, any)
	local lastError = nil
	for attempt = 1, RETRIES do
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		lastError = result
		-- 403: Studio sin acceso a la API. No se arregla reintentando.
		if string.find(tostring(result), "403", 1, true) then
			break
		end
		if attempt < RETRIES then
			task.wait(attempt)
		end
	end
	return false, lastError
end

local function load(player: Player)
	local data = nil
	local loaded = false
	local dataStore = store
	if dataStore then
		local ok, result = withRetries(function()
			return dataStore:GetAsync(keyFor(player))
		end)
		if ok then
			data = result
			loaded = true
		else
			warn("[PlayerProfiles] No se pudo cargar el perfil de", player.Name, result)
		end
	end

	if player.Parent == nil then
		return -- se fue mientras cargaba
	end

	local saved = if typeof(data) == "table" then data else {}
	local hero = Heroes.get(saved.heroId)
	local heroId = if hero then hero.id else Heroes.DEFAULT_ID

	profiles[player] = {
		heroId = heroId,
		settings = Settings.sanitize(saved.settings),
		progress = Progress.sanitize(saved.progress),
	}
	canSave[player] = loaded
	player:SetAttribute(Config.HERO_ATTRIBUTE, heroId)
end

local function save(player: Player)
	local profile = profiles[player]
	local dataStore = store
	if not (profile and dataStore and canSave[player] and dirty[player]) then
		return
	end

	dirty[player] = nil
	local ok, result = withRetries(function()
		dataStore:SetAsync(keyFor(player), {
			heroId = profile.heroId,
			settings = profile.settings,
			progress = profile.progress,
		}, { player.UserId })
	end)
	if not ok then
		dirty[player] = true
		warn("[PlayerProfiles] No se pudo guardar el perfil de", player.Name, result)
	end
end

local PlayerProfiles = {}

function PlayerProfiles.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		dirty[player] = nil
		canSave[player] = nil
	end)

	-- Con el progreso hay más que perder si el servidor se cae: se guarda cada tanto.
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in dirty do
				task.spawn(save, player)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + CLOSE_TIMEOUT
		while pending > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

function PlayerProfiles.get(player: Player): Profile?
	return profiles[player]
end

-- Espera a que el perfil termine de cargar. Devuelve nil si se agota el tiempo o el jugador se va.
function PlayerProfiles.waitFor(player: Player, timeout: number): Profile?
	local deadline = os.clock() + timeout
	while profiles[player] == nil and player.Parent ~= nil and os.clock() < deadline do
		task.wait(0.1)
	end
	return profiles[player]
end

function PlayerProfiles.setHero(player: Player, heroId: string)
	local profile = profiles[player]
	if profile and profile.heroId ~= heroId then
		profile.heroId = heroId
		dirty[player] = true
	end
end

-- Cambia el progreso en el lugar: `change` recibe los datos y los modifica.
function PlayerProfiles.updateProgress(player: Player, change: (Progress.Data) -> ())
	local profile = profiles[player]
	if profile then
		change(profile.progress)
		dirty[player] = true
	end
end

-- `values` debe venir ya saneado con Settings.sanitize.
function PlayerProfiles.setSettings(player: Player, values: Settings.Values)
	local profile = profiles[player]
	if profile then
		profile.settings = values
		dirty[player] = true
	end
end

return PlayerProfiles

--[[
	Punto de entrada del servidor: crea los remotes, carga los perfiles, arranca el
	combate y valida las acciones de la interfaz (cambiar de héroe, guardar ajustes).
	El cliente nunca decide nada por su cuenta: solo pide, y el servidor confirma.
	La excepción es el movimiento del propio personaje (correr, dash), que en Roblox
	lo simula el cliente de cada jugador.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Settings = require(Shared:WaitForChild("Settings"))
local PlayerProfiles = require(script.Parent:WaitForChild("PlayerProfiles"))

Remotes.setup()

-- Grupos de sonido: cada cliente ajusta su volumen localmente desde Ajustes > Audio.
-- Los sonidos del juego deben asignarse a uno de estos grupos (propiedad Sound.SoundGroup).
for _, name in { "Music", "SFX" } do
	if not SoundService:FindFirstChild(name) then
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
	end
end

PlayerProfiles.start()

-- Combate: armas, habilidades, bloqueo, despertar, K.O. y rachas (ver server/Combat).
-- Se requiere después de Remotes.setup() porque usa los remotes.
local Combat = script.Parent:WaitForChild("Combat")
require(Combat:WaitForChild("Friends")).start()
require(Combat:WaitForChild("WeaponService")).start()
require(Combat:WaitForChild("CombatService")).start()
require(Combat:WaitForChild("KnockOuts")).start()
require(Combat:WaitForChild("TrainingDummies")).start()

-- Maestría por héroe, desafíos diarios y mejores marcas (escucha los eventos del combate).
require(script.Parent:WaitForChild("Progress")).start()

-- Selección de héroe ---------------------------------------------------------

local lastHeroChange: { [Player]: number } = {}

local selectHero = Remotes.get("SelectHero") :: RemoteFunction
selectHero.OnServerInvoke = function(player: Player, heroId: any)
	local hero = Heroes.get(heroId)
	if not hero then
		return false, "Ese héroe no existe."
	end
	if not PlayerProfiles.get(player) then
		return false, "Tu perfil todavía se está cargando."
	end
	if player:GetAttribute(Config.HERO_ATTRIBUTE) == hero.id then
		return true
	end

	local now = os.clock()
	local last = lastHeroChange[player]
	if last then
		local remaining = Config.HERO_CHANGE_COOLDOWN - (now - last)
		if remaining > 0 then
			return false, string.format("Espera %d s para volver a cambiar.", math.ceil(remaining))
		end
	end

	lastHeroChange[player] = now
	player:SetAttribute(Config.HERO_ATTRIBUTE, hero.id)
	PlayerProfiles.setHero(player, hero.id)
	return true
end

-- Ajustes --------------------------------------------------------------------

local getSettings = Remotes.get("GetSettings") :: RemoteFunction
getSettings.OnServerInvoke = function(player: Player)
	local profile = PlayerProfiles.waitFor(player, Config.PROFILE_WAIT_TIMEOUT)
	return if profile then profile.settings else Settings.defaults()
end

local saveSettings = Remotes.get("SaveSettings") :: RemoteEvent
saveSettings.OnServerEvent:Connect(function(player: Player, raw: any)
	-- sanitize recorre solo las claves del esquema: lo desconocido o inválido se descarta.
	PlayerProfiles.setSettings(player, Settings.sanitize(raw))
end)

Players.PlayerRemoving:Connect(function(player)
	lastHeroChange[player] = nil
end)

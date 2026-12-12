--[[
	Estado del héroe del jugador local.
	  heroId:  Value con el id del héroe equipado (refleja el atributo que escribe el servidor).
	  pending: Value que vale true mientras se espera la respuesta del servidor.
	  select(id): pide equipar un héroe; devuelve (ok, mensajeDeError?).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local State = require(Shared:WaitForChild("State"))

local player = Players.LocalPlayer
local selectRemote = Remotes.get("SelectHero") :: RemoteFunction

local HeroController = {
	heroId = State.Value.new(player:GetAttribute(Config.HERO_ATTRIBUTE)),
	pending = State.Value.new(false),
}

player:GetAttributeChangedSignal(Config.HERO_ATTRIBUTE):Connect(function()
	HeroController.heroId:set(player:GetAttribute(Config.HERO_ATTRIBUTE))
end)

function HeroController.select(heroId: string): (boolean, string?)
	if HeroController.pending:get() then
		return false, nil
	end

	HeroController.pending:set(true)
	local callOk, ok, message = pcall(selectRemote.InvokeServer, selectRemote, heroId)
	HeroController.pending:set(false)

	if not callOk then
		return false, "No se pudo contactar al servidor."
	end
	if ok == true then
		-- El atributo replicado llega enseguida; esto evita un parpadeo del botón mientras tanto.
		HeroController.heroId:set(heroId)
		return true, nil
	end
	return false, if typeof(message) == "string" then message else "No se pudo cambiar de héroe."
end

return HeroController

--[[
	Respeta el ajuste "Desactivar ataques a amigos": si alguno de los dos jugadores
	lo tiene activado y son amigos en Roblox, no se hacen daño.

	Saber si dos jugadores son amigos es una consulta web lenta, así que se pregunta
	en segundo plano cuando entra cada jugador y se guarda. Mientras no se sabe, se
	los trata como no amigos.
]]
local Players = game:GetService("Players")

local PlayerProfiles = require(script.Parent.Parent:WaitForChild("PlayerProfiles"))

local friends: { [Player]: { [Player]: boolean } } = {}

local function check(a: Player, b: Player)
	local ok, result = pcall(a.IsFriendsWithAsync, a, b.UserId)
	local knownA, knownB = friends[a], friends[b]
	if ok and knownA and knownB then -- los dos siguen en el juego
		knownA[b] = result
		knownB[a] = result
	end
end

local function onPlayerAdded(player: Player)
	friends[player] = friends[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player and friends[other] then
			task.spawn(check, player, other)
		end
	end
end

local function refusesFriendDamage(player: Player): boolean
	local profile = PlayerProfiles.get(player)
	return profile ~= nil and profile.settings.disableFriendAttacks == true
end

local Friends = {}

function Friends.canDamage(attacker: Player, victim: Player): boolean
	if attacker == victim then
		return false
	end
	local known = friends[attacker]
	if not (known and known[victim]) then
		return true
	end
	return not (refusesFriendDamage(attacker) or refusesFriendDamage(victim))
end

function Friends.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		friends[player] = nil
		for _, known in friends do
			known[player] = nil
		end
	end)
end

return Friends

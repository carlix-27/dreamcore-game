--[[
	K.O., rachas y marcador de la sesión (PvP libre: no hay rondas, se reaparece y se sigue).

	Cuando muere un personaje (jugador o NPC que alguien golpeó) se acredita el K.O. al
	último jugador que lo golpeó, si fue hace menos de Config.KO_CREDIT_WINDOW segundos
	(lo marca Kit.hit con Status.LAST_HIT_BY/AT): así cuenta también tirarlo al vacío.

	  - Racha: K.O. seguidos sin morir. Se ve en el atributo Config.STREAK_ATTRIBUTE del
	    Player y en leaderstats.
	  - Multikill: K.O. con menos de Config.MULTIKILL_WINDOW segundos entre sí.
	  - Cortar una racha: derribar a alguien que tenía Config.STREAK_BOUNTY o más.

	Cada caída se anuncia con Events.knockout (servidor) y el remote "KnockOut" a todos
	los clientes, con un KnockOut.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Status = require(Shared:WaitForChild("Status"))

local Events = require(script.Parent.Events)

export type KnockOut = {
	killer: Player?, -- nil si nadie lo golpeó hace poco (se cayó solo, se reinició...)
	killerName: string?,
	killerHeroId: string?,
	victim: Player?, -- nil si era un NPC (muñeco de práctica)
	victimName: string,
	victimHeroId: string?,
	streak: number, -- racha del asesino tras este K.O.
	multikill: number, -- 1 normal, 2 doble, 3 triple...
	endedStreak: number, -- racha que tenía la víctima (0 si ninguna)
}

type Record = {
	knockouts: IntValue,
	streak: IntValue,
	lastKnockOutAt: number,
	multikill: number,
}

local records: { [Player]: Record } = {}
-- Personajes cuyo Died ya se escucha (o ya se procesó). Claves débiles: se van con el modelo.
local tracked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local handled: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local knockOutRemote: RemoteEvent

local function setStreak(player: Player, record: Record, value: number)
	record.streak.Value = value
	player:SetAttribute(Config.STREAK_ATTRIBUTE, value)
end

local function displayName(model: Model, owner: Player?): string
	if owner then
		return owner.DisplayName
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.DisplayName ~= "" then
		return humanoid.DisplayName
	end
	return model.Name
end

local function creditFor(model: Model): Player?
	local userId = model:GetAttribute(Status.LAST_HIT_BY)
	local at = model:GetAttribute(Status.LAST_HIT_AT)
	if typeof(userId) ~= "number" or typeof(at) ~= "number" then
		return nil
	end
	if Workspace:GetServerTimeNow() - at > Config.KO_CREDIT_WINDOW then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

local function onDied(model: Model)
	if handled[model] then
		return
	end
	handled[model] = true

	local victim = Players:GetPlayerFromCharacter(model)
	local killer = creditFor(model)
	if killer == victim then
		killer = nil
	end

	local endedStreak = 0
	local victimRecord = victim and records[victim]
	if victim and victimRecord then
		endedStreak = victimRecord.streak.Value
		setStreak(victim, victimRecord, 0)
		victimRecord.multikill = 0
	end

	local streak, multikill = 0, 0
	local killerRecord = killer and records[killer]
	if killer and killerRecord then
		local now = os.clock()
		killerRecord.knockouts.Value += 1
		streak = killerRecord.streak.Value + 1
		setStreak(killer, killerRecord, streak)
		multikill = if now - killerRecord.lastKnockOutAt <= Config.MULTIKILL_WINDOW
			then killerRecord.multikill + 1
			else 1
		killerRecord.multikill = multikill
		killerRecord.lastKnockOutAt = now
	end

	local data: KnockOut = {
		killer = killer,
		killerName = if killer then killer.DisplayName else nil,
		killerHeroId = if killer then killer:GetAttribute(Config.HERO_ATTRIBUTE) else nil,
		victim = victim,
		victimName = displayName(model, victim),
		victimHeroId = if victim then victim:GetAttribute(Config.HERO_ATTRIBUTE) else nil,
		streak = streak,
		multikill = multikill,
		endedStreak = endedStreak,
	}
	Events.knockout:Fire(data)
	knockOutRemote:FireAllClients(data)
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	tracked[model] = true
	if humanoid.Health <= 0 then
		-- El golpe que lo trajo hasta acá ya lo derribó (y el Died pudo haber pasado).
		onDied(model)
		return
	end
	humanoid.Died:Once(function()
		onDied(model)
	end)
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local knockouts = Instance.new("IntValue")
	knockouts.Name = "K.O."
	knockouts.Parent = leaderstats
	local streak = Instance.new("IntValue")
	streak.Name = "Racha"
	streak.Parent = leaderstats
	leaderstats.Parent = player

	records[player] = { knockouts = knockouts, streak = streak, lastKnockOutAt = -math.huge, multikill = 0 }
	player:SetAttribute(Config.STREAK_ATTRIBUTE, 0)

	player.CharacterAdded:Connect(track)
	if player.Character then
		track(player.Character)
	end
end

local KnockOuts = {}

function KnockOuts.start()
	knockOutRemote = Remotes.get("KnockOut") :: RemoteEvent

	-- Los NPC (muñecos) se empiezan a escuchar con el primer golpe que reciben.
	Events.hit:Connect(function(_attacker: Player, target: Model)
		track(target)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		records[player] = nil
	end)
end

return KnockOuts

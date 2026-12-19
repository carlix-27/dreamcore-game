--[[
	Progreso de cada jugador (las reglas están en shared/Progress): escucha los eventos
	del combate, suma XP de maestría al héroe equipado, hace avanzar los desafíos del día
	y guarda las mejores marcas (combo y racha). Los datos viven en el perfil
	(PlayerProfiles) y se guardan con él.

	Al cliente le llega el progreso entero por "ProgressUpdated", agrupado cada
	PUSH_DELAY segundos, y al entrar lo pide con "GetProgress".
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Progress = require(Shared:WaitForChild("Progress"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Events = require(script.Parent:WaitForChild("Combat"):WaitForChild("Events"))
local PlayerProfiles = require(script.Parent:WaitForChild("PlayerProfiles"))

local PUSH_DELAY = 0.5
local DAY_CHECK_INTERVAL = 30

type Combo = { count: number, lastAt: number }

local combos: { [Player]: Combo } = {}
local pending: { [Player]: boolean } = {}
local updatedRemote: RemoteEvent

local function today(): number
	return Progress.dayNumber(os.time())
end

-- Si cambió el día, los desafíos empiezan de cero. Devuelve true si los reinició.
local function rollDay(data: Progress.Data): boolean
	local day = today()
	if data.daily.day == day then
		return false
	end
	data.daily = { day = day, progress = {}, done = {} }
	return true
end

local function push(player: Player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.delay(PUSH_DELAY, function()
		pending[player] = nil
		local profile = PlayerProfiles.get(player)
		if profile and player.Parent then
			updatedRemote:FireClient(player, profile.progress)
		end
	end)
end

local function addXp(data: Progress.Data, heroId: any, amount: number)
	local hero = Heroes.get(heroId)
	if hero and amount > 0 then
		data.mastery[hero.id] = (data.mastery[hero.id] or 0) + amount
	end
end

-- Hace avanzar los desafíos del día de ese tipo. Con `record`, `amount` es una marca a
-- superar (el combo más largo) en vez de algo que se suma.
local function advance(data: Progress.Data, heroId: any, kind: Progress.Kind, amount: number, record: boolean?)
	local daily = data.daily
	for _, challenge in Progress.dailyFor(daily.day) do
		if challenge.kind ~= kind or daily.done[challenge.id] then
			continue
		end
		if challenge.heroId and challenge.heroId ~= heroId then
			continue
		end
		local current = daily.progress[challenge.id] or 0
		local value = if record then math.max(current, amount) else current + amount
		daily.progress[challenge.id] = math.min(value, challenge.target)
		if value >= challenge.target then
			daily.done[challenge.id] = true
			addXp(data, heroId, challenge.reward)
		end
	end
end

local function update(player: Player, change: (Progress.Data, any) -> ())
	PlayerProfiles.updateProgress(player, function(data)
		rollDay(data)
		change(data, player:GetAttribute(Config.HERO_ATTRIBUTE))
	end)
	push(player)
end

local function onHit(attacker: Player, _target: Model, damage: number, info: Events.HitInfo)
	update(attacker, function(data, heroId)
		addXp(data, heroId, damage * Progress.XP_PER_DAMAGE)
		advance(data, heroId, "damage", damage)
		advance(data, heroId, "heroDamage", damage)
		if info.guardBreak then
			advance(data, heroId, "guardBreaks", 1)
		end
		if not info.blocked then
			local now = os.clock()
			local combo = combos[attacker]
			if not combo or now - combo.lastAt > Config.COMBO_WINDOW then
				combo = { count = 0, lastAt = now }
				combos[attacker] = combo
			end
			combo.count += 1
			combo.lastAt = now
			data.best.combo = math.max(data.best.combo, combo.count)
			advance(data, heroId, "combo", combo.count, true)
		end
	end)
end

local function onKnockOut(knockout: any)
	local killer = knockout.killer
	if not killer then
		return
	end
	update(killer, function(data, heroId)
		addXp(data, heroId, Progress.XP_PER_KNOCKOUT)
		advance(data, heroId, "knockouts", 1)
		data.best.streak = math.max(data.best.streak, knockout.streak)
	end)
end

local function onAwaken(player: Player)
	update(player, function(data, heroId)
		advance(data, heroId, "awaken", 1)
	end)
end

local ProgressService = {}

function ProgressService.start()
	updatedRemote = Remotes.get("ProgressUpdated") :: RemoteEvent

	local getRemote = Remotes.get("GetProgress") :: RemoteFunction
	getRemote.OnServerInvoke = function(player: Player)
		local profile = PlayerProfiles.waitFor(player, Config.PROFILE_WAIT_TIMEOUT)
		if not profile then
			return nil
		end
		if rollDay(profile.progress) then
			PlayerProfiles.updateProgress(player, function() end) -- marca el perfil para guardar
		end
		return profile.progress
	end

	Events.hit:Connect(onHit)
	Events.knockout:Connect(onKnockOut)
	Events.awaken:Connect(onAwaken)

	-- Si el día cambia mientras juegan, los desafíos nuevos aparecen solos.
	task.spawn(function()
		while true do
			task.wait(DAY_CHECK_INTERVAL)
			for _, player in Players:GetPlayers() do
				local profile = PlayerProfiles.get(player)
				if profile and profile.progress.daily.day ~= today() then
					update(player, function() end)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		combos[player] = nil
		pending[player] = nil
	end)
end

return ProgressService

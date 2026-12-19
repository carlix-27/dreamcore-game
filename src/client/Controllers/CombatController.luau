--[[
	Combate del jugador local.

	  - Habilidades 1-4 y despertar: escucha la señal `activated` de la barra (teclas o
	    toques), reproduce la animación al instante y le pide al servidor que la ejecute.
	  - Bloquear: mientras se mantiene la tecla de Ajustes > Controles (F por defecto).
	  - Golpes confirmados: los reemite en `hitConfirmed` para la interfaz (números de
	    daño, combo, vida del rival...) y congela un instante la animación ("hit-stop").
	  - Emote de victoria tras un K.O. propio (celebrate), salvo con "Omitir
	    automáticamente el emote".

	El cliente solo anticipa (animación y cooldown en la barra); el servidor valida y
	decide el daño (server/Combat/CombatService). Las reglas son las mismas en los dos
	lados, así que casi nunca discrepan.

	  start(activated):  conecta la barra (App.mount(...).hotbar.activated) y arranca.
	  cooldown(casilla): segundos restantes y totales del cooldown de una casilla 1-4.
	  canUse(casilla):   "ok", "cooldown" (en cooldown o despertar sin cargar) o "busy"
	                     (ocupado, aturdido, bloqueando...). No hace nada, solo responde.
	  hitConfirmed:      Signal (objetivo: Model, daño: number, info: HitInfo).
	  celebrate():       reproduce el emote de victoria si corresponde.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Animations = require(Shared:WaitForChild("Animations"))
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local State = require(Shared:WaitForChild("State"))
local Status = require(Shared:WaitForChild("Status"))

local HeroController = require(script.Parent.HeroController)
local SettingsController = require(script.Parent.SettingsController)

local MOVE_FADE = 0.05
local BLOCK_FADE = 0.1
local HITSTOP = 0.06 -- segundos que se congela la animación al conectar un golpe
local HITSTOP_KNOCKOUT = 0.14
local VICTORY_DELAY = 0.4
local VICTORY_FADE = 0.15
local MIN_MOVE = 0.1

export type HitInfo = {
	blocked: boolean,
	guardBreak: boolean,
	awakened: boolean,
	knockout: boolean,
}

export type Availability = "ok" | "cooldown" | "busy"

type Cooldown = { endsAt: number, total: number }

local player = Players.LocalPlayer
local useMoveRemote = Remotes.get("UseMove") :: RemoteEvent
local setBlockingRemote = Remotes.get("SetBlocking") :: RemoteEvent
local hitConfirmedRemote = Remotes.get("HitConfirmed") :: RemoteEvent

local cooldowns: { [string]: Cooldown } = {} -- "idDelHéroe.idDeHabilidad"
local busyUntil = 0
local blockHeld = false

local animator: Animator? = nil
local moveTracks: { [string]: AnimationTrack } = {}
local victoryTrack: AnimationTrack? = nil
local hitstopToken = 0

local CombatController = {
	hitConfirmed = State.Signal.new(),
}

-- Animaciones ---------------------------------------------------------------------

local function loadTrack(id: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
	local target = animator
	-- Si el personaje ya no está en el mundo (por ejemplo, cambió de héroe estando
	-- muerto), se cargan al reaparecer.
	if id == "" or not target or not target:IsDescendantOf(Workspace) then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = target:LoadAnimation(animation)
	track.Priority = priority
	track.Looped = looped
	return track
end

local function loadHeroTracks()
	for _, track in moveTracks do
		track:Stop(0)
		track:Destroy()
	end
	moveTracks = {}

	local hero = Heroes.get(HeroController.heroId:get())
	local ids = if hero then Animations.Moves[hero.id] else nil
	if not ids then
		return
	end
	for name, id in ids do
		-- Action2: por encima del dash y la guardia (Action) y de correr (Movement).
		local track = loadTrack(id, Enum.AnimationPriority.Action2, false)
		if track then
			moveTracks[name] = track
		end
	end
end

local function stopVictory()
	local track = victoryTrack
	if track and track.IsPlaying then
		track:Stop(VICTORY_FADE)
	end
end

-- Habilidades ---------------------------------------------------------------------

local function canAct(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and os.clock() >= busyUntil
		and not blockHeld
		and not Status.isStunned(character)
		and not Status.isBlocking(character)
end

function CombatController.canUse(slot: number | string): Availability
	local hero = Heroes.get(HeroController.heroId:get())
	local character = player.Character
	if not (hero and character) then
		return "busy"
	end
	if slot == "awaken" then
		local meter = player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
		if typeof(meter) ~= "number" or meter < 100 or Status.isAwakened(character) then
			return "cooldown"
		end
	else
		local move = hero.moves[slot :: number]
		if not move then
			return "busy"
		end
		local cooldown = cooldowns[hero.id .. "." .. move.id]
		if cooldown and os.clock() < cooldown.endsAt then
			return "cooldown"
		end
	end
	return if canAct(character) then "ok" else "busy"
end

local function use(slot: number | string)
	if CombatController.canUse(slot) ~= "ok" then
		return
	end
	local hero = Heroes.get(HeroController.heroId:get()) :: Heroes.Hero

	local now = os.clock()
	local trackName = "awaken"
	local castTime = Config.MOVE_CAST_TIME
	if slot ~= "awaken" then
		local move = hero.moves[slot :: number]
		cooldowns[hero.id .. "." .. move.id] = { endsAt = now + move.cooldown, total = move.cooldown }
		trackName = move.id
		castTime = move.castTime or Config.MOVE_CAST_TIME
	end

	stopVictory()
	busyUntil = now + castTime
	local track = moveTracks[trackName]
	if track then
		track:Play(MOVE_FADE)
	end
	useMoveRemote:FireServer(slot)
end

function CombatController.cooldown(slot: number): (number, number)
	local hero = Heroes.get(HeroController.heroId:get())
	if not hero then
		return 0, 0
	end
	local move = hero.moves[slot]
	local cooldown = if move then cooldowns[hero.id .. "." .. move.id] else nil
	if not cooldown then
		return 0, 0
	end
	return math.max(cooldown.endsAt - os.clock(), 0), cooldown.total
end

-- Bloqueo --------------------------------------------------------------------------

local function setBlock(active: boolean)
	if active == blockHeld then
		return
	end
	if active then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and humanoid) or humanoid.Health <= 0 then
			return
		end
		if Status.isStunned(character) or os.clock() < busyUntil then
			return
		end
		stopVictory()
	end
	blockHeld = active
	setBlockingRemote:FireServer(active)
end

local function isBlockKey(input: InputObject): boolean
	return input.KeyCode.Name == SettingsController.get("keyBlock")
end

-- Golpes confirmados ---------------------------------------------------------------

-- Congela un instante las habilidades que se están reproduciendo: el golpe "pesa".
local function hitstop(seconds: number)
	hitstopToken += 1
	local token = hitstopToken
	local frozen = {}
	for _, track in moveTracks do
		if track.IsPlaying then
			track:AdjustSpeed(0)
			table.insert(frozen, track)
		end
	end
	if #frozen == 0 then
		return
	end
	task.delay(seconds, function()
		if token ~= hitstopToken then
			return -- otro golpe extendió la pausa; ese la libera
		end
		for _, track in frozen do
			track:AdjustSpeed(1)
		end
	end)
end

local function onHitConfirmed(target: any, damage: any, rawInfo: any)
	if typeof(target) ~= "Instance" or not target:IsA("Model") or typeof(damage) ~= "number" then
		return
	end
	local raw = if typeof(rawInfo) == "table" then rawInfo else {}
	local info: HitInfo = {
		blocked = raw.blocked == true,
		guardBreak = raw.guardBreak == true,
		awakened = raw.awakened == true,
		knockout = raw.knockout == true,
	}
	if not info.blocked then
		hitstop(if info.knockout then HITSTOP_KNOCKOUT else HITSTOP)
	end
	CombatController.hitConfirmed:Fire(target, damage, info)
end

-- Emote de victoria ----------------------------------------------------------------

function CombatController.celebrate()
	if SettingsController.get("autoSkipEmote") or not victoryTrack then
		return
	end
	local character = player.Character
	task.delay(VICTORY_DELAY, function()
		local track = victoryTrack
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (track and humanoid) or player.Character ~= character then
			return
		end
		if humanoid.MoveDirection.Magnitude > MIN_MOVE or not canAct(character :: Model) then
			return
		end
		track:Play(VICTORY_FADE)
	end)
end

-- Personaje ------------------------------------------------------------------------

local function onCharacterAdded(character: Model)
	busyUntil = 0
	blockHeld = false
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local newAnimator = humanoid:WaitForChild("Animator") :: Animator
	if player.Character ~= character then
		return -- reapareció mientras esperábamos
	end

	animator = newAnimator
	moveTracks = {} -- las del personaje anterior se fueron con él
	loadHeroTracks()

	-- La guardia sigue al estado del servidor: si rechaza el bloqueo, no se muestra.
	local blockTrack = loadTrack(Animations.Block, Enum.AnimationPriority.Action, true)
	if blockTrack then
		local function syncBlockPose()
			if Status.isBlocking(character) then
				if not blockTrack.IsPlaying then
					blockTrack:Play(BLOCK_FADE)
				end
			elseif blockTrack.IsPlaying then
				blockTrack:Stop(BLOCK_FADE)
			end
		end
		character:GetAttributeChangedSignal(Status.BLOCKING):Connect(syncBlockPose)
		syncBlockPose()
	end

	-- El emote se corta al moverse, al recibir daño o al quedar aturdido.
	victoryTrack = loadTrack(Animations.Victory, Enum.AnimationPriority.Action, false)
	local lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < lastHealth then
			stopVictory()
		end
		lastHealth = health
	end)
	character:GetAttributeChangedSignal(Status.STUN_END):Connect(stopVictory)
end

function CombatController.start(activated: State.Signal)
	activated:Connect(use)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or SettingsController.capturing:get() then
			return
		end
		if isBlockKey(input) then
			setBlock(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isBlockKey(input) then
			setBlock(false)
		end
	end)
	-- Si la ventana pierde el foco con la tecla apretada, nunca llega el InputEnded.
	UserInputService.WindowFocusReleased:Connect(function()
		setBlock(false)
	end)

	hitConfirmedRemote.OnClientEvent:Connect(onHitConfirmed)

	RunService.Heartbeat:Connect(function()
		local track = victoryTrack
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if track and track.IsPlaying and humanoid and humanoid.MoveDirection.Magnitude > MIN_MOVE then
			stopVictory()
		end
	end)

	-- El servidor termina el bloqueo al cambiar de héroe; acá se cargan sus animaciones.
	HeroController.heroId.changed:Connect(function()
		blockHeld = false
		loadHeroTracks()
	end)

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

return CombatController

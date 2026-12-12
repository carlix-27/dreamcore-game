--[[
	Combate del jugador local.

	  - Habilidades 1-4 y despertar: escucha la señal `activated` de la barra (teclas o
	    toques), reproduce la animación al instante y le pide al servidor que la ejecute.
	  - Bloquear: mientras se mantiene la tecla de Ajustes > Controles (F por defecto).
	  - Números de daño sobre los golpes que confirma el servidor, si están activados.

	El cliente solo anticipa (animación y cooldown en la barra); el servidor valida y
	decide el daño (server/Combat/CombatService). Las reglas son las mismas en los dos
	lados, así que casi nunca discrepan.

	  start(activated):  conecta la barra (App.mount(...).hotbar.activated) y arranca.
	  cooldown(casilla): segundos restantes y totales del cooldown de una casilla 1-4.
]]
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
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
local Theme = require(script.Parent.Parent.UI.Theme)

local MOVE_FADE = 0.05
local BLOCK_FADE = 0.1
local NUMBER_LIFETIME = 0.8
local NUMBER_RISE = 2.5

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

local CombatController = {}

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

local function use(slot: number | string)
	local hero = Heroes.get(HeroController.heroId:get())
	local character = player.Character
	if not (hero and character) or not canAct(character) then
		return
	end

	local now = os.clock()
	local trackName = "awaken"
	local castTime = Config.MOVE_CAST_TIME
	if slot == "awaken" then
		local meter = player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
		if typeof(meter) ~= "number" or meter < 100 or Status.isAwakened(character) then
			return
		end
	else
		local move = hero.moves[slot :: number]
		if not move then
			return
		end
		local key = hero.id .. "." .. move.id
		local cooldown = cooldowns[key]
		if cooldown and now < cooldown.endsAt then
			return
		end
		cooldowns[key] = { endsAt = now + move.cooldown, total = move.cooldown }
		trackName = move.id
		castTime = move.castTime or Config.MOVE_CAST_TIME
	end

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
	end
	blockHeld = active
	setBlockingRemote:FireServer(active)
end

local function isBlockKey(input: InputObject): boolean
	return input.KeyCode.Name == SettingsController.get("keyBlock")
end

-- Números de daño ------------------------------------------------------------------

local function showDamage(target: any, damage: any, blocked: any)
	if not SettingsController.get("damageNumbers") then
		return
	end
	if typeof(target) ~= "Instance" or typeof(damage) ~= "number" then
		return
	end
	local adornee = target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")
	if not (adornee and adornee:IsA("BasePart")) then
		return
	end

	local offset = Vector3.new((math.random() - 0.5) * 2, 2, 0)
	local gui = Instance.new("BillboardGui")
	gui.Name = "DamageNumber"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(100, 40)
	gui.StudsOffset = offset
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Theme.Fonts.Bold
	label.TextSize = if blocked then 20 else 28
	label.TextColor3 = if blocked then Theme.Colors.TextMuted else Theme.Colors.Accent
	label.TextStrokeTransparency = 0.4
	label.Text = tostring(math.floor(damage + 0.5))
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local info = TweenInfo.new(NUMBER_LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = offset + Vector3.new(0, NUMBER_RISE, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, NUMBER_LIFETIME)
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

	hitConfirmedRemote.OnClientEvent:Connect(showDamage)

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

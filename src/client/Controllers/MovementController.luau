--[[
	Movimiento del jugador local: correr y dash.

	  Correr: al avanzar (W, o el stick hacia adelante) el personaje va a RUN_SPEED y
	          reproduce la animación Run. Hacia atrás o a los costados camina a WALK_SPEED.
	          Con "Correr automáticamente" corre en cualquier dirección.
	  Dash:   la tecla de Ajustes > Controles (Q por defecto) da un impulso corto en la
	          dirección en la que te movés, o hacia adelante si estás quieto.

	  running / dashing: Values que otros sistemas (UI, combate) pueden observar.
	  dash():            hace un dash si se puede (tecla de dash o, en móvil, su casilla).
	  dashCooldown():    segundos restantes y totales hasta poder volver a hacer dash.
	  start(): se llama una vez desde main.client.

	Estados de combate (Status, los escribe el servidor):
	  Aturdido:   no se mueve, no salta, no corre ni hace dash.
	  Bloqueando: camina a BLOCK_WALK_SPEED, no corre ni hace dash.

	Todo pasa en el cliente: en Roblox cada jugador controla la física de su propio
	personaje, y el movimiento y las animaciones se replican solos a los demás.
	Este módulo es el único que cambia Humanoid.WalkSpeed; lo que más adelante tenga
	que cambiar la velocidad (por ejemplo, un ralentizado) conviene sumarlo en update().
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Animations = require(Shared:WaitForChild("Animations"))
local Config = require(Shared:WaitForChild("Config"))
local State = require(Shared:WaitForChild("State"))
local Status = require(Shared:WaitForChild("Status"))

local SettingsController = require(script.Parent.SettingsController)

-- Cuánto tiene que apuntar el movimiento hacia donde mira la cámara para contar como avanzar.
-- 0.5 admite hasta 60° de desvío, así que W+A y W+D también corren.
local FORWARD_THRESHOLD = 0.5
-- Por debajo de esto el stick (o MoveDirection) se considera quieto.
local MIN_MOVE = 0.1
local RUN_FADE = 0.15
local DASH_FADE = 0.05

type Character = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	tracks: { [string]: AnimationTrack? },
}

local player = Players.LocalPlayer

local MovementController = {
	running = State.Value.new(false),
	dashing = State.Value.new(false),
}

local current: Character? = nil
local lastDash = -math.huge

local function loadTrack(
	animator: Animator,
	id: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	if id == "" then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Priority = priority
	track.Looped = looped
	return track
end

local function canMove(character: Character): boolean
	local humanoid = character.humanoid
	return humanoid.Health > 0 and not humanoid.Sit
end

local function isOnGround(humanoid: Humanoid): boolean
	local state = humanoid:GetState()
	return state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
end

-- MoveDirection ya es relativo a la cámara: avanzar es moverse hacia donde ella mira.
local function isMovingForward(humanoid: Humanoid): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local look = camera.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 1e-3 then
		return false
	end
	return humanoid.MoveDirection.Unit:Dot(flatLook.Unit) >= FORWARD_THRESHOLD
end

local function update()
	local character = current
	if not character then
		return
	end

	local humanoid = character.humanoid
	local stunned = Status.isStunned(character.model)
	local blocking = Status.isBlocking(character.model)
	local moving = humanoid.MoveDirection.Magnitude > MIN_MOVE
	local running = canMove(character)
		and moving
		and not stunned
		and not blocking
		and (SettingsController.get("autoRun") or isMovingForward(humanoid))
	MovementController.running:set(running)

	local speed = if stunned
		then 0
		elseif blocking then Config.BLOCK_WALK_SPEED
		elseif running then Config.RUN_SPEED
		else Config.WALK_SPEED
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	if humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) == stunned then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not stunned)
	end

	-- En el aire se ve la animación de salto/caída de Roblox, aunque se conserve la velocidad.
	local track = character.tracks.Run
	if track then
		local shouldPlay = running and isOnGround(humanoid)
		if shouldPlay and not track.IsPlaying then
			track:Play(RUN_FADE)
		elseif not shouldPlay and track.IsPlaying then
			track:Stop(RUN_FADE)
		end
	end
end

-- Dirección horizontal del dash: hacia donde te movés, o hacia donde mirás si estás quieto.
local function dashDirection(character: Character): Vector3
	local move = character.humanoid.MoveDirection
	if move.Magnitude > MIN_MOVE then
		return Vector3.new(move.X, 0, move.Z).Unit
	end
	local look = character.root.CFrame.LookVector
	return Vector3.new(look.X, 0, look.Z).Unit
end

-- Qué animación usar según la dirección del dash respecto de hacia dónde mira el personaje.
local function dashTrackName(root: BasePart, direction: Vector3): string
	local relative = root.CFrame:VectorToObjectSpace(direction)
	if math.abs(relative.Z) >= math.abs(relative.X) then
		return if relative.Z <= 0 then "DashFront" else "DashBack"
	end
	return if relative.X > 0 then "DashRight" else "DashLeft"
end

-- Segundos restantes y totales del cooldown del dash (para la barra de habilidades).
function MovementController.dashCooldown(): (number, number)
	return math.max(Config.DASH_COOLDOWN - (os.clock() - lastDash), 0), Config.DASH_COOLDOWN
end

-- Hace un dash si se puede. Lo llama la tecla de dash y, en móvil, tocar su casilla.
function MovementController.dash()
	local character = current
	if not character or not canMove(character) or MovementController.dashing:get() then
		return
	end
	if Status.isStunned(character.model) or Status.isBlocking(character.model) then
		return
	end
	local now = os.clock()
	if now - lastDash < Config.DASH_COOLDOWN then
		return
	end
	lastDash = now

	local root = character.root
	local direction = dashDirection(character)

	local track = character.tracks[dashTrackName(root, direction)]
	if track then
		track:Play(DASH_FADE)
	end

	-- Fija solo la velocidad horizontal: la gravedad sigue actuando si el dash es en el aire.
	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"
	attachment.Parent = root

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "DashVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.PlaneVelocity = Vector2.new(direction.X, direction.Z) * Config.DASH_SPEED
	velocity.MaxForce = math.huge
	velocity.Parent = root

	MovementController.dashing:set(true)
	task.delay(Config.DASH_DURATION, function()
		velocity:Destroy()
		attachment:Destroy()
		if current == character then
			MovementController.dashing:set(false)
		end
	end)
end

local function onCharacterAdded(model: Model)
	local humanoid = model:WaitForChild("Humanoid") :: Humanoid
	local root = model:WaitForChild("HumanoidRootPart") :: BasePart
	local animator = humanoid:WaitForChild("Animator") :: Animator
	if player.Character ~= model then
		return -- reapareció mientras esperábamos
	end

	MovementController.running:set(false)
	MovementController.dashing:set(false)
	humanoid.WalkSpeed = Config.WALK_SPEED

	local action = Enum.AnimationPriority.Action
	current = {
		model = model,
		humanoid = humanoid,
		root = root,
		tracks = {
			Run = loadTrack(animator, Animations.Run, Enum.AnimationPriority.Movement, true),
			DashFront = loadTrack(animator, Animations.DashFront, action, false),
			DashBack = loadTrack(animator, Animations.DashBack, action, false),
			DashLeft = loadTrack(animator, Animations.DashLeft, action, false),
			DashRight = loadTrack(animator, Animations.DashRight, action, false),
		},
	}
end

local function onCharacterRemoving(model: Model)
	if current and current.model == model then
		current = nil
	end
	MovementController.running:set(false)
	MovementController.dashing:set(false)
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed or SettingsController.capturing:get() then
		return
	end
	if input.KeyCode.Name == SettingsController.get("keyDash") then
		MovementController.dash()
	end
end

function MovementController.start()
	player.CharacterAdded:Connect(onCharacterAdded)
	player.CharacterRemoving:Connect(onCharacterRemoving)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	RunService.Heartbeat:Connect(update)
	UserInputService.InputBegan:Connect(onInputBegan)
end

return MovementController

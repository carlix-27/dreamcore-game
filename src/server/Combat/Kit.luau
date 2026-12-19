--[[
	Herramientas para escribir la lógica de las habilidades (server/Combat/Moves).
	Cada habilidad recibe un Context (ctx) con el jugador y su personaje, y arma su
	efecto combinando estas funciones:

	  Kit.wait(ctx, s)                    espera; devuelve false si el atacante murió o quedó
	                                      aturdido (la habilidad debería cortarse ahí)
	  Kit.front(ctx, size, hit)           caja delante del atacante: golpes, cortes, ataques en línea
	  Kit.around(ctx, radius, hit)        esfera alrededor del atacante: pisotones, giros
	  Kit.at(ctx, position, radius, hit)  esfera en un punto: rayos, columnas
	  Kit.ahead(ctx, distance)            punto a esa distancia delante del atacante
	  Kit.lunge(ctx, speed, s)            impulsa al atacante hacia adelante
	  Kit.blink(ctx, distance)            teletransporta al atacante hacia adelante sin atravesar paredes
	  Kit.hit(ctx, target, hit)           golpea a un personaje concreto
	  Kit.stun(model, s)                  aturde a un personaje (y le corta el bloqueo)
	  Kit.push(model, velocity, s)        empuja a un personaje

	Hit describe el golpe:
	  damage      daño base
	  knockback   velocidad horizontal con la que empuja (negativa = atrae hacia el atacante)
	  launch      velocidad hacia arriba
	  stun        segundos de aturdimiento
	  guardBreak  rompe el bloqueo: en vez de reducir el daño, aturde GUARD_BREAK_STUN segundos

	Las zonas de golpe devuelven la lista de personajes alcanzados. Golpean a cualquier
	Model con Humanoid (jugadores y NPC), nunca al propio atacante.
]]
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Status = require(Shared:WaitForChild("Status"))

local Events = require(script.Parent.Events)
local Friends = require(script.Parent.Friends)

export type Context = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	hero: Heroes.Hero,
	move: Heroes.Move?, -- nil en el despertar
}

export type Hit = {
	damage: number,
	knockback: number?,
	launch: number?,
	stun: number?,
	guardBreak: boolean?,
}

local PUSH_DURATION = 0.2
local PUSH_NAME = "PushAttachment"
local SHOW_HITBOXES = Config.STUDIO_SHOW_HITBOXES and RunService:IsStudio()
local HITBOX_VISIBLE_TIME = 0.25
local HITBOX_COLOR = Color3.fromRGB(255, 60, 60)
local BLINK_WALL_MARGIN = 2

local Kit = {}

-- Utilidades -------------------------------------------------------------------

local function flat(vector: Vector3): Vector3
	local horizontal = Vector3.new(vector.X, 0, vector.Z)
	return if horizontal.Magnitude > 1e-3 then horizontal.Unit else Vector3.zero
end

local function forward(ctx: Context): Vector3
	return flat(ctx.root.CFrame.LookVector)
end

-- Personaje (Model con Humanoid) al que pertenece una pieza, si hay alguno.
local function characterOf(part: BasePart): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

local function excludeAttacker(ctx: Context): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.character }
	return params
end

-- En Studio, muestra la zona de golpe un instante para poder ajustarla.
local function showHitbox(cframe: CFrame, size: Vector3, shape: Enum.PartType)
	if not SHOW_HITBOXES then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Hitbox"
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = HITBOX_COLOR
	part.Transparency = 0.7
	part.Parent = Workspace
	Debris:AddItem(part, HITBOX_VISIBLE_TIME)
end

local function hitAll(ctx: Context, parts: { BasePart }, hit: Hit): { Model }
	local hits = {}
	local seen = {}
	for _, part in parts do
		local target = characterOf(part)
		if target and not seen[target] then
			seen[target] = true
			if Kit.hit(ctx, target, hit) then
				table.insert(hits, target)
			end
		end
	end
	return hits
end

-- Estados ------------------------------------------------------------------------

function Kit.stun(model: Model, seconds: number)
	local ends = Workspace:GetServerTimeNow() + seconds
	local current = model:GetAttribute(Status.STUN_END)
	if typeof(current) ~= "number" or current < ends then
		model:SetAttribute(Status.STUN_END, ends)
	end
	model:SetAttribute(Status.BLOCKING, false)
end

-- La fuerza la crea el servidor, pero la simula quien controla la física del personaje
-- (su jugador), así que funciona igual sobre jugadores y NPC.
function Kit.push(model: Model, velocity: Vector3, seconds: number)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local previous = root:FindFirstChild(PUSH_NAME)
	if previous then
		previous:Destroy()
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = PUSH_NAME
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.MaxForce = math.huge
	if velocity.Y == 0 then
		-- Solo horizontal: la gravedad sigue actuando.
		mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		mover.PrimaryTangentAxis = Vector3.xAxis
		mover.SecondaryTangentAxis = Vector3.zAxis
		mover.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	else
		mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		mover.VectorVelocity = velocity
	end
	mover.Parent = attachment
	attachment.Parent = root
	Debris:AddItem(attachment, seconds)
end

-- Golpe --------------------------------------------------------------------------

local function isFacing(root: BasePart, point: Vector3): boolean
	return root.CFrame.LookVector:Dot(flat(point - root.Position)) > 0
end

local function chargeAwaken(ctx: Context, damage: number)
	if Status.isAwakened(ctx.character) then
		return -- no se carga mientras está activo
	end
	local meter = ctx.player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
	local current = if typeof(meter) == "number" then meter else 0
	ctx.player:SetAttribute(Config.AWAKEN_ATTRIBUTE, math.min(100, current + damage * Config.AWAKEN_GAIN_PER_DAMAGE))
end

function Kit.hit(ctx: Context, target: Model, hit: Hit): boolean
	if target == ctx.character then
		return false
	end
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	local root = target:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) or humanoid.Health <= 0 then
		return false
	end
	if target:FindFirstChildOfClass("ForceField") then
		return false -- protección al aparecer
	end
	local victim = Players:GetPlayerFromCharacter(target)
	if victim and not Friends.canDamage(ctx.player, victim) then
		return false
	end

	local damage = hit.damage
	local awakened = Status.isAwakened(ctx.character)
	if awakened then
		damage *= Config.AWAKEN_DAMAGE_MULTIPLIER
	end

	-- El bloqueo solo cubre golpes que vienen de frente.
	local blocked = false
	local guardBroken = false
	if Status.isBlocking(target) and isFacing(root, ctx.root.Position) then
		if hit.guardBreak then
			guardBroken = true
			Kit.stun(target, Config.GUARD_BREAK_STUN)
		else
			blocked = true
			damage *= Config.BLOCK_DAMAGE_MULTIPLIER
		end
	end

	-- Antes del daño: si este golpe lo derriba, KnockOuts ya sabe a quién acreditarlo.
	target:SetAttribute(Status.LAST_HIT_BY, ctx.player.UserId)
	target:SetAttribute(Status.LAST_HIT_AT, Workspace:GetServerTimeNow())
	humanoid:TakeDamage(damage)

	if not blocked then
		local away = flat(root.Position - ctx.root.Position)
		if away == Vector3.zero then
			away = forward(ctx)
		end
		local velocity = away * (hit.knockback or 0) + Vector3.yAxis * (hit.launch or 0)
		if velocity.Magnitude > 0 then
			Kit.push(target, velocity, PUSH_DURATION)
		end
		if hit.stun then
			Kit.stun(target, hit.stun)
		end
	end

	chargeAwaken(ctx, damage)

	local info: Events.HitInfo = {
		blocked = blocked,
		guardBreak = guardBroken,
		awakened = awakened,
		knockout = humanoid.Health <= 0,
	}
	local hitConfirmed = Remotes.get("HitConfirmed") :: RemoteEvent
	hitConfirmed:FireClient(ctx.player, target, damage, info)
	Events.hit:Fire(ctx.player, target, damage, info)
	return true
end

-- Zonas de golpe -----------------------------------------------------------------

function Kit.front(ctx: Context, size: Vector3, hit: Hit): { Model }
	local cframe = ctx.root.CFrame * CFrame.new(0, 0, -size.Z / 2)
	showHitbox(cframe, size, Enum.PartType.Block)
	return hitAll(ctx, Workspace:GetPartBoundsInBox(cframe, size, excludeAttacker(ctx)), hit)
end

function Kit.at(ctx: Context, position: Vector3, radius: number, hit: Hit): { Model }
	showHitbox(CFrame.new(position), Vector3.one * radius * 2, Enum.PartType.Ball)
	return hitAll(ctx, Workspace:GetPartBoundsInRadius(position, radius, excludeAttacker(ctx)), hit)
end

function Kit.around(ctx: Context, radius: number, hit: Hit): { Model }
	return Kit.at(ctx, ctx.root.Position, radius, hit)
end

function Kit.ahead(ctx: Context, distance: number): Vector3
	return ctx.root.Position + forward(ctx) * distance
end

-- Movimiento del atacante ----------------------------------------------------------

function Kit.lunge(ctx: Context, speed: number, seconds: number)
	Kit.push(ctx.character, forward(ctx) * speed, seconds)
end

function Kit.blink(ctx: Context, distance: number)
	local direction = forward(ctx)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.character }
	local result = Workspace:Raycast(ctx.root.Position, direction * distance, params)
	local travel = if result then math.max(result.Distance - BLINK_WALL_MARGIN, 0) else distance
	ctx.character:PivotTo(ctx.character:GetPivot() + direction * travel)
end

-- Tiempos --------------------------------------------------------------------------

function Kit.wait(ctx: Context, seconds: number): boolean
	task.wait(seconds)
	return ctx.character.Parent ~= nil and ctx.humanoid.Health > 0 and not Status.isStunned(ctx.character)
end

return Kit

--[[
	Habilidades en el servidor. El cliente pide ("UseMove" con la casilla 1-4 o
	"awaken") y acá se decide: si el héroe equipado la tiene, si terminó su cooldown y
	si el jugador está vivo, libre, sin aturdir y sin bloquear. Si todo da, se corre su
	lógica: la función con el id de la habilidad en server/Combat/Moves/<idDelHéroe>.

	También maneja:
	  - El bloqueo ("SetBlocking"): marca al personaje con Status.BLOCKING.
	  - El despertar: con la barra llena, "awaken" la vacía, da AWAKEN_DURATION segundos
	    de más daño, resalta al personaje con el color del héroe y corre la función
	    `awaken` del héroe.

	El cliente aplica las mismas reglas por su cuenta para responder al instante; las
	esperas acá tienen un pequeño margen para que la latencia no las haga discrepar.
]]
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Status = require(Shared:WaitForChild("Status"))

local Events = require(script.Parent.Events)
local Kit = require(script.Parent.Kit)

-- Un pedido puede llegar antes de lo esperado si el anterior tardó más en viajar.
local TIMING_TOLERANCE = 0.2
local HIGHLIGHT_NAME = "AwakenHighlight"

type MoveLogic = (Kit.Context) -> ()

type PlayerState = {
	cooldowns: { [string]: number }, -- "idDelHéroe.idDeHabilidad" -> os.clock() en que termina
	busyUntil: number,
}

local states: { [Player]: PlayerState } = {}

local logic: { [string]: { [string]: MoveLogic } } = {}
for _, module in script.Parent:WaitForChild("Moves"):GetChildren() do
	if module:IsA("ModuleScript") then
		logic[module.Name] = require(module) :: any
	end
end

local function contextFor(player: Player, hero: Heroes.Hero, move: Heroes.Move?): Kit.Context?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) or humanoid.Health <= 0 then
		return nil
	end
	return {
		player = player,
		character = character,
		humanoid = humanoid,
		root = root,
		hero = hero,
		move = move,
	}
end

local function isFree(ctx: Kit.Context, state: PlayerState): boolean
	return os.clock() >= state.busyUntil
		and not Status.isStunned(ctx.character)
		and not Status.isBlocking(ctx.character)
end

-- Corre la lógica en su propio hilo: puede esperar (Kit.wait) sin frenar al resto.
local function run(ctx: Kit.Context, name: string)
	local heroLogic = logic[ctx.hero.id]
	local callback = heroLogic and heroLogic[name]
	if callback then
		task.spawn(callback, ctx)
	end
end

local function endAwaken(character: Model)
	character:SetAttribute(Status.AWAKEN_END, nil)
	local highlight = character:FindFirstChild(HIGHLIGHT_NAME)
	if highlight then
		highlight:Destroy()
	end
end

local function useAwaken(player: Player, state: PlayerState, hero: Heroes.Hero)
	local meter = player:GetAttribute(Config.AWAKEN_ATTRIBUTE)
	if typeof(meter) ~= "number" or meter < 100 then
		return
	end
	local ctx = contextFor(player, hero, nil)
	if not ctx or not isFree(ctx, state) or Status.isAwakened(ctx.character) then
		return
	end

	player:SetAttribute(Config.AWAKEN_ATTRIBUTE, 0)
	state.busyUntil = os.clock() + Config.MOVE_CAST_TIME - TIMING_TOLERANCE

	endAwaken(ctx.character)
	ctx.character:SetAttribute(Status.AWAKEN_END, Workspace:GetServerTimeNow() + Config.AWAKEN_DURATION)
	local highlight = Instance.new("Highlight")
	highlight.Name = HIGHLIGHT_NAME
	highlight.FillColor = hero.color
	highlight.OutlineColor = hero.color
	highlight.FillTransparency = 0.8
	highlight.Parent = ctx.character
	Debris:AddItem(highlight, Config.AWAKEN_DURATION)

	run(ctx, "awaken")
	Events.awaken:Fire(player)
end

local function useMove(player: Player, slot: any)
	local state = states[player]
	local hero = Heroes.get(player:GetAttribute(Config.HERO_ATTRIBUTE))
	if not (state and hero) then
		return
	end
	if slot == "awaken" then
		useAwaken(player, state, hero)
		return
	end
	if typeof(slot) ~= "number" then
		return
	end
	local move = hero.moves[slot]
	if not move then
		return
	end
	local ctx = contextFor(player, hero, move)
	if not ctx or not isFree(ctx, state) then
		return
	end

	local key = hero.id .. "." .. move.id
	local now = os.clock()
	if now < (state.cooldowns[key] or 0) then
		return
	end
	state.cooldowns[key] = now + move.cooldown - TIMING_TOLERANCE
	state.busyUntil = now + (move.castTime or Config.MOVE_CAST_TIME) - TIMING_TOLERANCE

	run(ctx, move.id)
end

local function setBlocking(player: Player, active: any)
	if typeof(active) ~= "boolean" then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	if active then
		local state = states[player]
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (state and humanoid) or humanoid.Health <= 0 then
			return
		end
		if Status.isStunned(character) or os.clock() < state.busyUntil then
			return
		end
	end
	character:SetAttribute(Status.BLOCKING, active)
end

local function onPlayerAdded(player: Player)
	local state: PlayerState = { cooldowns = {}, busyUntil = 0 }
	states[player] = state

	player.CharacterAdded:Connect(function()
		state.busyUntil = 0
	end)
	-- Los cooldowns se conservan al cambiar de héroe (para que cambiar no los reinicie),
	-- pero el despertar y el bloqueo terminan.
	player:GetAttributeChangedSignal(Config.HERO_ATTRIBUTE):Connect(function()
		local character = player.Character
		if character then
			endAwaken(character)
			character:SetAttribute(Status.BLOCKING, false)
		end
	end)
end

local function checkLogic()
	for _, hero in Heroes.list do
		local heroLogic = logic[hero.id]
		if not heroLogic then
			warn("[Combat] Falta server/Combat/Moves/" .. hero.id)
			continue
		end
		for _, move in hero.moves do
			if not heroLogic[move.id] then
				warn("[Combat] Falta la función", move.id, "en server/Combat/Moves/" .. hero.id)
			end
		end
	end
end

local CombatService = {}

function CombatService.start()
	checkLogic()

	local useMoveRemote = Remotes.get("UseMove") :: RemoteEvent
	local setBlockingRemote = Remotes.get("SetBlocking") :: RemoteEvent
	useMoveRemote.OnServerEvent:Connect(useMove)
	setBlockingRemote.OnServerEvent:Connect(setBlocking)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return CombatService

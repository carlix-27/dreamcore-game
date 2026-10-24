local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(game:GetService("ReplicatedStorage").Shared.CombatConfig)

local CombatService = {}
CombatService.__index = CombatService

local function getAliveCharacterParts(player: Player)
	local character = player.Character
	if not character then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart or not rootPart:IsA("BasePart") or humanoid.Health <= 0 then
		return nil
	end

	return character, humanoid, rootPart
end

function CombatService.new(attackRequest: RemoteEvent)
	local self = setmetatable({}, CombatService)
	self.attackRequest = attackRequest
	self.lastAttackAt = {} :: { [Player]: number }
	return self
end

function CombatService:start()
	self.attackRequest.OnServerEvent:Connect(function(player)
		self:tryAttack(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self.lastAttackAt[player] = nil
	end)
end

function CombatService:hasLineOfSight(
	attackerCharacter: Model,
	targetCharacter: Model,
	origin: Vector3,
	target: Vector3
): boolean
	if not CombatConfig.RequireLineOfSight then
		return true
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { attackerCharacter, targetCharacter }

	return Workspace:Raycast(origin, target - origin, raycastParams) == nil
end

function CombatService:findTarget(attacker: Player, attackerCharacter: Model, attackerRoot: BasePart): Humanoid?
	local closestHumanoid: Humanoid? = nil
	local closestDistance = CombatConfig.Range
	local minimumDotProduct = math.cos(math.rad(CombatConfig.MaxTargetAngleDegrees))

	for _, candidate in Players:GetPlayers() do
		if candidate == attacker then
			continue
		end

		local candidateCharacter, candidateHumanoid, candidateRoot = getAliveCharacterParts(candidate)
		if not candidateCharacter or not candidateHumanoid or not candidateRoot then
			continue
		end

		local offset = candidateRoot.Position - attackerRoot.Position
		local distance = offset.Magnitude
		if distance == 0 or distance > closestDistance then
			continue
		end

		local direction = offset.Unit
		if attackerRoot.CFrame.LookVector:Dot(direction) < minimumDotProduct then
			continue
		end

		if
			not self:hasLineOfSight(
				attackerCharacter,
				candidateCharacter,
				attackerRoot.Position,
				candidateRoot.Position
			)
		then
			continue
		end

		closestHumanoid = candidateHumanoid
		closestDistance = distance
	end

	return closestHumanoid
end

function CombatService:tryAttack(player: Player)
	local now = os.clock()
	local lastAttack = self.lastAttackAt[player]
	if lastAttack and now - lastAttack < CombatConfig.AttackCooldown then
		return
	end

	local attackerCharacter, _, attackerRoot = getAliveCharacterParts(player)
	if not attackerCharacter or not attackerRoot then
		return
	end

	-- Rate-limit every valid player character before searching for a target.
	self.lastAttackAt[player] = now

	local targetHumanoid = self:findTarget(player, attackerCharacter, attackerRoot)
	if targetHumanoid then
		targetHumanoid:TakeDamage(CombatConfig.Damage)
	end
end

return CombatService

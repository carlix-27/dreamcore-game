local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function getOrCreateRemote(name: string): RemoteEvent
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

	local remote = remotes:FindFirstChild(name)
	if remote then
		assert(remote:IsA("RemoteEvent"), `Remotes.{name} must be a RemoteEvent`)
		return remote
	end

	remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local CombatService = require(script.Parent.Services.CombatService)
local attackRequest = getOrCreateRemote("AttackRequest")

CombatService.new(attackRequest):start()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatController = {}

function CombatController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local attackRequest = remotes:WaitForChild("AttackRequest") :: RemoteEvent

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end

		local isPrimaryAttack = input.UserInputType == Enum.UserInputType.MouseButton1
		local isGamepadAttack = input.KeyCode == Enum.KeyCode.ButtonR2
		if isPrimaryAttack or isGamepadAttack then
			-- The server decides whether an attack is possible and who was hit.
			attackRequest:FireServer()
		end
	end)
end

return CombatController

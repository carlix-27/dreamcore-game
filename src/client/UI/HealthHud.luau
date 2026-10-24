local Players = game:GetService("Players")

local HealthHud = {}

function HealthHud.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CombatHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local label = Instance.new("TextLabel")
	label.Name = "HealthLabel"
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.fromScale(0.98, 0.04)
	label.Size = UDim2.fromOffset(180, 38)
	label.BackgroundColor3 = Color3.fromRGB(30, 15, 20)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(255, 235, 235)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.Parent = screenGui

	local function watchCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		local function updateHealth()
			label.Text = ("VIDA %d / %d"):format(math.ceil(humanoid.Health), math.ceil(humanoid.MaxHealth))
		end

		updateHealth()
		humanoid.HealthChanged:Connect(updateHealth)
	end

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return HealthHud

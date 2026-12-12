--[[
	Solo en Studio: muñecos de práctica frente al punto de aparición, para probar
	golpes, combos y animaciones sin otro jugador. Reaparecen unos segundos después de
	morir. La cantidad sale de Config.STUDIO_TRAINING_DUMMIES (0 = ninguno).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local RESPAWN_DELAY = 3
local SPACING = 6 -- separación entre muñecos
local DISTANCE = 14 -- distancia al punto de aparición

local function spawnDummy(cframe: CFrame, index: number)
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[TrainingDummies] No se pudo crear un muñeco:", result)
		return
	end

	local model = result :: Model
	model.Name = "Muñeco" .. index
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "Muñeco de práctica"
	model:PivotTo(cframe)
	model.Parent = Workspace

	humanoid.Died:Connect(function()
		task.wait(RESPAWN_DELAY)
		model:Destroy()
		spawnDummy(cframe, index)
	end)
end

local TrainingDummies = {}

function TrainingDummies.start()
	local count = Config.STUDIO_TRAINING_DUMMIES
	if not RunService:IsStudio() or count <= 0 then
		return
	end

	local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local base = if spawn then spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2 + 3, 0) else CFrame.new(0, 5, 0)
	for i = 1, count do
		local offset = (i - (count + 1) / 2) * SPACING
		-- En fila delante del punto de aparición, mirando hacia él.
		local cframe = base * CFrame.new(offset, 0, -DISTANCE) * CFrame.Angles(0, math.pi, 0)
		task.spawn(spawnDummy, cframe, i)
	end
end

return TrainingDummies

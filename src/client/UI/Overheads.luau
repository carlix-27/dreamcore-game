--[[
	Corona sobre la cabeza de quien va en racha (Config.STREAK_BOUNTY K.O. seguidos o
	más), con el número de la racha: le marca a todos a quién conviene cortarle la racha.
	Lo dibuja cada cliente (BillboardGui en su PlayerGui) a partir del atributo
	Config.STREAK_ATTRIBUTE que escribe el servidor.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local MAX_DISTANCE = 200

local Overheads = {}

local function watch(target: Player, playerGui: Instance)
	local gui: BillboardGui? = nil

	local function refresh()
		local streak = target:GetAttribute(Config.STREAK_ATTRIBUTE)
		local character = target.Character
		local head = character and character:FindFirstChild("Head")
		local show = typeof(streak) == "number" and streak >= Config.STREAK_BOUNTY and head ~= nil
		if not show then
			if gui then
				gui:Destroy()
				gui = nil
			end
			return
		end

		local current = gui
		if not current or current.Adornee ~= head then
			if current then
				current:Destroy()
			end
			local label = create("TextLabel", {
				Name = "Streak",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				FontFace = Theme.Fonts.Title,
				TextSize = 24,
				TextColor3 = Theme.Colors.Accent,
				TextStrokeTransparency = 0.3,
			})
			current = create("BillboardGui", {
				Name = "StreakCrown_" .. target.UserId,
				Adornee = head,
				Size = UDim2.fromOffset(120, 34),
				StudsOffset = Vector3.new(0, 3.2, 0),
				AlwaysOnTop = true,
				LightInfluence = 0,
				MaxDistance = MAX_DISTANCE,
				Parent = playerGui,
			}, { Streak = label })
			create("UIScale", { Parent = label })
			gui = current
		end
		local billboard = current :: BillboardGui
		local label = billboard:FindFirstChild("Streak") :: TextLabel
		label.Text = Theme.Icons.Crown .. " " .. tostring(streak)
		Motion.pop(label:FindFirstChildOfClass("UIScale") :: UIScale, 1.5)
	end

	target:GetAttributeChangedSignal(Config.STREAK_ATTRIBUTE):Connect(refresh)
	target.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		refresh()
	end)
	target.CharacterRemoving:Connect(function()
		if gui then
			gui:Destroy()
			gui = nil
		end
	end)
	refresh()
end

function Overheads.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	Players.PlayerAdded:Connect(function(target)
		watch(target, playerGui)
	end)
	for _, target in Players:GetPlayers() do
		task.spawn(watch, target, playerGui)
	end
	Players.PlayerRemoving:Connect(function(target)
		local gui = playerGui:FindFirstChild("StreakCrown_" .. target.UserId)
		if gui then
			gui:Destroy()
		end
	end)
end

return Overheads

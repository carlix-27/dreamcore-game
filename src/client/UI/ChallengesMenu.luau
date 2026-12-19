--[[
	Menú de desafíos: los desafíos del día con su avance y recompensa, cuánto falta
	para que se renueven y las mejores marcas del jugador (combo y racha).

	Se redibuja solo cuando cambia el progreso (ProgressController.data); la cuenta
	regresiva se actualiza cada segundo mientras está abierto.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Progress"))

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local ChallengesMenu = {}

local function sectionTitle(text: string, order: number): TextLabel
	return Components.label({
		Text = text,
		FontFace = Theme.Fonts.Bold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Colors.TextMuted,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = order,
	})
end

local function formatRemaining(seconds: number): string
	if seconds <= 0 then
		return "Renovando..."
	end
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor(seconds % 3600 / 60)
	if hours > 0 then
		return string.format("Se renuevan en %d h %02d min", hours, minutes)
	end
	return string.format("Se renuevan en %d min %02d s", minutes, math.floor(seconds % 60))
end

local function challengeRow(challenge: Progress.Challenge, progress: number, done: boolean, order: number): Frame
	local alpha = math.clamp(progress / challenge.target, 0, 1)
	local color = if done then Theme.Colors.On else Theme.Colors.Accent
	return create("Frame", {
		Name = challenge.id,
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundColor3 = if done then Theme.Colors.On:Lerp(Color3.new(0, 0, 0), 0.75) else Theme.Colors.Row,
		BackgroundTransparency = Theme.Transparency.Row,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, {
		Corner = Components.corner(6),
		Padding = Components.padding(8, 10),
		Text = Components.label({
			Text = challenge.text,
			FontFace = Theme.Fonts.Bold,
			Size = UDim2.new(1, -80, 0, 18),
		}),
		Reward = Components.label({
			Text = if done then "✓ HECHO" else string.format("+%d XP", challenge.reward),
			FontFace = Theme.Fonts.Bold,
			TextSize = Theme.TextSize.Small,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(76, 18),
		}),
		Track = create("Frame", {
			Position = UDim2.fromOffset(0, 26),
			Size = UDim2.new(1, 0, 0, 8),
			BackgroundColor3 = Theme.Colors.Track,
			BorderSizePixel = 0,
		}, {
			Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Fill = create("Frame", {
				Size = UDim2.fromScale(alpha, 1),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
			}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		}),
		Amount = Components.label({
			Text = string.format("%d / %d", math.floor(progress), challenge.target),
			TextSize = Theme.TextSize.Small,
			TextColor3 = Theme.Colors.TextMuted,
			Position = UDim2.fromOffset(0, 36),
			Size = UDim2.new(1, 0, 0, 14),
		}),
	})
end

function ChallengesMenu.new(deps: { progress: any, layout: Components.LayoutContext })
	local progress, layout = deps.progress, deps.layout

	local root = Components.panel({
		Name = "ChallengesMenu",
		Size = UDim2.fromOffset(Theme.Size.Challenges, 0),
		Visible = false,
	})
	local scroll, scrollLayout = Components.scroll({ Parent = root })
	scrollLayout.Padding = UDim.new(0, 6)
	Components.fitHeight(scroll, scrollLayout, layout, Theme.Size.PanelPadding * 2)

	local countdown: TextLabel? = nil

	local function refreshCountdown()
		local data = progress.data:get()
		if countdown and data then
			local resetsAt = (data.daily.day + 1) * Progress.DAY_LENGTH
			countdown.Text = formatRemaining(resetsAt - Workspace:GetServerTimeNow())
		end
	end

	local function render()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		countdown = nil

		create("TextLabel", {
			Name = "Title",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 26),
			FontFace = Theme.Fonts.Title,
			TextSize = Theme.TextSize.Title,
			TextColor3 = Theme.Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Desafíos diarios",
			LayoutOrder = 1,
			Parent = scroll,
		})

		local data: Progress.Data? = progress.data:get()
		if not data then
			Components.paragraph({ Text = "Cargando...", LayoutOrder = 2, Parent = scroll })
			return
		end

		countdown = Components.label({
			Name = "Countdown",
			TextSize = Theme.TextSize.Small,
			TextColor3 = Theme.Colors.TextMuted,
			Size = UDim2.new(1, 0, 0, 16),
			LayoutOrder = 2,
			Parent = scroll,
		})
		refreshCountdown()

		for i, challenge in Progress.dailyFor(data.daily.day) do
			local done = data.daily.done[challenge.id] == true
			local row = challengeRow(challenge, data.daily.progress[challenge.id] or 0, done, 10 + i)
			row.Parent = scroll
		end

		sectionTitle("MEJORES MARCAS", 20).Parent = scroll
		Components.label({
			Text = string.format("Mejor combo: %d golpes", data.best.combo),
			TextSize = Theme.TextSize.Small + 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 21,
			Parent = scroll,
		})
		Components.label({
			Text = string.format("Mejor racha: %d K.O.", data.best.streak),
			TextSize = Theme.TextSize.Small + 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 22,
			Parent = scroll,
		})
	end

	local open = false
	local openToken = 0
	progress.data.changed:Connect(function()
		if open then
			render()
		end
	end)

	return {
		root = root,
		width = Theme.Size.Challenges,
		onOpen = function()
			open = true
			openToken += 1
			local token = openToken
			render()
			task.spawn(function()
				while token == openToken do
					refreshCountdown()
					task.wait(1)
				end
			end)
		end,
		onClose = function()
			open = false
			openToken += 1
		end,
	}
end

return ChallengesMenu

--[[
	Kill feed: las últimas caídas, a la derecha de la pantalla.

	  feed.push(knockout)  agrega una fila (los campos están en server/Combat/KnockOuts)

	Cada fila es "Asesino [héroe] ➜ [héroe] Víctima" con el color de cada héroe; sin
	asesino, "💀 Víctima". Las que te incluyen se resaltan. La más nueva va arriba; cada
	una queda LIFETIME segundos y se desvanece, y como mucho hay MAX_ROWS.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Heroes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Heroes"))

local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local ROW_HEIGHT = 28
local ICON_SIZE = 18
local MAX_ROWS = 5
local LIFETIME = 6

local KillFeed = {}

local function nameLabel(text: string, color: Color3, order: number): TextLabel
	return Components.label({
		Text = text,
		FontFace = Theme.Fonts.Bold,
		TextSize = 14,
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
	})
end

local function heroIcon(heroId: any, isPlayer: boolean, order: number): GuiObject
	local hero = Heroes.get(heroId)
	local icon = if hero then hero.icon elseif isPlayer then Theme.Icons.Heroes else Theme.Icons.Dummy
	return Components.icon(icon, { Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE), LayoutOrder = order })
end

function KillFeed.new(deps: { parent: Instance })
	local player = Players.LocalPlayer
	local container = create("Frame", {
		Name = "KillFeed",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Theme.Size.ScreenMargin, 0.3, 0),
		Size = UDim2.fromOffset(420, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = deps.parent,
	}, {
		Layout = Components.list({
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 4),
		}),
	})

	local rows: { Frame } = {}
	local counter = 0

	local feed = {}

	function feed.push(knockout: any)
		if typeof(knockout) ~= "table" or typeof(knockout.victimName) ~= "string" then
			return
		end
		counter += 1
		local mine = knockout.killer == player or knockout.victim == player

		local row = create("Frame", {
			Name = "Row" .. counter,
			Size = UDim2.fromOffset(0, ROW_HEIGHT),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = if mine then Theme.Colors.RowActive else Theme.Colors.Panel,
			BackgroundTransparency = Theme.Transparency.Panel,
			BorderSizePixel = 0,
			LayoutOrder = -counter, -- la más nueva arriba
			Parent = container,
		}, {
			Corner = Components.corner(6),
			Padding = create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
			Layout = Components.list({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 6),
			}),
		})
		local stroke = create("UIStroke", {
			Color = Theme.Colors.Accent,
			Thickness = 1.5,
			Transparency = if mine then 0.2 else 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = row,
		})
		local scale = create("UIScale", { Parent = row })

		local victimHero = Heroes.get(knockout.victimHeroId)
		local parts: { Instance } = { row, stroke }
		local function add(child: GuiObject)
			child.Parent = row
			table.insert(parts, child)
		end
		if typeof(knockout.killerName) == "string" then
			local killerHero = Heroes.get(knockout.killerHeroId)
			add(nameLabel(knockout.killerName, if killerHero then killerHero.color else Theme.Colors.Text, 1))
			add(heroIcon(knockout.killerHeroId, true, 2))
			add(nameLabel("➜", Theme.Colors.TextMuted, 3))
		else
			add(Components.icon(Theme.Icons.Skull, { Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE), LayoutOrder = 3 }))
		end
		add(heroIcon(knockout.victimHeroId, knockout.victim ~= nil, 4))
		add(nameLabel(knockout.victimName, if victimHero then victimHero.color else Theme.Colors.Text, 5))

		Motion.pop(scale, 1.15)
		table.insert(rows, row)
		if #rows > MAX_ROWS then
			table.remove(rows, 1):Destroy()
		end

		task.delay(LIFETIME, function()
			if row.Parent == nil then
				return
			end
			Motion.fade(parts, false, Theme.Tween.Fade)
			task.wait(Theme.Tween.Fade.Time)
			local index = table.find(rows, row)
			if index then
				table.remove(rows, index)
			end
			row:Destroy()
		end)
	end

	return feed
end

return KillFeed

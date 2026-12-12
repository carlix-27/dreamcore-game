--[[
	Menú de selección de héroes.
	  Izquierda: lista de héroes.
	  Derecha: detalle del héroe marcado en la lista (estadísticas, habilidades,
	  despertar) y el botón para equiparlo.

	Tocar una fila solo muestra el detalle; para equipar hay que confirmar con
	el botón, y el servidor valida el cambio (cooldown, héroe existente...).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heroes = require(Shared:WaitForChild("Heroes"))
local State = require(Shared:WaitForChild("State"))

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local STATS = {
	{ key = "damage", label = "Daño" },
	{ key = "speed", label = "Velocidad" },
	{ key = "defense", label = "Defensa" },
	{ key = "difficulty", label = "Dificultad" },
}
local MOVE_KEYS = { "keyMove1", "keyMove2", "keyMove3", "keyMove4" }
local MAX_STAT = 5
local LIST_ROW_HEIGHT = 44
local BUTTON_HEIGHT = 42
local STATUS_HEIGHT = 18
local STATUS_TIME = 3
local BLACK = Color3.new(0, 0, 0)

local HeroMenu = {}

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

local function verticalGroup(order: number, gap: number): Frame
	return create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
	}, {
		Layout = Components.list({ Padding = UDim.new(0, gap) }),
	})
end

local function statRow(label: string, value: number, color: Color3, order: number): Frame
	local bar = create("Frame", {
		Name = "Bar",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(92, 0),
		Size = UDim2.new(1, -92, 1, 0),
	}, {
		Layout = Components.list({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
		}),
	})
	for i = 1, MAX_STAT do
		create("Frame", {
			Size = UDim2.new(1 / MAX_STAT, -4, 0, 8),
			BackgroundColor3 = if i <= value then color else Theme.Colors.Track,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = bar,
		}, { Corner = Components.corner(2) })
	end

	return create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = order,
	}, {
		Label = Components.label({
			Text = label,
			TextSize = Theme.TextSize.Small,
			TextColor3 = Theme.Colors.TextMuted,
			Size = UDim2.new(0, 88, 1, 0),
		}),
		Bar = bar,
	})
end

local function moveRow(keyText: string, move: Heroes.MoveInfo, order: number, accent: Color3?): Frame
	return create("Frame", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = if accent then accent:Lerp(BLACK, 0.6) else Theme.Colors.Row,
		BackgroundTransparency = Theme.Transparency.Row,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, {
		Corner = Components.corner(6),
		Padding = Components.padding(6, 8),
		Key = create("TextLabel", {
			Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = accent or Theme.Colors.KeyBackground,
			BorderSizePixel = 0,
			FontFace = Theme.Fonts.Bold,
			TextColor3 = Theme.Colors.Text,
			TextScaled = true,
			Text = keyText,
		}, {
			Corner = Components.corner(6),
			Padding = Components.padding(4, 3),
			SizeLimit = create("UITextSizeConstraint", { MaxTextSize = Theme.TextSize.Body }),
		}),
		Info = create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(42, 0),
			Size = UDim2.new(1, -42, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		}, {
			Layout = Components.list({ Padding = UDim.new(0, 2) }),
			Title = Components.label({
				Text = move.name,
				FontFace = Theme.Fonts.Bold,
				Size = UDim2.new(1, 0, 0, 18),
				LayoutOrder = 1,
			}),
			Description = Components.paragraph({
				Text = move.description,
				TextColor3 = Theme.Colors.TextMuted,
				LayoutOrder = 2,
			}),
		}),
	})
end

-- Dibuja el detalle de un héroe dentro del ScrollingFrame (reemplaza lo anterior).
local function renderDetail(container: ScrollingFrame, hero: Heroes.Hero, settings: any)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	container.CanvasPosition = Vector2.zero

	create("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 58),
		LayoutOrder = 1,
		Parent = container,
	}, {
		Tile = Components.iconTile(hero.icon, hero.color, 56),
		HeroName = Components.label({
			Text = hero.name,
			FontFace = Theme.Fonts.Title,
			TextSize = Theme.TextSize.Title,
			Position = UDim2.fromOffset(68, 6),
			Size = UDim2.new(1, -68, 0, 26),
		}),
		Role = Components.label({
			Text = hero.role,
			FontFace = Theme.Fonts.Bold,
			TextSize = Theme.TextSize.Small,
			TextColor3 = hero.color,
			Position = UDim2.fromOffset(68, 34),
			Size = UDim2.new(1, -68, 0, 18),
		}),
	})

	Components.paragraph({
		Name = "Description",
		Text = hero.description,
		TextSize = Theme.TextSize.Small + 1,
		LayoutOrder = 2,
		Parent = container,
	})

	sectionTitle("ESTADÍSTICAS", 3).Parent = container
	local stats = verticalGroup(4, 4)
	for i, stat in STATS do
		statRow(stat.label, (hero.stats :: any)[stat.key], hero.color, i).Parent = stats
	end
	stats.Parent = container

	sectionTitle("HABILIDADES", 5).Parent = container
	local moves = verticalGroup(6, 4)
	for i, move in hero.moves do
		moveRow(Components.formatKey(settings.get(MOVE_KEYS[i])), move, i).Parent = moves
	end
	moves.Parent = container

	sectionTitle("DESPERTAR", 7).Parent = container
	moveRow(Components.formatKey(settings.get("keyAwaken")), hero.awaken, 8, hero.color).Parent = container
end

function HeroMenu.new(deps: { heroes: any, settings: any, layout: Components.LayoutContext })
	local heroes, settings, layout = deps.heroes, deps.settings, deps.layout
	local preview = State.Value.new(heroes.heroId:get() or Heroes.DEFAULT_ID)

	local root = create("Frame", {
		Name = "HeroMenu",
		BackgroundTransparency = 1,
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
	}, {
		Layout = Components.list({
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Theme.Size.MenuGap),
		}),
	})

	-- Lista de héroes ------------------------------------------------------------

	local listPanel = Components.panel({
		Name = "List",
		Size = UDim2.fromOffset(Theme.Size.HeroList, 0),
		LayoutOrder = 1,
		Parent = root,
	})
	local listScroll, listLayout = Components.scroll({ Parent = listPanel })
	Components.fitHeight(listScroll, listLayout, layout, Theme.Size.PanelPadding * 2)

	for index, hero in Heroes.list do
		local row, setRowColor = Components.row({
			Name = hero.id,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, LIST_ROW_HEIGHT),
			Parent = listScroll,
		})

		local marker = create("Frame", {
			Name = "Marker",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(0, 3, 1, -10),
			BackgroundColor3 = hero.color,
			BorderSizePixel = 0,
			Visible = false,
			Parent = row,
		})

		local tile = Components.iconTile(hero.icon, hero.color, 30)
		tile.AnchorPoint = Vector2.new(0, 0.5)
		tile.Position = UDim2.new(0, 10, 0.5, 0)
		tile.Parent = row

		Components.label({
			Name = "HeroName",
			Text = hero.name,
			Position = UDim2.fromOffset(50, 0),
			Size = UDim2.new(1, -(50 + 74), 1, 0),
			Parent = row,
		})

		local equippedTag = Components.label({
			Name = "Equipped",
			Text = "EQUIPADO",
			FontFace = Theme.Fonts.Bold,
			TextSize = 10,
			TextColor3 = Theme.Colors.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(64, 14),
			Visible = false,
			Parent = row,
		})

		local function refresh()
			local previewed = preview:get() == hero.id
			setRowColor(if previewed then Theme.Colors.RowActive else Theme.Colors.Row)
			marker.Visible = previewed
			equippedTag.Visible = heroes.heroId:get() == hero.id
		end

		row.Activated:Connect(function()
			preview:set(hero.id)
		end)
		preview.changed:Connect(refresh)
		heroes.heroId.changed:Connect(refresh)
		refresh()
	end

	-- Detalle + botón ------------------------------------------------------------

	local detailPanel = Components.panel({
		Name = "Detail",
		Size = UDim2.fromOffset(Theme.Size.HeroDetail, 0),
		LayoutOrder = 2,
		Parent = root,
	})
	local detailScroll, detailLayout = Components.scroll({ LayoutOrder = 1, Parent = detailPanel })
	detailLayout.Padding = UDim.new(0, 8)
	local reserved = Theme.Size.PanelPadding * 2 + (Theme.Size.Gap + BUTTON_HEIGHT) + (Theme.Size.Gap + STATUS_HEIGHT)
	Components.fitHeight(detailScroll, detailLayout, layout, reserved)

	local selectButton = create("TextButton", {
		Name = "Select",
		Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		FontFace = Theme.Fonts.Bold,
		TextSize = Theme.TextSize.Body + 1,
		TextColor3 = Theme.Colors.Text,
		LayoutOrder = 2,
		Parent = detailPanel,
	}, { Corner = Components.corner(6) })
	local setButtonColor = Components.hoverable(selectButton, Theme.Colors.Disabled)

	local status = Components.paragraph({
		Name = "Status",
		TextColor3 = Theme.Colors.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		LayoutOrder = 3,
		Parent = detailPanel,
	})

	local statusToken = 0
	local function showStatus(message: string)
		statusToken += 1
		local token = statusToken
		status.Text = message
		status.Visible = true
		task.delay(STATUS_TIME, function()
			if token == statusToken then
				status.Visible = false
			end
		end)
	end

	local function refreshButton()
		local hero = Heroes.byId[preview:get()]
		if heroes.pending:get() then
			selectButton.Text = "EQUIPANDO..."
			setButtonColor(Theme.Colors.Disabled)
		elseif heroes.heroId:get() == hero.id then
			selectButton.Text = "EQUIPADO"
			setButtonColor(Theme.Colors.Disabled)
		else
			selectButton.Text = "SELECCIONAR"
			setButtonColor(hero.color:Lerp(BLACK, 0.3))
		end
	end

	local function refreshDetail()
		renderDetail(detailScroll, Heroes.byId[preview:get()], settings)
		refreshButton()
	end

	selectButton.Activated:Connect(function()
		local heroId = preview:get()
		if heroes.pending:get() or heroes.heroId:get() == heroId then
			return
		end
		local ok, message = heroes.select(heroId)
		if not ok and message then
			showStatus(message)
		end
	end)

	preview.changed:Connect(refreshDetail)
	heroes.heroId.changed:Connect(refreshButton)
	heroes.pending.changed:Connect(refreshButton)
	refreshDetail()

	return {
		root = root,
		width = Theme.Size.HeroList + Theme.Size.MenuGap + Theme.Size.HeroDetail,
		onOpen = function()
			-- Al abrir, mostrar el héroe equipado y redibujar (las teclas pueden haber cambiado).
			local current = heroes.heroId:get() or Heroes.DEFAULT_ID
			if preview:get() == current then
				refreshDetail()
			else
				preview:set(current)
			end
		end,
	}
end

return HeroMenu

--[[
	Menú de ajustes: buscador, reinicio, registro de actualizaciones y una
	sección plegable por cada grupo de Settings.sections. Cada fila se dibuja
	según el tipo de ajuste (toggle, slider, keybind, choice) y queda
	sincronizada con SettingsController, así que reiniciar o cargar los datos
	guardados actualiza todo solo.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Changelog = require(Shared:WaitForChild("Changelog"))
local Settings = require(Shared:WaitForChild("Settings"))

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local RESET_TEXT = "REINICIAR CONFIGURACIÓN"
local RESET_CONFIRM_TEXT = "¿SEGURO? PULSA DE NUEVO PARA CONFIRMAR"
local RESET_CONFIRM_TIME = 3
local SLIDER_ROW_HEIGHT = 58
-- La misma pulsación que abre la captura de tecla (por ejemplo, el botón A del mando) no se asigna.
local CAPTURE_GRACE = 0.15

local ACCENTS = {
	["á"] = "a",
	["é"] = "e",
	["í"] = "i",
	["ó"] = "o",
	["ú"] = "u",
	["ü"] = "u",
	["ñ"] = "n",
	["Á"] = "a",
	["É"] = "e",
	["Í"] = "i",
	["Ó"] = "o",
	["Ú"] = "u",
	["Ü"] = "u",
	["Ñ"] = "n",
}

local GAMEPAD_INPUTS = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
}

-- Para buscar sin importar mayúsculas ni tildes: "Cámara" coincide con "camara".
local function normalize(text: string): string
	local plain = string.gsub(text, utf8.charpattern, ACCENTS)
	local trimmed = string.match(string.lower(plain), "^%s*(.-)%s*$")
	return trimmed or ""
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

type Entry = {
	row: GuiObject,
	searchText: string,
}

type Group = {
	title: string,
	collapsed: boolean,
	searchable: boolean,
	header: GuiObject,
	headerLabel: TextLabel,
	entries: { Entry },
}

-- Reasignación de tecla en curso.
type Capture = {
	id: string,
	box: TextLabel,
	startedAt: number,
}

local SettingsMenu = {}

function SettingsMenu.new(deps: { settings: any, layout: Components.LayoutContext })
	local settings, layout = deps.settings, deps.layout

	local root = Components.panel({
		Name = "SettingsMenu",
		Size = UDim2.fromOffset(Theme.Size.Settings, 0),
		Visible = false,
	})
	local scroll, scrollLayout = Components.scroll({ Parent = root })
	Components.fitHeight(scroll, scrollLayout, layout, Theme.Size.PanelPadding * 2)

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local groups: { Group } = {}
	local searching = false
	local applyFilter: () -> ()

	local function addGroup(title: string, collapsed: boolean, searchable: boolean): Group
		local header = Components.row({ Name = title, LayoutOrder = nextOrder(), Parent = scroll })
		local headerLabel = Components.label({
			FontFace = Theme.Fonts.Bold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = header,
		})
		local group: Group = {
			title = title,
			collapsed = collapsed,
			searchable = searchable,
			header = header,
			headerLabel = headerLabel,
			entries = {},
		}
		header.Activated:Connect(function()
			if searching then
				return -- mientras se busca, todas las secciones con resultados quedan abiertas
			end
			group.collapsed = not group.collapsed
			applyFilter()
		end)
		table.insert(groups, group)
		return group
	end

	local function addEntry(group: Group, row: GuiObject, searchText: string)
		row.LayoutOrder = nextOrder()
		row.Parent = scroll
		table.insert(group.entries, { row = row, searchText = normalize(searchText) })
	end

	local function settingLabel(text: string, props: Components.Props?): TextLabel
		local label = Components.label({
			Text = text,
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -28, 1, 0),
		})
		if props then
			for key, value in props do
				(label :: any)[key] = value
			end
		end
		return label
	end

	-- Captura de teclas ------------------------------------------------------------

	local capture: Capture? = nil

	local function renderKey(id: string, box: TextLabel)
		box.Text = Components.formatKey(settings.get(id))
		box.BackgroundColor3 = Theme.Colors.KeyBackground
		box.TextColor3 = Theme.Colors.Text
	end

	local function stopCapture()
		local current = capture
		if not current then
			return
		end
		capture = nil
		renderKey(current.id, current.box)
		-- Se libera al final del frame, así otros listeners de la misma pulsación la siguen ignorando.
		task.defer(function()
			settings.capturing:set(capture ~= nil)
		end)
	end

	local function startCapture(id: string, box: TextLabel)
		stopCapture()
		capture = { id = id, box = box, startedAt = os.clock() }
		settings.capturing:set(true)
		box.Text = "..."
		box.BackgroundColor3 = Theme.Colors.Accent
		box.TextColor3 = Theme.Colors.Panel
	end

	UserInputService.InputBegan:Connect(function(input)
		local current = capture
		if not current or os.clock() - current.startedAt < CAPTURE_GRACE then
			return
		end
		if isPointer(input) or input.KeyCode == Enum.KeyCode.Escape then
			stopCapture() -- clic afuera o Escape: cancelar
			return
		end
		local fromKeyboard = input.UserInputType == Enum.UserInputType.Keyboard
		if not (fromKeyboard or GAMEPAD_INPUTS[input.UserInputType]) or input.KeyCode.Name == "Unknown" then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		settings.set(current.id, input.KeyCode.Name) -- las teclas reservadas se rechazan solas
		stopCapture()
	end)

	-- Filas por tipo de ajuste -------------------------------------------------------

	local function toggleRow(setting: Settings.Setting): GuiObject
		local row = Components.row({ Name = setting.id })
		local box = create("Frame", {
			Name = "State",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(12, 12),
			BorderSizePixel = 0,
			Parent = row,
		}, { Corner = Components.corner(2) })
		settingLabel(setting.label, {
			Position = UDim2.fromOffset(38, 0),
			Size = UDim2.new(1, -52, 1, 0),
			Parent = row,
		})

		row.Activated:Connect(function()
			settings.set(setting.id, not settings.get(setting.id))
		end)
		settings.observe(setting.id, function(enabled)
			box.BackgroundColor3 = if enabled then Theme.Colors.On else Theme.Colors.Off
		end)
		return row
	end

	local function sliderRow(setting: Settings.Setting): GuiObject
		local min = setting.min :: number
		local max = setting.max :: number

		local row = create("Frame", {
			Name = setting.id,
			Size = UDim2.new(1, 0, 0, SLIDER_ROW_HEIGHT),
			BackgroundColor3 = Theme.Colors.Row,
			BackgroundTransparency = Theme.Transparency.Row,
			BorderSizePixel = 0,
		}, {
			Corner = Components.corner(4),
			Padding = Components.padding(8, 14),
		})
		settingLabel(setting.label, {
			Position = UDim2.new(),
			Size = UDim2.new(1, -64, 0, 20),
			Parent = row,
		})
		local valueLabel = Components.label({
			Name = "Value",
			FontFace = Theme.Fonts.Bold,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(64, 20),
			Parent = row,
		})

		-- Zona táctil más alta que la barra visible, para que sea fácil de agarrar.
		local hitbox = create("TextButton", {
			Name = "Hitbox",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 22),
			Parent = row,
		})
		local bar = create("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundColor3 = Theme.Colors.Track,
			BorderSizePixel = 0,
			Parent = hitbox,
		}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local fill = create("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Theme.Colors.Accent,
			BorderSizePixel = 0,
			Parent = bar,
		}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local knob = create("Frame", {
			Name = "Knob",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = Theme.Colors.Text,
			BorderSizePixel = 0,
			Parent = bar,
		}, { Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }) })

		local dragging = false
		local function setFromX(x: number)
			local alpha = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
			settings.set(setting.id, min + alpha * (max - min)) -- Settings.clean lo redondea al step
		end

		hitbox.InputBegan:Connect(function(input)
			if isPointer(input) then
				dragging = true
				scroll.ScrollingEnabled = false -- que arrastrar el slider no mueva la lista en móvil
				setFromX(input.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			local moving = input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			if dragging and moving then
				setFromX(input.Position.X)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if dragging and isPointer(input) then
				dragging = false
				scroll.ScrollingEnabled = true
			end
		end)

		settings.observe(setting.id, function(value)
			local alpha = (value - min) / (max - min)
			fill.Size = UDim2.fromScale(alpha, 1)
			knob.Position = UDim2.fromScale(alpha, 0.5)
			valueLabel.Text = tostring(value) .. (setting.suffix or "")
		end)
		return row
	end

	local function keybindRow(setting: Settings.Setting): GuiObject
		local row = Components.row({ Name = setting.id })
		settingLabel(setting.label, { Size = UDim2.new(1, -100, 1, 0), Parent = row })
		local box = create("TextLabel", {
			Name = "Key",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BorderSizePixel = 0,
			FontFace = Theme.Fonts.Bold,
			TextSize = Theme.TextSize.Small + 2,
			Parent = row,
		}, {
			Corner = Components.corner(4),
			Padding = Components.padding(0, 10),
			MinWidth = create("UISizeConstraint", { MinSize = Vector2.new(44, 26) }),
		})

		row.Activated:Connect(function()
			startCapture(setting.id, box)
		end)
		settings.observe(setting.id, function()
			if not (capture and capture.box == box) then
				renderKey(setting.id, box)
			end
		end)
		return row
	end

	local function choiceRow(setting: Settings.Setting): GuiObject
		local options = setting.options :: { string }
		local row = Components.row({ Name = setting.id })
		settingLabel(setting.label, { Size = UDim2.new(1, -160, 1, 0), Parent = row })
		local valueLabel = Components.label({
			Name = "Value",
			FontFace = Theme.Fonts.Bold,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.new(0, 140, 1, 0),
			Parent = row,
		})

		row.Activated:Connect(function()
			local index = table.find(options, settings.get(setting.id)) or 0
			settings.set(setting.id, options[index % #options + 1])
		end)
		settings.observe(setting.id, function(value)
			valueLabel.Text = "<  " .. value .. "  >"
		end)
		return row
	end

	local ROW_BUILDERS = {
		toggle = toggleRow,
		slider = sliderRow,
		keybind = keybindRow,
		choice = choiceRow,
	}

	-- Contenido ----------------------------------------------------------------------

	local searchBox = create("TextBox", {
		Name = "Search",
		Size = UDim2.new(1, 0, 0, Theme.Size.Row),
		BackgroundColor3 = Theme.Colors.Row,
		BackgroundTransparency = Theme.Transparency.Row,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Text = "",
		PlaceholderText = "BUSCAR",
		PlaceholderColor3 = Theme.Colors.TextMuted,
		TextColor3 = Theme.Colors.Text,
		FontFace = Theme.Fonts.Bold,
		TextSize = Theme.TextSize.Body,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	}, { Corner = Components.corner(4) })

	local resetButton = Components.row({ Name = "Reset", LayoutOrder = nextOrder(), Parent = scroll })
	local resetLabel = Components.label({
		Text = RESET_TEXT,
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Theme.Colors.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = resetButton,
	})

	local confirming = false
	local confirmToken = 0
	resetButton.Activated:Connect(function()
		confirmToken += 1
		if confirming then
			confirming = false
			resetLabel.Text = RESET_TEXT
			settings.reset()
			return
		end
		confirming = true
		resetLabel.Text = RESET_CONFIRM_TEXT
		local token = confirmToken
		task.delay(RESET_CONFIRM_TIME, function()
			if token == confirmToken then
				confirming = false
				resetLabel.Text = RESET_TEXT
			end
		end)
	end)

	local noResults = Components.label({
		Name = "NoResults",
		Text = "Sin resultados",
		TextColor3 = Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, Theme.Size.Row),
		Visible = false,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})

	local changelogGroup = addGroup("Registro de actualizaciones", true, false)
	for _, entry in Changelog do
		local lines = { string.format("v%s · %s", entry.version, entry.date) }
		for _, note in entry.notes do
			table.insert(lines, "•  " .. note)
		end
		local paragraph = Components.paragraph({
			Name = "v" .. entry.version,
			Text = table.concat(lines, "\n"),
			TextSize = Theme.TextSize.Small + 1,
			BackgroundColor3 = Theme.Colors.Row,
			BackgroundTransparency = Theme.Transparency.Row,
			LineHeight = 1.15,
		})
		Components.padding(8, 14).Parent = paragraph
		addEntry(changelogGroup, paragraph, "")
	end

	for index, section in Settings.sections do
		local group = addGroup(section.title, index ~= 1, true)
		for _, setting in section.items do
			addEntry(group, ROW_BUILDERS[setting.kind](setting), setting.label)
		end
	end

	-- Búsqueda y plegado ---------------------------------------------------------------

	function applyFilter()
		local query = normalize(searchBox.Text)
		searching = query ~= ""
		local anyVisible = false

		for _, group in groups do
			local titleMatches = searching and string.find(normalize(group.title), query, 1, true) ~= nil
			local groupHasMatch = false

			for _, entry in group.entries do
				local matches = not searching
					or (group.searchable and (titleMatches or string.find(entry.searchText, query, 1, true) ~= nil))
				entry.row.Visible = matches and (searching or not group.collapsed)
				groupHasMatch = groupHasMatch or matches
			end

			group.header.Visible = not searching or groupHasMatch
			anyVisible = anyVisible or group.header.Visible
			local expanded = searching or not group.collapsed
			group.headerLabel.Text = (if expanded then "[-]  " else "[+]  ") .. Components.upper(group.title)
		end

		noResults.Visible = searching and not anyVisible
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(applyFilter)
	applyFilter()

	return {
		root = root,
		width = Theme.Size.Settings,
		onClose = function()
			stopCapture()
			searchBox:ReleaseFocus()
		end,
	}
end

return SettingsMenu

--[[
	Piezas reutilizables de la interfaz. Devuelven instancias sin padre (salvo
	que se pase Parent en props) para que cada menú las ubique donde quiera.
	En todas, `props` pisa los valores por defecto.
]]
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

export type Props = { [string]: any }

-- Lo que necesitan los menús para no salirse de la pantalla.
export type LayoutContext = {
	getScale: () -> number, -- escala actual de la UI (UIScale)
	getMaxHeight: () -> number, -- alto disponible para un menú, en unidades sin escalar
	changed: any, -- Signal que se dispara cuando cambia alguno de los dos
}

local Components = {}

local function merge(defaults: Props, overrides: Props?): Props
	local result = table.clone(defaults)
	if overrides then
		for key, value in overrides do
			result[key] = value
		end
	end
	return result
end

-- Texto ---------------------------------------------------------------------

local UPPER_ACCENTS = {
	["á"] = "Á",
	["é"] = "É",
	["í"] = "Í",
	["ó"] = "Ó",
	["ú"] = "Ú",
	["ü"] = "Ü",
	["ñ"] = "Ñ",
}

-- string.upper solo convierte ASCII; esto también convierte vocales con tilde y la ñ.
function Components.upper(text: string): string
	local upper = string.gsub(string.upper(text), utf8.charpattern, UPPER_ACCENTS)
	return upper
end

local KEY_LABELS = {
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	LeftShift = "LShift",
	RightShift = "RShift",
	LeftControl = "LCtrl",
	RightControl = "RCtrl",
	LeftAlt = "LAlt",
	RightAlt = "RAlt",
	Space = "Espacio",
	Return = "Enter",
	Backspace = "Borrar",
	CapsLock = "Bloq",
}

-- Nombre corto de una tecla para mostrar ("One" -> "1", "ButtonX" -> "X").
function Components.formatKey(keyName: string): string
	local label = KEY_LABELS[keyName]
	if label then
		return label
	end
	local short = string.gsub(keyName, "^Button", "")
	return short
end

-- Layout ----------------------------------------------------------------------

function Components.corner(radius: number?): UICorner
	return create("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Size.Corner) })
end

function Components.padding(vertical: number, horizontal: number?): UIPadding
	local h = horizontal or vertical
	return create("UIPadding", {
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
		PaddingLeft = UDim.new(0, h),
		PaddingRight = UDim.new(0, h),
	})
end

function Components.list(props: Props?): UIListLayout
	return create(
		"UIListLayout",
		merge({
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, Theme.Size.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, props)
	)
end

-- Elementos -------------------------------------------------------------------

function Components.label(props: Props?): TextLabel
	return create(
		"TextLabel",
		merge({
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			FontFace = Theme.Fonts.Medium,
			TextSize = Theme.TextSize.Body,
			TextColor3 = Theme.Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, props)
	)
end

-- Texto de varias líneas que crece en alto según su contenido.
function Components.paragraph(props: Props?): TextLabel
	return Components.label(merge({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = Theme.TextSize.Small,
	}, props))
end

-- Un icono puede ser una imagen ("rbxassetid://...") o un texto/emoji provisorio.
function Components.icon(value: string, props: Props?): GuiObject
	if string.find(value, "^rbxasset") or string.find(value, "^rbxthumb") then
		return create(
			"ImageLabel",
			merge({ BackgroundTransparency = 1, Image = value, ScaleType = Enum.ScaleType.Fit }, props)
		)
	end
	return create(
		"TextLabel",
		merge({
			BackgroundTransparency = 1,
			Text = value,
			TextScaled = true,
			FontFace = Theme.Fonts.Regular,
			TextColor3 = Theme.Colors.Text,
		}, props)
	)
end

-- Cuadro de color con el icono de un héroe.
function Components.iconTile(icon: string, color: Color3, size: number): Frame
	return create("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.4),
		BorderSizePixel = 0,
	}, {
		Corner = Components.corner(math.floor(size / 4)),
		Stroke = create("UIStroke", { Color = color, Thickness = 1, Transparency = 0.2 }),
		Icon = Components.icon(icon, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.68, 0.68),
		}),
	})
end

-- Aclara el fondo del botón al pasar el mouse (o al seleccionarlo con mando).
-- Devuelve una función para cambiar su color base (por ejemplo, para marcarlo como activo).
function Components.hoverable(button: GuiButton, baseColor: Color3): (Color3) -> ()
	local base = baseColor
	local hovered = false

	local function apply()
		local target = if hovered then base:Lerp(Color3.new(1, 1, 1), 0.1) else base
		TweenService:Create(button, Theme.Tween.Fast, { BackgroundColor3 = target }):Play()
	end

	local function setHovered(value: boolean)
		hovered = value
		apply()
	end

	button.MouseEnter:Connect(function()
		setHovered(true)
	end)
	button.MouseLeave:Connect(function()
		setHovered(false)
	end)
	button.SelectionGained:Connect(function()
		setHovered(true)
	end)
	button.SelectionLost:Connect(function()
		setHovered(false)
	end)

	button.BackgroundColor3 = base
	return function(newBase: Color3)
		base = newBase
		apply()
	end
end

-- Fila clickeable de ancho completo, la pieza base de las listas.
function Components.row(props: Props?): (TextButton, (Color3) -> ())
	local button = create(
		"TextButton",
		merge({
			Size = UDim2.new(1, 0, 0, Theme.Size.Row),
			BackgroundColor3 = Theme.Colors.Row,
			BackgroundTransparency = Theme.Transparency.Row,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
		}, props),
		{ Corner = Components.corner(4) }
	)
	return button, Components.hoverable(button, button.BackgroundColor3)
end

-- Panel oscuro con lista vertical. Absorbe los clics para que no cierren el menú.
function Components.panel(props: Props?): Frame
	return create(
		"Frame",
		merge({
			BackgroundColor3 = Theme.Colors.Panel,
			BackgroundTransparency = Theme.Transparency.Panel,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.Y,
			Active = true,
		}, props),
		{
			Corner = Components.corner(8),
			Stroke = create("UIStroke", {
				Color = Theme.Colors.Stroke,
				Transparency = Theme.Transparency.Stroke,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Padding = Components.padding(Theme.Size.PanelPadding),
			Layout = Components.list(),
		}
	)
end

-- Lista con scroll vertical. Devuelve el ScrollingFrame y su UIListLayout.
function Components.scroll(props: Props?): (ScrollingFrame, UIListLayout)
	local layout = Components.list()
	local scroll = create(
		"ScrollingFrame",
		merge({
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 0),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = Theme.Colors.Text,
			ScrollBarImageTransparency = 0.6,
			VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
			Active = true,
		}, props),
		{ Layout = layout }
	)
	return scroll, layout
end

-- Ajusta el alto de un ScrollingFrame a su contenido sin pasar del alto disponible
-- (menos `reserved`, lo que ocupa el resto del panel). Se recalcula solo.
function Components.fitHeight(scroll: ScrollingFrame, layout: UIListLayout, ctx: LayoutContext, reserved: number?)
	local function refresh()
		local content = layout.AbsoluteContentSize.Y / ctx.getScale()
		local available = math.max(ctx.getMaxHeight() - (reserved or 0), 80)
		scroll.Size = UDim2.new(1, 0, 0, math.ceil(math.min(content, available)))
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refresh)
	ctx.changed:Connect(refresh)
	refresh()
end

return Components

-- Colores, fuentes y medidas de toda la interfaz. Cambiar el estilo empieza acá.

local function montserrat(weight: Enum.FontWeight, style: Enum.FontStyle?): Font
	return Font.new("rbxasset://fonts/families/Montserrat.json", weight, style or Enum.FontStyle.Normal)
end

local Theme = {
	Colors = {
		Panel = Color3.fromRGB(15, 15, 17),
		Row = Color3.fromRGB(32, 29, 28),
		RowActive = Color3.fromRGB(66, 58, 54),
		KeyBackground = Color3.fromRGB(62, 57, 54),
		Track = Color3.fromRGB(70, 66, 64),
		SlotBackground = Color3.fromRGB(20, 20, 22),
		TopbarButton = Color3.fromRGB(18, 18, 21),
		Disabled = Color3.fromRGB(72, 70, 72),
		Text = Color3.fromRGB(240, 240, 240),
		TextMuted = Color3.fromRGB(170, 168, 172),
		Stroke = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(255, 200, 80),
		On = Color3.fromRGB(125, 200, 120),
		Off = Color3.fromRGB(215, 90, 90),
		Danger = Color3.fromRGB(235, 100, 95),
	},

	Transparency = {
		Panel = 0.25,
		Row = 0.08,
		Slot = 0.3,
		TopbarButton = 0.2,
		Stroke = 0.85,
	},

	Fonts = {
		Regular = montserrat(Enum.FontWeight.Regular),
		Medium = montserrat(Enum.FontWeight.Medium),
		Bold = montserrat(Enum.FontWeight.Bold),
		Title = montserrat(Enum.FontWeight.Bold, Enum.FontStyle.Italic),
	},

	TextSize = {
		Small = 12,
		Body = 15,
		Large = 18,
		Title = 22,
	},

	Size = {
		Row = 40,
		Gap = 4,
		Corner = 6,
		PanelPadding = 6,
		HeroList = 290,
		HeroDetail = 340,
		Settings = 360,
		MenuGap = 6, -- separación entre paneles de un mismo menú
		MenuTop = 8, -- distancia entre la barra superior y los menús
		ScreenMargin = 12,
	},

	Tween = {
		Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		Normal = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	},

	-- Iconos provisorios (emoji). Se pueden reemplazar por imágenes "rbxassetid://...".
	Icons = {
		Heroes = "⚔️",
		Settings = "⚙️",
	},
}

return Theme

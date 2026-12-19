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
		Ghost = Color3.fromRGB(255, 244, 230), -- barra fantasma: la vida que se acaba de perder
		Hurt = Color3.fromRGB(200, 20, 30), -- viñeta al recibir daño
	},

	-- Vida: el color va de Low a High según la fracción que queda.
	Health = {
		High = Color3.fromRGB(110, 210, 110),
		Mid = Color3.fromRGB(240, 200, 70),
		Low = Color3.fromRGB(230, 75, 65),
	},

	-- Tramos del contador de combo: desde `hits` golpes se usa ese color y se muestra el título.
	Combo = {
		{ hits = 2, color = Color3.fromRGB(240, 240, 240), title = nil },
		{ hits = 3, color = Color3.fromRGB(255, 225, 90), title = "¡BIEN!" },
		{ hits = 6, color = Color3.fromRGB(255, 160, 50), title = "¡BRUTAL!" },
		{ hits = 10, color = Color3.fromRGB(255, 70, 60), title = "¡IMPARABLE!" },
		{ hits = 15, color = Color3.fromRGB(240, 80, 255), title = "¡DEMENCIAL!" },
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
		Challenges = 340,
		MenuGap = 6, -- separación entre paneles de un mismo menú
		MenuTop = 8, -- distancia entre la barra superior y los menús
		ScreenMargin = 12,
	},

	Tween = {
		Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		Normal = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		Pop = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), -- se pasa y vuelve
		Fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	},

	-- Iconos provisorios (emoji). Se pueden reemplazar por imágenes "rbxassetid://...".
	Icons = {
		Heroes = "⚔️",
		Settings = "⚙️",
		Challenges = "🏆",
		Dummy = "🎯", -- personajes sin héroe (muñecos, NPC)
		Crown = "👑",
		Skull = "💀",
	},

	-- Sonidos de la interfaz (ver Sfx). Provisorios: son archivos que trae Roblox; reemplazalos
	-- por "rbxassetid://..." propios. Un texto vacío ("") desactiva ese sonido.
	Sounds = {
		Hit = { id = "rbxasset://sounds/swordslash.wav", volume = 0.35 },
		HeavyHit = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.5 },
		Blocked = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4 },
		Ready = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.3 },
		Denied = { id = "rbxasset://sounds/clickfast.wav", volume = 0.5 },
		AwakenReady = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 },
		Awaken = { id = "rbxasset://sounds/unsheath.wav", volume = 0.7 },
		KnockOut = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.8 },
		Defeated = { id = "rbxasset://sounds/uuhhh.mp3", volume = 0.6 },
		Reward = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.6 },
	},
}

return Theme

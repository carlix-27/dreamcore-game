--[[
	Carteles grandes en el tercio superior de la pantalla (despertar, K.O., rachas,
	niveles...). Se muestran de a uno; los que llegan mientras tanto esperan en cola.

	  banner.show(texto, opciones?)
	    color      color del título y de la línea (por defecto, el acento)
	    subtitle   texto chico debajo. Con `countdown`, puede llevar "%d" para los segundos.
	    size       tamaño del título (por defecto 46)
	    duration   segundos en pantalla (por defecto 1.6; con countdown, esos segundos)
	    countdown  segundos de la cuenta regresiva que muestra el subtítulo
	    stamp      entra "golpeando", como un sello (para K.O.)
	    interrupt  corta el cartel actual y vacía la cola (para lo más importante)
	    sound      nombre de un sonido de Theme.Sounds al aparecer
]]
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sfx)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)
local Components = require(script.Parent.Components)

export type Options = {
	color: Color3?,
	subtitle: string?,
	size: number?,
	duration: number?,
	countdown: number?,
	stamp: boolean?,
	interrupt: boolean?,
	sound: string?,
}

type Item = Options & { text: string }

local WIDTH = 640
local DEFAULT_SIZE = 46
local DEFAULT_DURATION = 1.6
local MAX_QUEUE = 4
local GAP = 0.15 -- segundos entre un cartel y el siguiente
local FADE_IN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_OUT = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local STAMP = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local Banner = {}

function Banner.new(deps: { parent: Instance })
	local root = create("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.26),
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = deps.parent,
	}, {
		Layout = Components.list({
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 2),
		}),
	})
	local scale = create("UIScale", { Parent = root })

	local title = Components.label({
		Name = "Title",
		FontFace = Theme.Fonts.Title,
		TextSize = DEFAULT_SIZE,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = root,
	})
	local divider = create("Frame", {
		Name = "Divider",
		Size = UDim2.fromOffset(WIDTH * 0.7, 3),
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = root,
	}, {
		Fade = create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	local subtitle = Components.label({
		Name = "Subtitle",
		FontFace = Theme.Fonts.Bold,
		TextSize = Theme.TextSize.Large,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = root,
	})

	local parts = { title, divider, subtitle }
	Motion.fade(parts, false)

	local queue: { Item } = {}
	local running = false
	local token = 0

	local function subtitleText(item: Item, remaining: number?): string
		local text = item.subtitle or ""
		if remaining then
			if string.find(text, "%d", 1, true) then
				return string.format(text, remaining)
			end
			return if text == "" then tostring(remaining) else text .. " " .. remaining
		end
		return text
	end

	local function present(item: Item)
		local color = item.color or Theme.Colors.Accent
		title.Text = item.text
		title.TextSize = item.size or DEFAULT_SIZE
		title.TextColor3 = color
		divider.BackgroundColor3 = color
		subtitle.Text = subtitleText(item, if item.countdown then math.ceil(item.countdown) else nil)
		subtitle.Visible = subtitle.Text ~= ""
		Motion.fade(parts, true, FADE_IN)
		if item.stamp then
			Motion.pop(scale, 2.4, STAMP)
		else
			Motion.pop(scale, 1.35)
		end
		if item.sound then
			Sfx.play(item.sound)
		end
	end

	local function run()
		running = true
		while #queue > 0 do
			local item = table.remove(queue, 1) :: Item
			token += 1
			local current = token
			present(item)

			local started = os.clock()
			local duration = item.duration or item.countdown or DEFAULT_DURATION
			while os.clock() - started < duration and token == current do
				if item.countdown then
					local remaining = math.max(math.ceil(item.countdown - (os.clock() - started)), 0)
					subtitle.Text = subtitleText(item, remaining)
				end
				task.wait(0.1)
			end
			if token == current then
				Motion.fade(parts, false, FADE_OUT)
				task.wait(FADE_OUT.Time + GAP)
			end
		end
		running = false
	end

	local banner = {}

	function banner.show(text: string, options: Options?)
		local item: Item = table.clone(options or {}) :: any
		item.text = text
		if item.interrupt then
			table.clear(queue)
			token += 1 -- el cartel actual termina en la próxima vuelta
		end
		if #queue >= MAX_QUEUE then
			table.remove(queue, 1)
		end
		table.insert(queue, item)
		if not running then
			task.spawn(run)
		end
	end

	return banner
end

return Banner

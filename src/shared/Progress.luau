--[[
	Progreso persistente del jugador: maestría por héroe, desafíos diarios y mejores
	marcas. Lo usan el servidor (server/Progress, que lo calcula y guarda) y el cliente
	(para mostrarlo).

	Maestría: cada héroe junta XP por separado. Del nivel 1 al 2 hacen falta LEVEL_STEP;
	cada nivel cuesta LEVEL_STEP más que el anterior (100, 200, 300...).
	  XP_PER_DAMAGE por punto de daño hecho, XP_PER_KNOCKOUT por K.O. y la recompensa de
	  cada desafío completado (va al héroe equipado en ese momento).

	Desafíos: DAILY_COUNT por día (UTC), elegidos de `pool` con una semilla del día, así
	que son los mismos para todos y el cliente los puede calcular sin preguntar. Al
	cambiar el día se reinicia el avance. Para sumar uno, agregarlo a `pool` con un id
	nuevo; `kind` dice qué lo hace avanzar:
	  damage       daño hecho
	  heroDamage   daño hecho con `heroId` equipado
	  knockouts    K.O.
	  combo        el combo más largo (golpes seguidos, ver Config.COMBO_WINDOW)
	  awaken       veces que se activa el despertar
	  guardBreaks  guardias rotas
]]
local Heroes = require(script.Parent.Heroes)

export type Kind = "damage" | "heroDamage" | "knockouts" | "combo" | "awaken" | "guardBreaks"

export type Challenge = {
	id: string,
	kind: Kind,
	target: number,
	reward: number, -- XP
	text: string,
	heroId: string?,
}

export type Daily = {
	day: number,
	progress: { [string]: number },
	done: { [string]: boolean },
}

export type Data = {
	mastery: { [string]: number }, -- idDelHéroe -> XP total
	daily: Daily,
	best: { combo: number, streak: number },
}

local Progress = {
	XP_PER_DAMAGE = 1,
	XP_PER_KNOCKOUT = 50,
	LEVEL_STEP = 100,
	MAX_LEVEL = 50,
	DAILY_COUNT = 3,
	DAY_LENGTH = 86400,
}

local pool: { Challenge } = {
	{ id = "damage_1500", kind = "damage", target = 1500, reward = 150, text = "Hacé 1500 de daño" },
	{ id = "damage_4000", kind = "damage", target = 4000, reward = 300, text = "Hacé 4000 de daño" },
	{ id = "knockouts_5", kind = "knockouts", target = 5, reward = 200, text = "Conseguí 5 K.O." },
	{ id = "knockouts_12", kind = "knockouts", target = 12, reward = 400, text = "Conseguí 12 K.O." },
	{ id = "combo_8", kind = "combo", target = 8, reward = 150, text = "Hacé un combo de 8 golpes" },
	{ id = "combo_15", kind = "combo", target = 15, reward = 300, text = "Hacé un combo de 15 golpes" },
	{ id = "awaken_3", kind = "awaken", target = 3, reward = 150, text = "Activá el despertar 3 veces" },
	{ id = "guard_5", kind = "guardBreaks", target = 5, reward = 150, text = "Rompé 5 guardias" },
}
for _, hero in Heroes.list do
	table.insert(pool, {
		id = "hero_" .. hero.id,
		kind = "heroDamage",
		target = 800,
		reward = 250,
		text = "Hacé 800 de daño con " .. hero.name,
		heroId = hero.id,
	})
end
Progress.pool = pool

-- Día (UTC) de una hora en segundos (os.time() o workspace:GetServerTimeNow()).
function Progress.dayNumber(time: number): number
	return math.floor(time / Progress.DAY_LENGTH)
end

local cachedDay: number? = nil
local cachedDaily: { Challenge } = {}

-- Los desafíos de ese día. Como mucho uno de "daño con un héroe".
function Progress.dailyFor(day: number): { Challenge }
	if cachedDay == day then
		return cachedDaily
	end
	local random = Random.new(day)
	local shuffled = table.clone(pool)
	for i = #shuffled, 2, -1 do
		local j = random:NextInteger(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end
	local picked = {}
	local hasHero = false
	for _, challenge in shuffled do
		if challenge.kind == "heroDamage" then
			if hasHero then
				continue
			end
			hasHero = true
		end
		table.insert(picked, challenge)
		if #picked == Progress.DAILY_COUNT then
			break
		end
	end
	cachedDay, cachedDaily = day, picked
	return picked
end

-- Nivel de maestría para ese XP, el XP ya hecho dentro del nivel y el que pide el nivel
-- (0 en el nivel máximo).
function Progress.levelFor(xp: number): (number, number, number)
	local level, remaining = 1, xp
	while level < Progress.MAX_LEVEL do
		local cost = Progress.LEVEL_STEP * level
		if remaining < cost then
			return level, remaining, cost
		end
		remaining -= cost
		level += 1
	end
	return Progress.MAX_LEVEL, 0, 0
end

function Progress.default(day: number?): Data
	return {
		mastery = {},
		daily = { day = day or 0, progress = {}, done = {} },
		best = { combo = 0, streak = 0 },
	}
end

local function amount(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0 -- value ~= value descarta NaN
	end
	return value
end

-- Combina datos sin validar (DataStore, red) con los defaults: solo héroes que existen y
-- desafíos del día guardado; números no negativos.
function Progress.sanitize(raw: any): Data
	local data = Progress.default()
	if typeof(raw) ~= "table" then
		return data
	end

	if typeof(raw.mastery) == "table" then
		for _, hero in Heroes.list do
			local xp = amount(raw.mastery[hero.id])
			if xp > 0 then
				data.mastery[hero.id] = xp
			end
		end
	end

	if typeof(raw.daily) == "table" then
		local day = math.floor(amount(raw.daily.day))
		data.daily.day = day
		local progress = if typeof(raw.daily.progress) == "table" then raw.daily.progress else {}
		local done = if typeof(raw.daily.done) == "table" then raw.daily.done else {}
		for _, challenge in Progress.dailyFor(day) do
			local value = math.min(amount(progress[challenge.id]), challenge.target)
			if value > 0 then
				data.daily.progress[challenge.id] = value
			end
			if done[challenge.id] == true then
				data.daily.done[challenge.id] = true
			end
		end
	end

	if typeof(raw.best) == "table" then
		data.best.combo = math.floor(amount(raw.best.combo))
		data.best.streak = math.floor(amount(raw.best.streak))
	end
	return data
end

return Progress

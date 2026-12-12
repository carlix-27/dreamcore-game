--[[
	Catálogo de héroes. Es la única fuente de verdad: el servidor valida contra
	esta lista y la UI se construye a partir de ella. Para agregar un héroe
	alcanza con sumar una entrada a `list`.

	icon: emoji provisorio o una imagen ("rbxassetid://123456"). Cuando haya
	arte propio, basta con reemplazar este campo.

	weapon: nombre de un arma de Weapons, que el servidor le pega en la mano.
	        Sin weapon, el héroe pelea sin arma.

	Cada habilidad tiene:
	  id:       único dentro del héroe. Con él se busca su lógica (la función del mismo
	            nombre en server/Combat/Moves/<idDelHéroe>) y su animación (Animations.Moves).
	  cooldown: segundos de espera para volver a usarla.
	  castTime: segundos que ocupa al jugador (no puede usar otra ni bloquear). Tiene que
	            cubrir lo que tarda su lógica. Si falta, vale Config.MOVE_CAST_TIME.
]]

-- Lo que la interfaz muestra de una habilidad o del despertar.
export type MoveInfo = {
	name: string,
	description: string,
}

export type Move = MoveInfo & {
	id: string,
	cooldown: number,
	castTime: number?,
}

export type Hero = {
	id: string,
	name: string,
	role: string,
	description: string,
	color: Color3,
	icon: string,
	stats: {
		damage: number, -- 1 a 5
		speed: number,
		defense: number,
		difficulty: number,
	},
	weapon: string?,
	moves: { Move }, -- 4 habilidades, una por tecla de habilidad (1-4 por defecto)
	awaken: MoveInfo, -- modo despertar / ultimate
}

local list: { Hero } = {
	{
		id = "brawler",
		name = "Puño de Hierro",
		role = "Luchador cuerpo a cuerpo",
		description = "Un peleador callejero que gana los duelos a fuerza de presión constante. Combos simples y mucho daño.",
		color = Color3.fromRGB(220, 70, 60),
		icon = "👊",
		stats = { damage = 5, speed = 3, defense = 3, difficulty = 1 },
		moves = {
			{
				id = "rafaga",
				name = "Ráfaga de nudillos",
				description = "Serie rápida de golpes frontales.",
				cooldown = 4,
				castTime = 0.6,
			},
			{
				id = "gancho",
				name = "Gancho ascendente",
				description = "Lanza al rival por el aire.",
				cooldown = 6,
			},
			{
				id = "embestida",
				name = "Embestida",
				description = "Carga hacia adelante y rompe guardias.",
				cooldown = 8,
				castTime = 0.5,
			},
			{
				id = "pisoton",
				name = "Pisotón sísmico",
				description = "Onda de choque a tu alrededor.",
				cooldown = 10,
				castTime = 0.5,
			},
		},
		awaken = { name = "Sangre Hirviente", description = "Más daño y golpes que no se pueden interrumpir." },
	},
	{
		id = "ronin",
		name = "Ronin Carmesí",
		role = "Espadachín",
		description = "Maestro de la espada que castiga cada error con cortes precisos. Brilla con buenos reflejos.",
		color = Color3.fromRGB(200, 45, 85),
		icon = "🗡️",
		weapon = "Katana",
		stats = { damage = 4, speed = 4, defense = 2, difficulty = 3 },
		moves = {
			{
				id = "tajo",
				name = "Tajo creciente",
				description = "Corte en arco que atraviesa la guardia.",
				cooldown = 4,
			},
			{
				id = "danza",
				name = "Danza de pétalos",
				description = "Encadena tres cortes mientras avanza.",
				cooldown = 7,
				castTime = 0.9,
			},
			{
				id = "estocada",
				name = "Estocada fantasma",
				description = "Atraviesa al rival y reaparece detrás.",
				cooldown = 9,
				castTime = 0.5,
			},
			{
				id = "filo",
				name = "Filo paciente",
				description = "Postura de contraataque durante un instante.",
				cooldown = 10,
				castTime = 0.8,
			},
		},
		awaken = { name = "Luna Carmesí", description = "Cada corte deja una estela que hace daño extra." },
	},
	{
		id = "storm",
		name = "Tormenta Viva",
		role = "Elementalista",
		description = "Controla el rayo para moverse más rápido que nadie. Frágil, pero muy difícil de alcanzar.",
		color = Color3.fromRGB(90, 170, 255),
		icon = "⚡",
		stats = { damage = 4, speed = 5, defense = 1, difficulty = 4 },
		moves = {
			{
				id = "descarga",
				name = "Descarga",
				description = "Proyectil eléctrico de largo alcance.",
				cooldown = 3,
			},
			{
				id = "salto",
				name = "Salto relámpago",
				description = "Teletransporte corto hacia donde mira la cámara.",
				cooldown = 6,
				castTime = 0.2,
			},
			{
				id = "campo",
				name = "Campo estático",
				description = "Zona que ralentiza a los enemigos.",
				cooldown = 12,
			},
			{
				id = "trueno",
				name = "Trueno descendente",
				description = "Rayo que cae sobre el objetivo marcado.",
				cooldown = 10,
				castTime = 0.7,
			},
		},
		awaken = { name = "Ojo del Huracán", description = "Vuelas un momento y lanzas rayos sin enfriamiento." },
	},
	{
		id = "shadow",
		name = "Sombra Errante",
		role = "Asesino",
		description = "Golpea desde donde nadie mira. Ideal para quienes dominan los dashes y los engaños.",
		color = Color3.fromRGB(140, 95, 210),
		icon = "🌙",
		weapon = "Daga",
		stats = { damage = 4, speed = 5, defense = 1, difficulty = 5 },
		moves = {
			{
				id = "kunai",
				name = "Kunai triple",
				description = "Lanza tres cuchillas en abanico.",
				cooldown = 4,
			},
			{
				id = "paso",
				name = "Paso sombrío",
				description = "Te vuelves invisible por un segundo.",
				cooldown = 10,
				castTime = 0.2,
			},
			{
				id = "cruz",
				name = "Corte en cruz",
				description = "Dos cortes rápidos que aturden.",
				cooldown = 6,
				castTime = 0.5,
			},
			{
				id = "senuelo",
				name = "Señuelo",
				description = "Deja un clon que recibe el siguiente golpe.",
				cooldown = 14,
			},
		},
		awaken = { name = "Noche Eterna", description = "Oscurece la arena y marca a todos los rivales." },
	},
	{
		id = "titan",
		name = "Coloso Blindado",
		role = "Tanque",
		description = "Una muralla con piernas. Aguanta lo que sea y castiga a quien se acerque demasiado.",
		color = Color3.fromRGB(150, 150, 160),
		icon = "🛡️",
		weapon = "Escudo",
		stats = { damage = 3, speed = 1, defense = 5, difficulty = 2 },
		moves = {
			{
				id = "escudo",
				name = "Golpe de escudo",
				description = "Empuja y aturde brevemente.",
				cooldown = 5,
			},
			{
				id = "carga",
				name = "Carga de toro",
				description = "Arrastra a los rivales en línea recta.",
				cooldown = 9,
				castTime = 0.7,
			},
			{
				id = "muralla",
				name = "Muralla",
				description = "Bloqueo que refleja proyectiles.",
				cooldown = 12,
				castTime = 1,
			},
			{
				id = "terremoto",
				name = "Terremoto",
				description = "Derriba a todos los enemigos cercanos.",
				cooldown = 12,
				castTime = 0.8,
			},
		},
		awaken = { name = "Fortaleza Viviente", description = "Reduce casi todo el daño recibido." },
	},
	{
		id = "monk",
		name = "Monje del Viento",
		role = "Artista marcial",
		description = "Fluye entre ataques y devuelve la fuerza del rival. Equilibrado y versátil.",
		color = Color3.fromRGB(90, 200, 160),
		icon = "🌪️",
		stats = { damage = 3, speed = 4, defense = 3, difficulty = 3 },
		moves = {
			{
				id = "palma",
				name = "Palma de aire",
				description = "Golpe a media distancia que empuja.",
				cooldown = 4,
			},
			{
				id = "patada",
				name = "Patada giratoria",
				description = "Barrido que golpea a varios rivales.",
				cooldown = 6,
			},
			{
				id = "flujo",
				name = "Flujo evasivo",
				description = "Esquiva automáticamente el próximo golpe.",
				cooldown = 12,
				castTime = 0.2,
			},
			{
				id = "torbellino",
				name = "Torbellino",
				description = "Atrae a los enemigos hacia el centro.",
				cooldown = 10,
				castTime = 0.6,
			},
		},
		awaken = { name = "Mente Serena", description = "Las esquivas recargan tus habilidades." },
	},
	{
		id = "inferno",
		name = "Brasa Salvaje",
		role = "Destructor",
		description = "Puro fuego y descontrol. Llena la arena de llamas y obliga a los rivales a moverse.",
		color = Color3.fromRGB(255, 130, 40),
		icon = "🔥",
		stats = { damage = 5, speed = 3, defense = 2, difficulty = 3 },
		moves = {
			{
				id = "bola",
				name = "Bola ígnea",
				description = "Proyectil que explota al impactar.",
				cooldown = 4,
			},
			{
				id = "ola",
				name = "Ola de llamas",
				description = "Fuego que avanza por el suelo.",
				cooldown = 7,
				castTime = 0.5,
			},
			{
				id = "puno",
				name = "Puño volcánico",
				description = "Golpe cargado que quema unos segundos.",
				cooldown = 8,
				castTime = 0.7,
			},
			{
				id = "columna",
				name = "Columna de fuego",
				description = "Pilar que lanza a los rivales hacia arriba.",
				cooldown = 10,
				castTime = 0.7,
			},
		},
		awaken = { name = "Corazón de Magma", description = "Tus ataques dejan charcos de lava." },
	},
	{
		id = "engineer",
		name = "Inventora Prodigio",
		role = "Tecnología",
		description = "Pelea con drones y trampas. Controla la zona y gana con la preparación.",
		color = Color3.fromRGB(235, 195, 65),
		icon = "🤖",
		stats = { damage = 3, speed = 3, defense = 2, difficulty = 4 },
		moves = {
			{
				id = "dron",
				name = "Dron láser",
				description = "Despliega un dron que dispara solo.",
				cooldown = 12,
			},
			{
				id = "mina",
				name = "Mina pulsar",
				description = "Trampa que aturde al pisarla.",
				cooldown = 10,
			},
			{
				id = "propulsores",
				name = "Propulsores",
				description = "Dash doble, también en el aire.",
				cooldown = 6,
				castTime = 0.3,
			},
			{
				id = "red",
				name = "Red eléctrica",
				description = "Inmoviliza al primer rival que toca.",
				cooldown = 10,
			},
		},
		awaken = { name = "Mecha Prototipo", description = "Te subes a un mecha con ataques nuevos." },
	},
}

local byId: { [string]: Hero } = {}
for _, hero in list do
	assert(byId[hero.id] == nil, "Héroe duplicado: " .. hero.id)
	assert(#hero.moves == 4, "El héroe " .. hero.id .. " debe tener 4 habilidades")
	local moveIds = {}
	for _, move in hero.moves do
		assert(move.id ~= "awaken", '"awaken" está reservado para el despertar (' .. hero.id .. ")")
		assert(not moveIds[move.id], "Habilidad duplicada: " .. hero.id .. "." .. move.id)
		moveIds[move.id] = true
	end
	byId[hero.id] = hero
end

local Heroes = {
	list = list,
	byId = byId,
	DEFAULT_ID = list[1].id,
}

-- Devuelve el héroe con ese id, o nil si no existe (acepta cualquier valor, útil para validar remotes).
function Heroes.get(id: any): Hero?
	if typeof(id) ~= "string" then
		return nil
	end
	return byId[id]
end

return Heroes

--[[
	IDs de las animaciones del juego. Se crean en Studio (Avatar > Animation Editor),
	se publican con "⋯ > Publish to Roblox" y el ID se pega acá: "rbxassetid://123456".

	  - Un ID vacío ("") significa que todavía no hay animación: la mecánica funciona
	    igual, solo que sin animar.
	  - La animación tiene que estar hecha para el mismo tipo de rig que usa el juego
	    (R6 o R15) y publicada por el mismo dueño que el juego (tu usuario o el grupo,
	    en el campo Creator al publicar). Si no, en el juego publicado no carga.
	  - La prioridad y si se repite las fija el código, no hace falta configurarlas al publicar.
	  - Para animar un arma, mirá la nota de Weapons sobre cómo armar el rig.
]]
local Animations = {
	-- Mientras corrés. Se repite: conviene que el último cuadro sea igual al primero.
	Run = "",

	-- Dash, una por dirección respecto de hacia dónde mira el personaje. No se repiten.
	DashFront = "",
	DashBack = "",
	DashLeft = "",
	DashRight = "",

	-- Pose de guardia mientras se bloquea. Se repite.
	Block = "",

	-- Emote de victoria tras un K.O. No se repite; se corta al moverse o recibir daño.
	-- Ajustes > "Omitir automáticamente el emote" lo desactiva.
	Victory = "",

	-- Habilidades de cada héroe, por id de héroe y de habilidad (los de Heroes).
	-- "awaken" es la animación al activar el despertar.
	Moves = {
		brawler = { rafaga = "", gancho = "", embestida = "", pisoton = "", awaken = "" },
		ronin = { tajo = "", danza = "", estocada = "", filo = "", awaken = "" },
		storm = { descarga = "", salto = "", campo = "", trueno = "", awaken = "" },
		shadow = { kunai = "", paso = "", cruz = "", senuelo = "", awaken = "" },
		titan = { escudo = "", carga = "", muralla = "", terremoto = "", awaken = "" },
		monk = { palma = "", patada = "", flujo = "", torbellino = "", awaken = "" },
		inferno = { bola = "", ola = "", puno = "", columna = "", awaken = "" },
		engineer = { dron = "", mina = "", propulsores = "", red = "", awaken = "" },
	} :: { [string]: { [string]: string } },
}

return table.freeze(Animations)

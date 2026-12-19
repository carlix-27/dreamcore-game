-- Registro de actualizaciones que se muestra en el menú de ajustes (la entrada más nueva primero).
export type Entry = {
	version: string,
	date: string,
	notes: { string },
}

local entries: { Entry } = {
	{
		version = "0.3.0",
		date = "19/12/2026",
		notes = {
			"Contador de combo, números de daño más grandes según el golpe y sacudida de cámara.",
			"Las habilidades destellan al volver a estar listas y tiemblan si están en cooldown.",
			"El despertar avisa cuando está listo, tiene cartel propio y muestra el tiempo que le queda.",
			"Barra de vida propia y del rival, casilla del dash y aviso de aturdido.",
			"K.O., kill feed, multikills, rachas con corona y marcador en la lista de jugadores.",
			"Maestría por héroe, desafíos diarios (botón Desafíos) y emote de victoria.",
			"Nuevo ajuste: Destellos de pantalla.",
		},
	},
	{
		version = "0.2.0",
		date = "12/12/2026",
		notes = {
			"Correr al avanzar y dash (Q).",
			"Habilidades de cada héroe con cooldown, bloqueo (F) y despertar (G).",
			"Armas provisorias para el Ronin, Sombra y el Coloso.",
			"Números de daño al golpear.",
		},
	},
	{
		version = "0.1.0",
		date = "12/12/2026",
		notes = {
			"Menú de selección de héroes con estadísticas y habilidades.",
			"Menú de ajustes con buscador, teclas reasignables y guardado automático.",
			"Barra de habilidades del héroe equipado.",
		},
	},
}

return entries

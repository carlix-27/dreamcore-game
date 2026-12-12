-- Registro de actualizaciones que se muestra en el menú de ajustes (la entrada más nueva primero).
export type Entry = {
	version: string,
	date: string,
	notes: { string },
}

local entries: { Entry } = {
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

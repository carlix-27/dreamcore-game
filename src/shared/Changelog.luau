-- Registro de actualizaciones que se muestra en el menú de ajustes (la entrada más nueva primero).
export type Entry = {
	version: string,
	date: string,
	notes: { string },
}

local entries: { Entry } = {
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

-- Constantes compartidas entre servidor y cliente.
local Config = {
	-- Segundos mínimos entre dos cambios de héroe del mismo jugador.
	HERO_CHANGE_COOLDOWN = 3,

	-- DataStore donde se guarda el perfil (héroe elegido + ajustes).
	-- Cambiar el sufijo de versión descarta los datos guardados anteriormente.
	PROFILE_STORE_NAME = "PlayerProfile_v1",

	-- Máximo que el servidor espera a que cargue un perfil antes de responder con defaults.
	PROFILE_WAIT_TIMEOUT = 15,

	-- El cliente agrupa los cambios de ajustes y los envía tras este tiempo sin cambios.
	SETTINGS_SAVE_DELAY = 1.5,

	-- Atributo del Player con el id del héroe equipado. Solo lo escribe el servidor.
	HERO_ATTRIBUTE = "HeroId",

	-- Atributo del Player con la carga del despertar (0-100). Lo escribirá el sistema de combate;
	-- la barra de habilidades solo lo muestra.
	AWAKEN_ATTRIBUTE = "AwakenMeter",
}

return table.freeze(Config)

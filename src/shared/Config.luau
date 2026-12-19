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

	-- Atributo del Player con su racha de K.O. actual. Lo escribe server/Combat/KnockOuts.
	STREAK_ATTRIBUTE = "Streak",

	-- Movimiento (studs por segundo). Hacia atrás o a los costados se camina; al avanzar,
	-- o en cualquier dirección con "Correr automáticamente", se corre. 16 es el default de Roblox.
	WALK_SPEED = 16,
	RUN_SPEED = 26,

	-- Dash: velocidad horizontal durante el impulso, cuánto dura (s) y espera entre dos dashes (s).
	-- La distancia recorrida es DASH_SPEED * DASH_DURATION.
	DASH_SPEED = 70,
	DASH_DURATION = 0.25,
	DASH_COOLDOWN = 1.5,

	-- Combate ------------------------------------------------------------------

	-- Segundos que una habilidad ocupa al jugador si no define su propio castTime.
	MOVE_CAST_TIME = 0.4,

	-- Bloqueo: fracción del daño que pasa al bloquear de frente (0.2 = 20 %) y velocidad
	-- al caminar bloqueando. Un golpe que rompe la guardia aturde GUARD_BREAK_STUN segundos.
	BLOCK_DAMAGE_MULTIPLIER = 0.2,
	BLOCK_WALK_SPEED = 8,
	GUARD_BREAK_STUN = 1.2,

	-- Despertar: carga por punto de daño hecho (la barra llena es 100), duración en
	-- segundos y multiplicador de daño mientras dura.
	AWAKEN_GAIN_PER_DAMAGE = 0.5,
	AWAKEN_DURATION = 20,
	AWAKEN_DAMAGE_MULTIPLIER = 1.25,

	-- Combo: golpes no bloqueados que llegan con menos de COMBO_WINDOW segundos entre sí.
	-- Lo usan el contador de la interfaz y los desafíos del servidor.
	COMBO_WINDOW = 2,

	-- K.O. y rachas ----------------------------------------------------------------

	-- Un K.O. se acredita a quien golpeó por última vez si fue hace menos de esto (s):
	-- así cuenta también empujar a alguien al vacío.
	KO_CREDIT_WINDOW = 10,
	-- K.O. seguidos con menos de esto entre sí (s) cuentan como doble, triple...
	MULTIKILL_WINDOW = 4,
	-- Racha desde la que se muestra la corona sobre el jugador y se anuncia cortarla.
	STREAK_BOUNTY = 3,

	-- Solo en Studio: muñecos de práctica frente al punto de aparición (0 = ninguno) y
	-- cajas rojas que muestran por un instante las zonas de golpe.
	STUDIO_TRAINING_DUMMIES = 3,
	STUDIO_SHOW_HITBOXES = true,
}

return table.freeze(Config)

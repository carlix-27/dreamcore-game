--[[
	Conecta los eventos del juego con el feedback de la interfaz: qué se ve y qué suena
	al pegar, al activar el despertar, cuando cae alguien o al subir de nivel. Las piezas
	(DamageNumbers, ComboCounter, Banner, ScreenEffects, KillFeed, Sfx) solo dibujan;
	el "cuándo" y "cuánto" está todo acá, para ajustarlo en un solo lugar.

	Recibir daño lo resuelve ScreenEffects por su cuenta (viñeta y sacudida).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Status = require(Shared:WaitForChild("Status"))

local Components = require(script.Parent.Components)
local DamageNumbers = require(script.Parent.DamageNumbers)
local Sfx = require(script.Parent.Sfx)
local Theme = require(script.Parent.Theme)

-- Desde este daño, un golpe suena y sacude como golpe fuerte.
local HEAVY_DAMAGE = 15
-- Cuánto sube el tono del sonido de golpe por cada golpe del combo (hasta COMBO_PITCH_CAP).
local COMBO_PITCH_STEP = 0.035
local COMBO_PITCH_CAP = 15

local MULTIKILLS = {
	[2] = "¡DOBLE K.O.!",
	[3] = "¡TRIPLE K.O.!",
	[4] = "¡CUÁDRUPLE K.O.!",
}
local MASSACRE = "¡MASACRE!" -- 5 o más

local STREAKS = {
	[3] = "¡EN RACHA!",
	[5] = "¡IMPARABLE!",
	[10] = "¡LEYENDA!",
}

local Feedback = {}

-- Un nombre que va dentro de un texto con "%d" (string.format) no debe tener "%" sueltos.
local function escapePercent(text: string): string
	local escaped = string.gsub(text, "%%", "%%%%")
	return escaped
end

local function streakTitle(streak: number): string?
	if STREAKS[streak] then
		return STREAKS[streak]
	end
	if streak > 10 and streak % 5 == 0 then
		return STREAKS[10]
	end
	return nil
end

function Feedback.start(deps: {
	heroes: any,
	settings: any,
	combat: any,
	progress: any?,
	hotbar: any,
	effects: any,
	banner: any,
	combo: any,
	killFeed: any,
})
	local heroes, settings, combat, progress = deps.heroes, deps.settings, deps.combat, deps.progress
	local effects, banner, combo, killFeed = deps.effects, deps.banner, deps.combo, deps.killFeed
	local player = Players.LocalPlayer

	local function currentHero(): Heroes.Hero?
		return Heroes.get(heroes.heroId:get())
	end

	-- Golpes propios ---------------------------------------------------------------

	combat.hitConfirmed:Connect(function(target: Model, damage: number, info: any)
		local hero = currentHero()
		if settings.get("damageNumbers") then
			DamageNumbers.show(target, damage, info, if hero then hero.color else nil)
		end
		if info.blocked then
			Sfx.play("Blocked")
			effects.shake(0.05)
			return
		end
		local hits = combo.add(damage)
		local heavy = damage >= HEAVY_DAMAGE or info.guardBreak or info.knockout
		local pitch = 1 + math.min(hits - 1, COMBO_PITCH_CAP) * COMBO_PITCH_STEP
		Sfx.play(if heavy then "HeavyHit" else "Hit", { pitch = pitch })
		effects.shake(if heavy then 0.3 else math.clamp(damage / 60, 0.06, 0.2))
	end)

	-- Despertar --------------------------------------------------------------------

	deps.hotbar.awakenReady:Connect(function()
		local hero = currentHero()
		banner.show("¡DESPERTAR LISTO!", {
			color = if hero then hero.color else nil,
			subtitle = "Pulsá " .. Components.formatKey(settings.get("keyAwaken")),
			size = 30,
			duration = 1.4,
			sound = "AwakenReady",
		})
	end)

	local function watchAwaken(character: Model)
		character:GetAttributeChangedSignal(Status.AWAKEN_END):Connect(function()
			local hero = currentHero()
			if not (hero and Status.isAwakened(character)) then
				return
			end
			effects.flash(hero.color, 0.5)
			effects.shake(0.55)
			banner.show(Components.upper(hero.awaken.name), {
				color = hero.color,
				subtitle = "¡DESPERTAR!",
				size = 54,
				stamp = true,
				interrupt = true,
				sound = "Awaken",
			})
		end)
	end
	player.CharacterAdded:Connect(watchAwaken)
	if player.Character then
		watchAwaken(player.Character)
	end

	-- K.O. -------------------------------------------------------------------------

	local function onKnockOut(data: any)
		if typeof(data) ~= "table" or typeof(data.victimName) ~= "string" then
			return
		end
		killFeed.push(data)

		if data.killer == player then
			effects.shake(0.7)
			effects.flash(Theme.Colors.Danger, 0.25)
			banner.show("K.O.", {
				color = Theme.Colors.Danger,
				subtitle = data.victimName,
				size = 84,
				duration = 1.2,
				stamp = true,
				interrupt = true,
				sound = "KnockOut",
			})
			local multikill = if typeof(data.multikill) == "number" then data.multikill else 1
			if multikill >= 2 then
				banner.show(MULTIKILLS[multikill] or MASSACRE, { color = Theme.Colors.Accent, size = 52, stamp = true })
			end
			local streak = if typeof(data.streak) == "number" then data.streak else 0
			local title = streakTitle(streak)
			if title then
				banner.show(title, {
					color = Theme.Colors.Accent,
					subtitle = string.format("%s %d K.O. seguidos", Theme.Icons.Crown, streak),
					size = 44,
				})
			end
			local ended = if typeof(data.endedStreak) == "number" then data.endedStreak else 0
			if ended >= Config.STREAK_BOUNTY then
				banner.show("¡RACHA CORTADA!", {
					color = Theme.Colors.On,
					subtitle = string.format("%s llevaba %d K.O. seguidos", data.victimName, ended),
					size = 40,
				})
			end
			combat.celebrate()
		elseif data.victim == player then
			local subtitle = "reaparecés en %d"
			if typeof(data.killerName) == "string" then
				local killerHero = Heroes.get(data.killerHeroId)
				local who = if killerHero
					then string.format("%s (%s)", data.killerName, killerHero.name)
					else data.killerName
				subtitle = "por " .. escapePercent(who) .. " · reaparecés en %d"
			end
			banner.show(if data.killerName then "DERROTADO" else "CAÍSTE", {
				color = Theme.Colors.Danger,
				subtitle = subtitle,
				size = 56,
				countdown = Players.RespawnTime,
				interrupt = true,
				sound = "Defeated",
			})
		end
	end
	local knockOutRemote = Remotes.get("KnockOut") :: RemoteEvent
	knockOutRemote.OnClientEvent:Connect(onKnockOut)

	-- Progreso ---------------------------------------------------------------------

	if progress then
		progress.levelUp:Connect(function(heroId: string, level: number)
			local hero = Heroes.get(heroId)
			if not hero then
				return
			end
			effects.flash(hero.color, 0.2)
			banner.show(string.format("NIVEL %d", level), {
				color = hero.color,
				subtitle = "Maestría de " .. hero.name,
				size = 50,
				stamp = true,
				sound = "Reward",
			})
		end)
		progress.challengeCompleted:Connect(function(challenge: any)
			banner.show("¡DESAFÍO COMPLETADO!", {
				color = Theme.Colors.On,
				subtitle = string.format("%s · +%d XP", challenge.text, challenge.reward),
				size = 36,
				duration = 2,
				sound = "Reward",
			})
		end)
	end
end

return Feedback

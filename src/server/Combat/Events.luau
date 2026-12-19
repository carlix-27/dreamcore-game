--[[
	Señales del combate en el servidor, para que otros sistemas (K.O., progreso)
	reaccionen sin que Kit ni CombatService los conozcan.

	  hit(atacante: Player, objetivo: Model, daño: number, info: HitInfo)
	      después de aplicar el daño de un golpe.
	  knockout(datos: KnockOuts.KnockOut)
	      cuando cae un personaje (jugador o NPC), con o sin asesino.
	  awaken(jugador: Player)
	      cuando un jugador activa el despertar.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("State"))

export type HitInfo = {
	blocked: boolean,
	guardBreak: boolean,
	awakened: boolean,
	knockout: boolean,
}

return {
	hit = State.Signal.new(),
	knockout = State.Signal.new(),
	awaken = State.Signal.new(),
}

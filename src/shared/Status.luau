--[[
	Estados de combate de un personaje. Son atributos de su Model: los escribe solo
	el servidor y todos los clientes los leen (movimiento, animaciones, interfaz).

	  StunEnd   (number)  hora del servidor en la que termina el aturdimiento.
	  AwakenEnd (number)  hora del servidor en la que termina el despertar.
	  Blocking  (boolean) está bloqueando.
	  LastHitBy (number)  UserId del último jugador que lo golpeó (para acreditar el K.O.).
	  LastHitAt (number)  hora del servidor de ese golpe.

	Las horas son de workspace:GetServerTimeNow(), que da lo mismo en el servidor y en
	los clientes. Así no hace falta ningún temporizador para "apagar" un estado.
]]
local Workspace = game:GetService("Workspace")

local Status = {
	STUN_END = "StunEnd",
	AWAKEN_END = "AwakenEnd",
	BLOCKING = "Blocking",
	LAST_HIT_BY = "LastHitBy",
	LAST_HIT_AT = "LastHitAt",
}

local function isBefore(model: Instance, attribute: string): boolean
	local value = model:GetAttribute(attribute)
	return typeof(value) == "number" and value > Workspace:GetServerTimeNow()
end

function Status.isStunned(model: Instance): boolean
	return isBefore(model, Status.STUN_END)
end

function Status.isAwakened(model: Instance): boolean
	return isBefore(model, Status.AWAKEN_END)
end

function Status.isBlocking(model: Instance): boolean
	return model:GetAttribute(Status.BLOCKING) == true
end

return table.freeze(Status)

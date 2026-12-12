--[[
	Tormenta Viva (elementalista, sin arma). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Proyectil eléctrico de largo alcance.
function Moves.descarga(ctx: Context)
	-- Provisorio: golpe en línea instantáneo. Un proyectil sería una pieza que avanza y
	-- golpea al tocar a alguien.
	if Kit.wait(ctx, 0.1) then
		Kit.front(ctx, Vector3.new(3, 3, 40), { damage = 9 })
	end
end

-- Teletransporte corto hacia donde mira la cámara.
function Moves.salto(ctx: Context)
	-- Usa hacia dónde mira el personaje. Para usar la cámara, el cliente tendría que
	-- mandar su dirección junto con el pedido.
	Kit.blink(ctx, 18)
end

-- Zona que ralentiza a los enemigos.
function Moves.campo(_ctx: Context)
	-- TODO: hace falta un estado de "ralentizado" (como Status.STUN_END) que el
	-- MovementController de cada jugador respete bajando su velocidad.
end

-- Rayo que cae sobre el objetivo marcado.
function Moves.trueno(ctx: Context)
	local target = Kit.ahead(ctx, 18)
	if Kit.wait(ctx, 0.5) then
		Kit.at(ctx, target, 7, { damage = 16, stun = 0.8 })
	end
end

-- Ojo del Huracán: vuelas un momento y lanzas rayos sin enfriamiento.
function Moves.awaken(_ctx: Context)
	-- TODO: vuelo y habilidades sin cooldown mientras dura.
end

return Moves

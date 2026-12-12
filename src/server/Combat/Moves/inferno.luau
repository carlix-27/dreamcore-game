--[[
	Brasa Salvaje (destructor, sin arma). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Proyectil que explota al impactar.
function Moves.bola(ctx: Context)
	-- Provisorio: golpe en línea instantáneo. Falta el proyectil y la explosión en área.
	if Kit.wait(ctx, 0.1) then
		Kit.front(ctx, Vector3.new(4, 4, 35), { damage = 12 })
	end
end

-- Fuego que avanza por el suelo.
function Moves.ola(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(6, 3, 25), { damage = 10, knockback = 25 })
	end
end

-- Golpe cargado que quema unos segundos.
function Moves.puno(ctx: Context)
	-- Falta la quemadura (daño repetido unos segundos después del golpe).
	if Kit.wait(ctx, 0.45) then
		Kit.front(ctx, Vector3.new(5, 5, 6), { damage = 18, knockback = 55 })
	end
end

-- Pilar que lanza a los rivales hacia arriba.
function Moves.columna(ctx: Context)
	local target = Kit.ahead(ctx, 14)
	if Kit.wait(ctx, 0.45) then
		Kit.at(ctx, target, 6, { damage = 14, launch = 45, stun = 0.8 })
	end
end

-- Corazón de Magma: tus ataques dejan charcos de lava.
function Moves.awaken(_ctx: Context)
	-- TODO: zonas en el suelo que hacen daño a quien las pisa.
end

return Moves

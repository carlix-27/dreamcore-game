--[[
	Sombra Errante (asesino, Daga). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Lanza tres cuchillas en abanico.
function Moves.kunai(ctx: Context)
	-- Provisorio: una zona ancha en línea. Los kunais de verdad serían tres proyectiles.
	if Kit.wait(ctx, 0.1) then
		Kit.front(ctx, Vector3.new(8, 3, 25), { damage = 9 })
	end
end

-- Te vuelves invisible por un segundo.
function Moves.paso(_ctx: Context)
	-- TODO: volver transparentes las piezas del personaje (y su arma) durante 1 s.
end

-- Dos cortes rápidos que aturden.
function Moves.cruz(ctx: Context)
	if not Kit.wait(ctx, 0.15) then
		return
	end
	Kit.front(ctx, Vector3.new(5, 5, 6), { damage = 6 })
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(5, 5, 6), { damage = 6, stun = 1 })
	end
end

-- Deja un clon que recibe el siguiente golpe.
function Moves.senuelo(_ctx: Context)
	-- TODO: clonar el personaje (sin scripts) donde está, y que desaparezca al recibir un golpe.
end

-- Noche Eterna: oscurece la arena y marca a todos los rivales.
function Moves.awaken(_ctx: Context)
	-- TODO: oscurecer la iluminación y resaltar a los rivales solo para este jugador.
end

return Moves

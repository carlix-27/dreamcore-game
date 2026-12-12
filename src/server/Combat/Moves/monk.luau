--[[
	Monje del Viento (artista marcial, sin arma). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Golpe a media distancia que empuja.
function Moves.palma(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(4, 4, 12), { damage = 8, knockback = 60 })
	end
end

-- Barrido que golpea a varios rivales.
function Moves.patada(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.around(ctx, 7, { damage = 9, knockback = 25, stun = 0.4 })
	end
end

-- Esquiva automáticamente el próximo golpe.
function Moves.flujo(_ctx: Context)
	-- TODO: marcar al personaje; el próximo Kit.hit que reciba se anula y le quita la marca.
end

-- Atrae a los enemigos hacia el centro.
function Moves.torbellino(ctx: Context)
	if Kit.wait(ctx, 0.2) then
		Kit.around(ctx, 14, { damage = 6, knockback = -35, stun = 0.6 })
	end
end

-- Mente Serena: las esquivas recargan tus habilidades.
function Moves.awaken(_ctx: Context)
	-- TODO: depende de Flujo evasivo y de poder reducir cooldowns desde el servidor.
end

return Moves

--[[
	Coloso Blindado (tanque, Escudo). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Empuja y aturde brevemente.
function Moves.escudo(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(5, 5, 5), { damage = 8, knockback = 45, stun = 0.5 })
	end
end

-- Arrastra a los rivales en línea recta.
function Moves.carga(ctx: Context)
	Kit.lunge(ctx, 45, 0.5)
	for _ = 1, 3 do
		if not Kit.wait(ctx, 0.15) then
			return
		end
		Kit.front(ctx, Vector3.new(5, 5, 5), { damage = 4, knockback = 45 })
	end
end

-- Bloqueo que refleja proyectiles.
function Moves.muralla(_ctx: Context)
	-- TODO: cuando existan proyectiles, que los que lleguen de frente vuelvan hacia quien los lanzó.
end

-- Derriba a todos los enemigos cercanos.
function Moves.terremoto(ctx: Context)
	if Kit.wait(ctx, 0.35) then
		Kit.around(ctx, 14, { damage = 10, launch = 25, stun = 1 })
	end
end

-- Fortaleza Viviente: reduce casi todo el daño recibido.
function Moves.awaken(_ctx: Context)
	-- TODO: que Kit.hit reduzca el daño a los personajes despertados de este héroe.
end

return Moves

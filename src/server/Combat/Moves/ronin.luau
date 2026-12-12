--[[
	Ronin Carmesí (espadachín, Katana). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Corte en arco que atraviesa la guardia.
function Moves.tajo(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(7, 5, 7), { damage = 11, knockback = 20, guardBreak = true })
	end
end

-- Encadena tres cortes mientras avanza.
function Moves.danza(ctx: Context)
	for _ = 1, 3 do
		Kit.lunge(ctx, 30, 0.15)
		if not Kit.wait(ctx, 0.2) then
			return
		end
		Kit.front(ctx, Vector3.new(6, 5, 6), { damage = 6, stun = 0.4 })
	end
end

-- Atraviesa al rival y reaparece detrás.
function Moves.estocada(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(4, 5, 16), { damage = 14, stun = 0.5 })
		Kit.blink(ctx, 16)
	end
end

-- Postura de contraataque durante un instante.
function Moves.filo(_ctx: Context)
	-- TODO: marcar al personaje unos 0.8 s; si en ese tiempo recibe un golpe, Kit.hit lo
	-- anula y le devuelve un corte al atacante.
end

-- Luna Carmesí: cada corte deja una estela que hace daño extra.
function Moves.awaken(_ctx: Context)
	-- TODO: mientras dura, que cada golpe del ronin deje una zona que hace daño unos segundos.
end

return Moves

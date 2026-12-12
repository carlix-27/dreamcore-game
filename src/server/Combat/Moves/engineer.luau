--[[
	Inventora Prodigio (tecnología, sin arma). Ver brawler para cómo se arma cada habilidad.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Despliega un dron que dispara solo.
function Moves.dron(_ctx: Context)
	-- TODO: una pieza que sigue al jugador unos segundos y cada tanto golpea al rival más cercano.
end

-- Trampa que aturde al pisarla.
function Moves.mina(_ctx: Context)
	-- TODO: una pieza en el suelo que, al tocarla un rival, lo aturde y desaparece.
end

-- Dash doble, también en el aire.
function Moves.propulsores(ctx: Context)
	Kit.lunge(ctx, 70, 0.15)
	if Kit.wait(ctx, 0.15) then
		Kit.lunge(ctx, 70, 0.15)
	end
end

-- Inmoviliza al primer rival que toca.
function Moves.red(ctx: Context)
	-- Provisorio: inmoviliza a todos los que estén en la línea, no solo al primero.
	if Kit.wait(ctx, 0.1) then
		Kit.front(ctx, Vector3.new(4, 4, 20), { damage = 5, stun = 1.5 })
	end
end

-- Mecha Prototipo: te subes a un mecha con ataques nuevos.
function Moves.awaken(_ctx: Context)
	-- TODO: cambiar temporalmente el modelo y las habilidades del jugador.
end

return Moves

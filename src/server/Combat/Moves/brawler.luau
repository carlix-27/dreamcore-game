--[[
	Puño de Hierro (luchador cuerpo a cuerpo, sin arma).

	Una función por habilidad con el mismo nombre que su id en Heroes, más `awaken`
	para el despertar (el aumento de daño y el resaltado ya los aplica CombatService).
	Los números son provisorios: ajustalos al probar y hacé coincidir cada Kit.wait con
	el momento del golpe en la animación. Ver Kit para todas las herramientas.
]]
local Kit = require(script.Parent.Parent.Kit)

type Context = Kit.Context

local Moves = {}

-- Serie rápida de golpes frontales.
function Moves.rafaga(ctx: Context)
	for _ = 1, 3 do
		if not Kit.wait(ctx, 0.15) then
			return
		end
		Kit.front(ctx, Vector3.new(4, 5, 5), { damage = 4, stun = 0.4 })
	end
end

-- Lanza al rival por el aire.
function Moves.gancho(ctx: Context)
	if Kit.wait(ctx, 0.15) then
		Kit.front(ctx, Vector3.new(4, 5, 5), { damage = 10, launch = 35, stun = 0.8 })
	end
end

-- Carga hacia adelante y rompe guardias.
function Moves.embestida(ctx: Context)
	Kit.lunge(ctx, 55, 0.25)
	if Kit.wait(ctx, 0.2) then
		Kit.front(ctx, Vector3.new(5, 5, 6), { damage = 12, knockback = 50, guardBreak = true })
	end
end

-- Onda de choque a tu alrededor.
function Moves.pisoton(ctx: Context)
	if Kit.wait(ctx, 0.25) then
		Kit.around(ctx, 10, { damage = 12, knockback = 35, stun = 0.6 })
	end
end

-- Sangre Hirviente: más daño y golpes que no se pueden interrumpir.
function Moves.awaken(_ctx: Context)
	-- TODO: que los golpes recibidos no aturdan mientras dura (por ejemplo, que Kit.stun
	-- ignore a los personajes con un estado "imparable").
end

return Moves

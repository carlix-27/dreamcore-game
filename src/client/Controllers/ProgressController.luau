--[[
	Progreso del jugador local (maestría, desafíos diarios, mejores marcas), tal como lo
	manda el servidor. Las reglas están en shared/Progress.

	  data:               Value con el Progress.Data actual (nil hasta que carga).
	  levelUp:            Signal (idDelHéroe, nivel) al subir de nivel de maestría.
	  challengeCompleted: Signal (desafío: Progress.Challenge) al completar uno.
	  load():             pide el progreso guardado (bloquea hasta que responde).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Progress"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local State = require(Shared:WaitForChild("State"))

local getRemote = Remotes.get("GetProgress") :: RemoteFunction
local updatedRemote = Remotes.get("ProgressUpdated") :: RemoteEvent

local ProgressController = {
	data = State.Value.new(nil),
	levelUp = State.Signal.new(),
	challengeCompleted = State.Signal.new(),
}

local function announce(old: Progress.Data, new: Progress.Data)
	for heroId, xp in new.mastery do
		local before = Progress.levelFor(old.mastery[heroId] or 0)
		local after = Progress.levelFor(xp)
		if after > before then
			ProgressController.levelUp:Fire(heroId, after)
		end
	end
	if new.daily.day ~= old.daily.day then
		return -- día nuevo: lo "completado" de ayer no cuenta
	end
	for _, challenge in Progress.dailyFor(new.daily.day) do
		if new.daily.done[challenge.id] and not old.daily.done[challenge.id] then
			ProgressController.challengeCompleted:Fire(challenge)
		end
	end
end

local function apply(raw: any)
	local new = Progress.sanitize(raw)
	local old = ProgressController.data:get()
	ProgressController.data:set(new)
	if old then
		announce(old, new)
	end
end

updatedRemote.OnClientEvent:Connect(apply)

function ProgressController.load()
	local ok, raw = pcall(getRemote.InvokeServer, getRemote)
	if not ok then
		warn("[Progress] No se pudo cargar el progreso:", raw)
		return
	end
	-- Si mientras tanto llegó una actualización, es más nueva que esta respuesta.
	if raw ~= nil and ProgressController.data:get() == nil then
		apply(raw)
	end
end

return ProgressController

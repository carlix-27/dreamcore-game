--[[
	Punto único para los RemoteEvents/RemoteFunctions del juego.
	El servidor los crea con Remotes.setup(); el cliente los obtiene con Remotes.get().
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local DEFINITIONS = {
	SelectHero = "RemoteFunction", -- (heroId) -> (ok: boolean, mensajeDeError: string?)
	GetSettings = "RemoteFunction", -- () -> ajustes guardados del jugador
	SaveSettings = "RemoteEvent", -- (ajustes) el servidor los valida y guarda
	UseMove = "RemoteEvent", -- (casilla: 1-4 | "awaken") el servidor valida y ejecuta la habilidad
	SetBlocking = "RemoteEvent", -- (activo: boolean) empezar o dejar de bloquear
	-- servidor -> atacante: (objetivo: Model, daño: number, info: { blocked, guardBreak, awakened, knockout })
	HitConfirmed = "RemoteEvent",
	-- servidor -> todos: un personaje cayó. Ver server/Combat/KnockOuts para los campos.
	KnockOut = "RemoteEvent",
	GetProgress = "RemoteFunction", -- () -> progreso guardado del jugador (maestría, desafíos, marcas)
	ProgressUpdated = "RemoteEvent", -- servidor -> jugador: (progreso) cada vez que cambia
}

local Remotes = {}

function Remotes.setup()
	assert(RunService:IsServer(), "Remotes.setup() solo se puede llamar desde el servidor")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for name, className in DEFINITIONS do
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Remotes.get(name: string): any
	assert(DEFINITIONS[name], "Remote desconocido: " .. name)
	return ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name)
end

return Remotes

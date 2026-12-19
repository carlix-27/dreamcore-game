--[[
	Sonidos de la interfaz y del feedback de combate (no posicionales).

	  Sfx.play("Hit")                 reproduce Theme.Sounds.Hit
	  Sfx.play("Hit", { pitch = 1.2 }) más agudo (y más rápido)

	Van al SoundGroup "SFX" (lo crea el servidor), así que respetan el volumen de
	Ajustes > Audio. Un id vacío no suena.
]]
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local Theme = require(script.Parent.Theme)

local MAX_LIFETIME = 6

local templates: { [string]: Sound } = {}

-- Se crean al cargar para que el primer golpe no espere a que baje el archivo.
for name, sound in Theme.Sounds do
	if sound.id ~= "" then
		local template = Instance.new("Sound")
		template.Name = "Sfx_" .. name
		template.SoundId = sound.id
		template.Volume = sound.volume
		templates[name] = template
	end
end

task.spawn(function()
	local list = {}
	for _, template in templates do
		table.insert(list, template)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
end)

task.spawn(function()
	local group = SoundService:WaitForChild("SFX", 30)
	for _, template in templates do
		template.SoundGroup = group :: SoundGroup?
	end
end)

local Sfx = {}

function Sfx.play(name: string, options: { pitch: number? }?)
	local template = templates[name]
	if not template then
		return
	end
	local sound = template:Clone()
	sound.PlaybackSpeed = if options and options.pitch then options.pitch else 1
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, MAX_LIFETIME) -- por si no carga y nunca termina
	sound:Play()
end

return Sfx

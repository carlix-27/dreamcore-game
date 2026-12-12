--[[
	Punto de entrada del cliente: monta la interfaz, arranca el movimiento (correr
	y dash) y el combate (habilidades y bloqueo), carga los ajustes guardados y
	aplica los ajustes que no son de la interfaz (cámara y audio).
]]
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local CombatController = require(script.Parent.Controllers.CombatController)
local HeroController = require(script.Parent.Controllers.HeroController)
local MovementController = require(script.Parent.Controllers.MovementController)
local SettingsController = require(script.Parent.Controllers.SettingsController)
local App = require(script.Parent.UI.App)

-- La mochila de Roblox usa las teclas 1-9 para equipar herramientas; acá son de las habilidades.
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

local ui = App.mount(HeroController, SettingsController, CombatController)
MovementController.start()
CombatController.start(ui.hotbar.activated)

-- Arranca con los valores por defecto y se actualiza cuando responde el servidor.
task.spawn(SettingsController.load)

-- Cámara ---------------------------------------------------------------------

local function applyFieldOfView()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = SettingsController.get("fieldOfView")
	end
end
SettingsController.observe("fieldOfView", applyFieldOfView)
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(applyFieldOfView)

-- Audio (los SoundGroup los crea el servidor) -------------------------------

for settingId, groupName in { musicVolume = "Music", sfxVolume = "SFX" } do
	task.spawn(function()
		local group = SoundService:WaitForChild(groupName) :: SoundGroup
		SettingsController.observe(settingId, function(volume)
			group.Volume = volume / 100
		end)
	end)
end

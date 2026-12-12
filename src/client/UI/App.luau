--[[
	Arma toda la interfaz: crea las ScreenGui, la barra superior, los menús y la
	barra de habilidades, y se encarga de abrir/cerrar y ubicar los menús.

	  - Solo hay un menú abierto a la vez (Value `activeMenu`).
	  - Cada menú se despliega debajo de su botón, sin salirse de la pantalla.
	  - Un clic/toque fuera de la interfaz, o B en el mando, cierra el menú.

	Para sumar un menú: crear el módulo (debe devolver { root, width, onOpen?, onClose? }),
	agregar su botón en TOPBAR_ITEMS y registrarlo en `menus`.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("State"))

local Components = require(script.Parent.Components)
local HeroMenu = require(script.Parent.HeroMenu)
local Hotbar = require(script.Parent.Hotbar)
local SettingsMenu = require(script.Parent.SettingsMenu)
local Theme = require(script.Parent.Theme)
local TopBar = require(script.Parent.TopBar)
local create = require(script.Parent.Create)

export type Menu = {
	root: GuiObject,
	width: number,
	onOpen: (() -> ())?,
	onClose: (() -> ())?,
}

local TOPBAR_ITEMS: { TopBar.Item } = {
	{ id = "heroes", label = "Héroes", icon = Theme.Icons.Heroes },
	{ id = "settings", icon = Theme.Icons.Settings },
}

local SLIDE_DISTANCE = 10

local App = {}

function App.mount(heroes: any, settings: any, combat: any?)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Menús y barra de habilidades: debajo de la barra de Roblox, respetando notch y bordes.
	local mainGui = create("ScreenGui", {
		Name = "MainUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,
	})
	local uiScale = create("UIScale", { Parent = mainGui })

	-- Botones dentro de la propia barra superior de Roblox. No se escalan: siguen su alto.
	local topGui = create("ScreenGui", {
		Name = "TopBarUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets,
		DisplayOrder = 10,
		Parent = playerGui,
	})

	local layout: Components.LayoutContext = {
		changed = State.Signal.new(),
		getScale = function()
			return uiScale.Scale
		end,
		getMaxHeight = function()
			return (mainGui.AbsoluteSize.Y - Theme.Size.MenuTop - Theme.Size.ScreenMargin) / uiScale.Scale
		end,
	}
	mainGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout.changed:Fire()
	end)
	settings.observe("uiScale", function(percent)
		uiScale.Scale = percent / 100
		layout.changed:Fire()
	end)

	local activeMenu = State.Value.new(nil)
	local buttons = TopBar.new(topGui, TOPBAR_ITEMS, activeMenu)

	local menus: { [string]: Menu } = {
		heroes = HeroMenu.new({ heroes = heroes, settings = settings, layout = layout }),
		settings = SettingsMenu.new({ settings = settings, layout = layout }),
	}
	for _, menu in menus do
		menu.root.ZIndex = 2 -- por encima de la barra de habilidades si se superponen
		menu.root.Parent = mainGui
	end

	-- Posición horizontal del menú: alineado con su botón, sin salirse por la derecha.
	local function menuX(menu: Menu, button: GuiObject): number
		local scale = uiScale.Scale
		local margin = Theme.Size.ScreenMargin
		local x = (button.AbsolutePosition.X - mainGui.AbsolutePosition.X) / scale
		local maxX = mainGui.AbsoluteSize.X / scale - menu.width - margin
		return math.clamp(x, margin, math.max(margin, maxX))
	end

	activeMenu:observe(function(openId)
		for id, menu in menus do
			if id == openId then
				local x = menuX(menu, buttons[id])
				menu.root.Position = UDim2.fromOffset(x, Theme.Size.MenuTop - SLIDE_DISTANCE)
				menu.root.Visible = true
				if menu.onOpen then
					menu.onOpen()
				end
				TweenService:Create(menu.root, Theme.Tween.Normal, {
					Position = UDim2.fromOffset(x, Theme.Size.MenuTop),
				}):Play()
			elseif menu.root.Visible then
				menu.root.Visible = false
				if menu.onClose then
					menu.onClose()
				end
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if activeMenu:get() == nil then
			return
		end
		local pointer = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		-- gameProcessed es true si el clic cayó sobre la interfaz (los paneles son Active).
		if (pointer and not gameProcessed) or input.KeyCode == Enum.KeyCode.ButtonB then
			activeMenu:set(nil)
		end
	end)

	local hotbar = Hotbar.new({ parent = mainGui, heroes = heroes, settings = settings, combat = combat })

	return {
		activeMenu = activeMenu,
		hotbar = hotbar,
	}
end

return App

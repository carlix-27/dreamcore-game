--[[
	Arma toda la interfaz: crea las ScreenGui, la barra superior, los menús, el HUD de
	pelea (vida, barra de habilidades, combo, kill feed, carteles) y los efectos de
	pantalla, y se encarga de abrir/cerrar y ubicar los menús.

	  - Solo hay un menú abierto a la vez (Value `activeMenu`).
	  - Cada menú se despliega debajo de su botón, sin salirse de la pantalla.
	  - Un clic/toque fuera de la interfaz, o B en el mando, cierra el menú.

	Para sumar un menú: crear el módulo (debe devolver { root, width, onOpen?, onClose? }),
	agregar su botón en TOPBAR_ITEMS y registrarlo en `menus`.

	Distribución del HUD:
	  abajo al centro    vida propia + barra de habilidades
	  arriba al centro   vida del rival
	  tercio superior    carteles (Banner)
	  izquierda          contador de combo
	  derecha            kill feed
	  pantalla completa  viñeta y destellos (ScreenGui aparte, debajo del resto)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("State"))

local Banner = require(script.Parent.Banner)
local ChallengesMenu = require(script.Parent.ChallengesMenu)
local ComboCounter = require(script.Parent.ComboCounter)
local Components = require(script.Parent.Components)
local Feedback = require(script.Parent.Feedback)
local HealthBars = require(script.Parent.HealthBars)
local HeroMenu = require(script.Parent.HeroMenu)
local Hotbar = require(script.Parent.Hotbar)
local KillFeed = require(script.Parent.KillFeed)
local Overheads = require(script.Parent.Overheads)
local ScreenEffects = require(script.Parent.ScreenEffects)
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

export type Deps = {
	heroes: any, -- HeroController
	settings: any, -- SettingsController
	combat: any, -- CombatController
	movement: any, -- MovementController
	progress: any, -- ProgressController
}

local TOPBAR_ITEMS: { TopBar.Item } = {
	{ id = "heroes", label = "Héroes", icon = Theme.Icons.Heroes },
	{ id = "challenges", label = "Desafíos", icon = Theme.Icons.Challenges },
	{ id = "settings", icon = Theme.Icons.Settings },
}

local SLIDE_DISTANCE = 10
local HUD_BOTTOM = 16 -- distancia del HUD inferior al borde de la pantalla

local App = {}

function App.mount(deps: Deps)
	local heroes, settings, combat = deps.heroes, deps.settings, deps.combat
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Menús y HUD: debajo de la barra de Roblox, respetando notch y bordes.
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

	-- Viñeta y destellos: toda la pantalla (sin márgenes) y por debajo del HUD.
	local effectsGui = create("ScreenGui", {
		Name = "EffectsUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = -1,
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
		heroes = HeroMenu.new({ heroes = heroes, settings = settings, layout = layout, progress = deps.progress }),
		challenges = ChallengesMenu.new({ progress = deps.progress, layout = layout }),
		settings = SettingsMenu.new({ settings = settings, layout = layout }),
	}
	for _, menu in menus do
		menu.root.ZIndex = 2 -- por encima del HUD si se superponen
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

	-- HUD ----------------------------------------------------------------------------

	-- Abajo al centro, de arriba hacia abajo: vida propia y barra de habilidades.
	local bottom = create("Frame", {
		Name = "BottomHud",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -HUD_BOTTOM),
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Parent = mainGui,
	}, {
		Layout = Components.list({
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			Padding = UDim.new(0, 10),
		}),
	})

	local health = HealthBars.new({ top = mainGui, width = Hotbar.WIDTH, combat = combat })
	health.own.LayoutOrder = 1
	health.own.Parent = bottom

	local hotbar = Hotbar.new({
		parent = bottom,
		heroes = heroes,
		settings = settings,
		combat = combat,
		movement = deps.movement,
	})
	hotbar.root.LayoutOrder = 2

	Overheads.start()
	Feedback.start({
		heroes = heroes,
		settings = settings,
		combat = combat,
		progress = deps.progress,
		hotbar = hotbar,
		effects = ScreenEffects.new({ parent = effectsGui, settings = settings }),
		banner = Banner.new({ parent = mainGui }),
		combo = ComboCounter.new({ parent = mainGui }),
		killFeed = KillFeed.new({ parent = mainGui }),
	})

	return {
		activeMenu = activeMenu,
		hotbar = hotbar,
	}
end

return App

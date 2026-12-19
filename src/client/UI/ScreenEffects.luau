--[[
	Efectos de pantalla completa del jugador local.

	  shake(cantidad)  suma "trauma" (0 a 1) a la cámara; decae solo. El giro es trauma²,
	                   así un golpe chico apenas mueve y uno grande sacude de verdad.
	                   Respeta Ajustes > Sacudida de cámara.
	  flash(color, fuerza?)  destello de pantalla completa (fuerza 0 a 1).

	Y por su cuenta, mirando la vida del propio personaje:
	  - viñeta roja en los bordes al recibir daño (más fuerte cuanto más daño), con un
	    sacudón proporcional;
	  - latido de la viñeta con poca vida;
	  - al morir, la pantalla pierde el color hasta reaparecer.

	La viñeta y los destellos respetan Ajustes > Destellos de pantalla.

	La sacudida gira la cámara después de que la mueve el script de Roblox y deshace
	ese giro antes del cuadro siguiente, para que no se acumule.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

local TRAUMA_DECAY = 1.8 -- por segundo
local MAX_PITCH = 2.4 -- grados
local MAX_YAW = 2.4
local MAX_ROLL = 1.6
local SHAKE_FREQUENCY = 22

local VIGNETTE_DEPTH = 0.22 -- fracción de la pantalla que ocupa el borde de arriba y el de abajo
local VIGNETTE_OPACITY = 0.6 -- opacidad máxima en el borde
local HURT_DECAY = 1.6 -- por segundo
local LOW_HEALTH = 0.3 -- por debajo de esta fracción de vida late la viñeta
local HEARTBEAT_SPEED = 6

local DEATH_FADE = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLASH_FADE = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local ScreenEffects = {}

function ScreenEffects.new(deps: { parent: Instance, settings: any })
	local settings = deps.settings
	local player = Players.LocalPlayer

	local trauma = 0
	local hurt = 0
	local lowHealth = 0
	local applied: CFrame? = nil
	local seed = math.random() * 1000

	-- Viñeta: cuatro bordes con degradé, sin imágenes.
	local vignette = create("Frame", {
		Name = "Vignette",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = deps.parent,
	})
	local edges: { Frame } = {}
	local function edge(name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number)
		table.insert(
			edges,
			create("Frame", {
				Name = name,
				AnchorPoint = anchor,
				Position = position,
				Size = size,
				BackgroundColor3 = Theme.Colors.Hurt,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Parent = vignette,
			}, {
				-- El punto 0 del degradé (opaco) queda en el borde de la pantalla.
				Gradient = create("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(0, 1) }),
			})
		)
	end
	local side = VIGNETTE_DEPTH * 0.6
	edge("Top", UDim2.fromScale(1, VIGNETTE_DEPTH), UDim2.fromScale(0, 0), Vector2.zero, 90)
	edge("Bottom", UDim2.fromScale(1, VIGNETTE_DEPTH), UDim2.fromScale(0, 1), Vector2.new(0, 1), -90)
	edge("Left", UDim2.fromScale(side, 1), UDim2.fromScale(0, 0), Vector2.zero, 0)
	edge("Right", UDim2.fromScale(side, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)

	local flashFrame = create("Frame", {
		Name = "Flash",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = deps.parent,
	})

	local effects = {}

	function effects.shake(amount: number)
		trauma = math.clamp(trauma + amount, 0, 1)
	end

	function effects.flash(color: Color3, strength: number?)
		if not settings.get("screenFlashes") then
			return
		end
		flashFrame.BackgroundColor3 = color
		flashFrame.BackgroundTransparency = 1 - math.clamp(strength or 0.45, 0, 1)
		TweenService:Create(flashFrame, FLASH_FADE, { BackgroundTransparency = 1 }):Play()
	end

	-- Cámara ---------------------------------------------------------------------

	RunService:BindToRenderStep("CameraShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local camera = Workspace.CurrentCamera
		if applied and camera then
			camera.CFrame *= applied:Inverse()
		end
		applied = nil
	end)

	RunService:BindToRenderStep("CameraShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if trauma <= 0 then
			return
		end
		trauma = math.max(trauma - TRAUMA_DECAY * dt, 0)
		local camera = Workspace.CurrentCamera
		if not camera or not settings.get("cameraShake") then
			return
		end
		local power = trauma * trauma
		local t = os.clock() * SHAKE_FREQUENCY
		local offset = CFrame.Angles(
			math.rad(MAX_PITCH * power * math.noise(t, 0, seed)),
			math.rad(MAX_YAW * power * math.noise(0, t, seed)),
			math.rad(MAX_ROLL * power * math.noise(t, t, seed))
		)
		camera.CFrame *= offset
		applied = offset
	end)

	-- Viñeta ---------------------------------------------------------------------

	local shownTransparency = 1
	RunService.RenderStepped:Connect(function(dt)
		hurt = math.max(hurt - HURT_DECAY * dt, 0)
		local intensity = 0
		if settings.get("screenFlashes") then
			local beat = 0.55 + 0.45 * math.sin(os.clock() * HEARTBEAT_SPEED)
			intensity = math.max(hurt, lowHealth * beat * 0.8)
		end
		local transparency = 1 - intensity * VIGNETTE_OPACITY
		if math.abs(transparency - shownTransparency) > 0.003 then
			shownTransparency = transparency
			for _, frame in edges do
				frame.BackgroundTransparency = transparency
			end
		end
	end)

	-- Personaje propio -------------------------------------------------------------

	local deathEffect: ColorCorrectionEffect? = nil

	local function clearDeathEffect()
		local effect = deathEffect
		deathEffect = nil
		if effect then
			local tween = TweenService:Create(effect, Theme.Tween.Fade, { Saturation = 0, Brightness = 0 })
			tween.Completed:Once(function()
				effect:Destroy()
			end)
			tween:Play()
		end
	end

	local function onDied()
		hurt = 0
		lowHealth = 0
		local camera = Workspace.CurrentCamera
		if not camera or deathEffect then
			return
		end
		local effect = create("ColorCorrectionEffect", { Name = "DeathFade", Parent = camera })
		deathEffect = effect
		TweenService:Create(effect, DEATH_FADE, { Saturation = -0.85, Brightness = -0.08 }):Play()
	end

	local function onCharacterAdded(character: Model)
		clearDeathEffect()
		hurt = 0
		lowHealth = 0
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		local last = humanoid.Health
		humanoid.HealthChanged:Connect(function(health)
			local max = math.max(humanoid.MaxHealth, 1)
			if health < last then
				local lost = (last - health) / max
				hurt = math.min(1, hurt + 0.35 + lost * 2)
				effects.shake(0.2 + lost * 1.5)
			end
			last = health
			local ratio = health / max
			lowHealth = if health > 0 and ratio < LOW_HEALTH then 1 - ratio / LOW_HEALTH else 0
		end)
		humanoid.Died:Once(onDied)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	return effects
end

return ScreenEffects

--[[
	Pega en la mano de cada personaje el arma de su héroe (Heroes.weapon), al aparecer
	y al cambiar de héroe. Lo hace el servidor para que todos los jugadores la vean.

	El arma se une con un Motor6D (no un Weld) para que las animaciones puedan moverla,
	y sus piezas no chocan, no pesan y no las detectan las zonas de golpe. Ver Weapons
	para los modelos, la posición en la mano y cómo animar con el arma puesta.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Heroes = require(Shared:WaitForChild("Heroes"))
local Weapons = require(Shared:WaitForChild("Weapons"))

-- Atributo que marca el arma dentro del personaje, para poder sacarla.
local WEAPON_ATTRIBUTE = "Weapon"
local HAND_TIMEOUT = 5

local function findHand(character: Model, humanoid: Humanoid, side: string): BasePart?
	local name = if humanoid.RigType == Enum.HumanoidRigType.R15 then side .. "Hand" else side .. " Arm"
	local hand = character:WaitForChild(name, HAND_TIMEOUT)
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function findAsset(name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Weapons")
	return folder and folder:FindFirstChild(name)
end

-- Devuelve lo que se cuelga del personaje y la pieza por la que se agarra.
local function build(name: string, weapon: Weapons.Weapon): (Instance, BasePart?)
	local asset = findAsset(name)
	if not asset then
		local part = Instance.new("Part")
		part.Name = name
		part.Size = weapon.size
		part.Color = weapon.color
		part.Material = weapon.material
		return part, part
	end

	local copy = asset:Clone()
	if copy:IsA("BasePart") then
		return copy, copy
	elseif copy:IsA("Model") then
		return copy, copy.PrimaryPart or copy:FindFirstChildWhichIsA("BasePart", true)
	end
	return copy, nil
end

local function prepareParts(weapon: Instance, handle: BasePart)
	local parts: { BasePart } = {}
	if weapon:IsA("BasePart") then
		table.insert(parts, weapon)
	end
	for _, descendant in weapon:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	for _, part in parts do
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		-- Las piezas sueltas de un modelo se sueldan a la principal; las que ya traen
		-- sus propias uniones se dejan como vienen.
		if part ~= handle and #part:GetJoints() == 0 then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		end
	end
end

local function unequip(character: Model)
	for _, child in character:GetChildren() do
		if child:GetAttribute(WEAPON_ATTRIBUTE) then
			child:Destroy()
		end
	end
end

local function equip(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and humanoid) then
		return
	end

	local hero = Heroes.get(player:GetAttribute(Config.HERO_ATTRIBUTE))
	local name = hero and hero.weapon
	local weapon = Weapons.get(name)
	local hand = if weapon then findHand(character, humanoid, weapon.hand) else nil

	-- Después de esperar la mano: si mientras tanto cambió algo, otro equip se encarga.
	if player.Character ~= character or Heroes.get(player:GetAttribute(Config.HERO_ATTRIBUTE)) ~= hero then
		return
	end
	unequip(character)
	if not (name and weapon and hand) then
		return
	end

	local model, handle = build(name, weapon)
	if not handle then
		warn("[WeaponService] El arma", name, "no tiene ninguna pieza para agarrarla")
		model:Destroy()
		return
	end
	model:SetAttribute(WEAPON_ATTRIBUTE, true)
	model.Parent = character
	prepareParts(model, handle)

	local grip = Instance.new("Motor6D")
	grip.Name = "WeaponGrip"
	grip.Part0 = hand
	grip.Part1 = handle
	grip.C0 = CFrame.new(0, -hand.Size.Y / 2, 0) * weapon.grip
	grip.Parent = handle
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		equip(player)
	end)
	player:GetAttributeChangedSignal(Config.HERO_ATTRIBUTE):Connect(function()
		equip(player)
	end)
	if player.Character then
		task.spawn(equip, player)
	end
end

local WeaponService = {}

function WeaponService.start()
	for _, hero in Heroes.list do
		if hero.weapon and not Weapons.get(hero.weapon) then
			warn("[WeaponService] El héroe", hero.id, "usa el arma", hero.weapon, "que no está en Weapons")
		end
	end

	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return WeaponService

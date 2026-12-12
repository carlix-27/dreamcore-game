--[[
	Armas de los héroes. Heroes.weapon apunta a una de estas por nombre.

	Modelo: si en ReplicatedStorage.Assets.Weapons hay uno con el mismo nombre se usa
	ese (sale de assets/models/Weapons/<Nombre>.rbxm). Puede ser una pieza sola o un
	Model; en ese caso se agarra por su PrimaryPart. Si no hay modelo, el servidor arma
	una pieza provisoria con size, color y material, para poder probar desde ya.

	  hand: mano a la que se pega, "Right" o "Left".
	  grip: posición y giro del arma respecto de la base de la mano. Es el C0 del Motor6D
	        que une la mano con el arma. Con el brazo colgando, -Z apunta hacia adelante
	        y +Y hacia el codo.

	El arma va unida con un Motor6D para que las animaciones puedan moverla. Para animar
	con el arma puesta: en Play copiá tu personaje del Workspace, pará, pegalo y usalo
	como rig en el Animation Editor (borrale los scripts). Así las piezas, sus nombres y
	el Motor6D coinciden con los del juego.
]]

export type Weapon = {
	hand: "Right" | "Left",
	grip: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
}

local list: { [string]: Weapon } = {
	Katana = {
		hand = "Right",
		grip = CFrame.new(0, 0, -1.7),
		size = Vector3.new(0.12, 0.3, 4),
		color = Color3.fromRGB(215, 215, 225),
		material = Enum.Material.Metal,
	},
	Daga = {
		hand = "Right",
		grip = CFrame.new(0, 0, -0.5),
		size = Vector3.new(0.1, 0.25, 1.2),
		color = Color3.fromRGB(120, 95, 170),
		material = Enum.Material.Metal,
	},
	Escudo = {
		hand = "Left",
		grip = CFrame.new(-0.3, 0.9, 0),
		size = Vector3.new(0.3, 3, 2.4),
		color = Color3.fromRGB(150, 150, 160),
		material = Enum.Material.DiamondPlate,
	},
}

local Weapons = {
	list = list,
}

function Weapons.get(name: any): Weapon?
	if typeof(name) ~= "string" then
		return nil
	end
	return list[name]
end

return Weapons

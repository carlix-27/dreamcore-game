--[[
	create(className, props, children) crea una instancia en una sola expresión.
	  props:    propiedades a asignar. Parent se asigna al final, ya configurada.
	  children: lista o diccionario de hijos; con clave de texto, la clave pasa a ser el Name.

		create("Frame", { Size = UDim2.fromScale(1, 1) }, {
			Corner = create("UICorner"),
		})
]]
local function create(className: string, props: { [string]: any }?, children: { [any]: Instance }?): any
	local instance = Instance.new(className)
	local parent = nil

	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(instance :: any)[key] = value
			end
		end
	end

	if children then
		for key, child in children do
			if type(key) == "string" then
				child.Name = key
			end
			child.Parent = instance
		end
	end

	if parent then
		instance.Parent = parent
	end
	return instance
end

return create

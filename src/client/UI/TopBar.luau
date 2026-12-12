--[[
	Botones de la barra superior, al lado de los botones de Roblox.
	Cada botón abre o cierra su menú cambiando el Value `activeMenu`.
	Para sumar un botón nuevo basta con agregar un item en App.
]]
local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local create = require(script.Parent.Create)

export type Item = {
	id: string,
	icon: string,
	label: string?, -- con texto, el botón es una "píldora"; sin texto, un círculo
}

local ICON_SIZE = 22
local BUTTON_INSET = 12 -- cuánto más bajo que la barra es cada botón

local TopBar = {}

function TopBar.new(gui: ScreenGui, items: { Item }, activeMenu: any): { [string]: GuiButton }
	local container = create("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	}, {
		Layout = Components.list({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		Padding = create("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
	})

	local buttons = {}
	for index, item in items do
		local button = create("TextButton", {
			Name = item.id,
			LayoutOrder = index,
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = Theme.Colors.TopbarButton,
			BackgroundTransparency = Theme.Transparency.TopbarButton,
			Parent = container,
		}, {
			Corner = create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		local stroke = create("UIStroke", {
			Color = Theme.Colors.Accent,
			Thickness = 2,
			Transparency = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = button,
		})

		if item.label then
			-- Píldora: icono + texto, el ancho se ajusta al contenido.
			button.Size = UDim2.new(0, 0, 1, -BUTTON_INSET)
			button.AutomaticSize = Enum.AutomaticSize.X
			Components.list({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				Parent = button,
			})
			create("UIPadding", {
				PaddingLeft = UDim.new(0, 12),
				PaddingRight = UDim.new(0, 16),
				Parent = button,
			})
			Components.icon(item.icon, {
				Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
				LayoutOrder = 1,
				Parent = button,
			})
			Components.label({
				Text = item.label,
				TextSize = 16,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				TextTruncate = Enum.TextTruncate.None,
				LayoutOrder = 2,
				Parent = button,
			})
		else
			-- Círculo: el ancho sigue al alto de la barra.
			button.Size = UDim2.new(1, -BUTTON_INSET, 1, -BUTTON_INSET)
			button.SizeConstraint = Enum.SizeConstraint.RelativeYY
			Components.icon(item.icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
				Parent = button,
			})
		end

		Components.hoverable(button, Theme.Colors.TopbarButton)
		button.Activated:Connect(function()
			activeMenu:set(if activeMenu:get() == item.id then nil else item.id)
		end)
		activeMenu:observe(function(current)
			stroke.Transparency = if current == item.id then 0 else 1
		end)

		buttons[item.id] = button
	end

	return buttons
end

return TopBar

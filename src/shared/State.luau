--[[
	Estado reactivo mínimo, sin dependencias externas.

	Signal: evento propio con Connect/Fire.
	Value: valor observable. observe() ejecuta el callback ahora y en cada cambio.

		local count = Value.new(0)
		count:observe(function(n) print(n) end) --> 0
		count:set(1) --> 1
]]

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} :: { (...any) -> () } }, Signal)
end

function Signal:Connect(handler: (...any) -> ()): Connection
	local handlers = self._handlers
	table.insert(handlers, handler)

	local connected = true
	local connection = {}
	function connection.Disconnect()
		if not connected then
			return
		end
		connected = false
		local index = table.find(handlers, handler)
		if index then
			table.remove(handlers, index)
		end
	end
	return connection :: any
end

function Signal:Fire(...: any)
	-- Copia: un handler puede desconectarse (o conectar otros) mientras se recorre la lista.
	for _, handler in table.clone(self._handlers) do
		task.spawn(handler, ...)
	end
end

export type Signal = typeof(Signal.new())

local Value = {}
Value.__index = Value

function Value.new(initial: any)
	return setmetatable({ _value = initial :: any, changed = Signal.new() }, Value)
end

function Value:get(): any
	return self._value
end

function Value:set(newValue: any)
	if newValue == self._value then
		return
	end
	self._value = newValue
	self.changed:Fire(newValue)
end

function Value:observe(callback: (any) -> ()): Connection
	task.spawn(callback, self._value)
	return self.changed:Connect(callback)
end

export type Value = typeof(Value.new(nil))

return {
	Signal = Signal,
	Value = Value,
}

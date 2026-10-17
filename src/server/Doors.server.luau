-- src/server/Doors.server.luau
local CollectionService = game:GetService("CollectionService")

local function setupDoor(door: Model)
	-- logic for ONE door
	door:SetAttribute("IsOpen", false)
end

-- doors that already exist
for _, door in CollectionService:GetTagged("Door") do
	setupDoor(door)
end

-- doors added later
CollectionService:GetInstanceAddedSignal("Door"):Connect(setupDoor)
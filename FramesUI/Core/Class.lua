local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Single inheritance: Class:Extend(name) returns a subclass whose instances
use it as their metatable.

Class tables outlive library upgrades. A newer copy taking over refills the
tables an older copy made (emptied first, so no old method shadows a newer
one), and the instances the older copy built call the newer methods. Their
fields may be older: see Finish.lua and the classes' Upgrade methods.
]]
-- className -> its class, across copies. Copies before MINOR 47 kept no
-- such list: their classes are in FUI.Widgets (and FUI.Widget).
FUI.classes = FUI.classes or {}
local classes = FUI.classes
for className, class in pairs(FUI.Widgets) do classes[className] = classes[className] or class end
classes.Widget = classes.Widget or FUI.Widget

-- An older copy's table, emptied for this copy to fill, or a new one.
local function Refill(class)
	class = class or {}
	for key in pairs(class) do class[key] = nil end
	return class
end
FUI.Refill = Refill

local Class = Refill(FUI.Class)
Class.className = "Class"
Class.__index = Class
FUI.Class = Class

-- The names this copy extended: one class per name.
local extended = {}

function Class:Extend(className)
	assert(not extended[className], "FramesUI: two classes named " .. className)
	extended[className] = true
	local class = Refill(classes[className])
	classes[className] = class
	class.className, class.super = className, self
	class.__index = class
	return setmetatable(class, self)
end

function Class:IsA(class)
	local current = getmetatable(self)
	while current do
		if current == class then return true end
		current = current.super
	end
	return false
end

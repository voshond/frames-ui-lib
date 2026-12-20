local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Taking over from an older copy: its widgets and boxes now call this copy's
methods (Class.lua), so each one that has an Upgrade fills in the fields
this copy's methods read and the older copy never made.
]]
if FUI.__upgradedFrom then
	for _, context in ipairs(FUI.contexts) do
		for _, member in ipairs(context.order) do
			if member.Upgrade and not member.released then member:Upgrade() end
		end
	end
end
FUI.__upgradedFrom = nil

-- Last file of the library: later copies of the same version skip every file.
FUI.__building = nil

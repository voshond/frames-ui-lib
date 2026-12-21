--[[
First file of FramesUI_Widgets: the widgets of the FramesUI core this
client runs. They load once, for a core that waits for them (Init.lua);
when an embedded copy that has its own widgets won, every file returns.
]]
local FUI = LibStub("FramesUI-1.0")
if FUI.__widgets ~= "pending" then return end

FUI.__widgets = "loading"
FUI.__building = true

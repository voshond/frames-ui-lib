local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Taking over from an older embedded copy that made widgets (FUI.Widget):
its widget classes keep their old methods until FramesUI_Widgets refills
them, so this copy loads them as soon as the client allows (once FramesUI
itself has loaded) and upgrades every member then (FramesUI_Widgets/End.lua).
Without older widgets the members upgrade now.
]]
if FUI.__upgradedFrom and FUI.Widget then
	local loader = CreateFrame("Frame")
	loader:RegisterEvent("ADDON_LOADED")
	loader:SetScript("OnEvent", function(self, _, name)
		if name ~= "FramesUI" then return end
		self:UnregisterEvent("ADDON_LOADED")
		FUI:LoadWidgets()
	end)
else
	FUI:UpgradeMembers()
end

-- Last file of the core: later copies of the same version skip every file.
FUI.__building = nil

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

-- Last file of FramesUI_Widgets: an older copy's members now call these
-- widgets' methods too (Finish.lua), and the widgets never load again.
FUI:UpgradeMembers()
FUI.__widgets = "loaded"
FUI.__building = nil

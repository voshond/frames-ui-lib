--[[
FramesUI-1.0: UI components drawn with the tooltip border, for addons that
embed this folder.

	local UI = LibStub("FramesUI-1.0"):New("MyAddon", { colors = { accent = { 1, 0.8, 0.3, 1 } } })
	local panel = UI:Panel(UIParent, { width = 320, height = 200, title = "Hello" })
	local button = UI:Button(panel:GetContent(), { text = "Save", variant = "primary", onClick = Save })

Several addons may embed different copies. LibStub keeps the newest; each of
this library's files returns at once when its copy lost (__building is only
set while the winning copy loads).
]]
local MAJOR, MINOR = "FramesUI-1.0", 1
local FUI = LibStub:NewLibrary(MAJOR, MINOR)
if not FUI then return end

FUI.__building = true
FUI.MAJOR, FUI.MINOR = MAJOR, MINOR
FUI.Widgets = {}
-- Every addon can turn animation off for all of them (reduced motion).
if FUI.motion == nil then FUI.motion = true end

-- Art lives next to this file, inside whichever addon embeds the winning copy:
-- debugstack names this file's path ("Interface/AddOns/<addon>/.../Core/Init.lua").
local function FindMediaPath()
	local stack = debugstack and debugstack(1, 1, 0) or ""
	local folder = stack:match("AddOns[\\/](.-)[\\/]Core[\\/]Init%.lua")
	if not folder then return nil end
	return "Interface\\AddOns\\" .. folder:gsub("/", "\\") .. "\\Art\\"
end

FUI.mediaPath = FindMediaPath()

-- For hosts whose loader hides the path (embedded through a renamed folder).
function FUI:SetMediaPath(path)
	self.mediaPath = path:gsub("[\\/]?$", "\\")
end

function FUI:Media(name)
	assert(self.mediaPath, "FramesUI: media path unknown; call LibStub(\"FramesUI-1.0\"):SetMediaPath(...)")
	return self.mediaPath .. name
end

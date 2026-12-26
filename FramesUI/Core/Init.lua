--[[
FramesUI-1.0: UI components drawn with the tooltip border. This folder is
the FramesUI addon (the core: borders, glow, compact borders); the widgets
are the load-on-demand addon FramesUI_Widgets, loaded by the first widget a
context makes (Context.lua).

	local UI = LibStub("FramesUI-1.0"):New("MyAddon", { colors = { accent = { 1, 0.8, 0.3, 1 } } })
	local panel = UI:Panel(UIParent, { width = 320, height = 200, title = "Hello" })
	local button = UI:Button(panel:GetContent(), { text = "Save", variant = "primary", onClick = Save })

Addons from before MINOR 53 embed their own full copy. LibStub keeps the
newest; each of this library's files returns at once when its copy lost
(__building is only set while the winning copy loads).
]]
-- Raise MINOR with every change an embedding addon can see: with equal
-- minors the first copy loaded wins, however old it is.
local MAJOR, MINOR = "FramesUI-1.0", 54
local FUI, upgradedFrom = LibStub:NewLibrary(MAJOR, MINOR)
if not FUI then return end

FUI.__building = true
-- FramesUI_Widgets loads this copy's widgets while this is "pending"
-- (FUI:LoadWidgets). An older embedded copy's widgets (FUI.Widget) stay
-- until then: Finish.lua loads them at once in that case.
FUI.__widgets = "pending"
-- The older copy's MINOR, when this one takes over from it (Finish.lua).
FUI.__upgradedFrom = upgradedFrom
FUI.MAJOR, FUI.MINOR = MAJOR, MINOR
-- Kept: an older copy's classes are found here (Class.lua).
FUI.Widgets = FUI.Widgets or {}
-- Every addon can turn animation off for all of them (reduced motion).
if FUI.motion == nil then FUI.motion = true end

-- Art and fonts live next to this file, inside whichever addon embeds the
-- winning copy: debugstack names this file's path
-- ("Interface/AddOns/<addon>/.../Core/Init.lua").
local function FindFolder()
	local stack = debugstack and debugstack(1, 1, 0) or ""
	local folder = stack:match("AddOns[\\/](.-)[\\/]Core[\\/]Init%.lua")
	if not folder then return nil end
	return "Interface\\AddOns\\" .. folder:gsub("/", "\\") .. "\\"
end

-- For hosts whose loader hides the path: the library's own folder.
function FUI:SetMediaPath(folder)
	folder = folder:gsub("[\\/]+$", "") .. "\\"
	self.mediaPath = folder .. "Art\\"
	self.fontPath = folder .. "Fonts\\"
end

local folder = FindFolder()
if folder then FUI:SetMediaPath(folder) end

function FUI:Media(name)
	assert(self.mediaPath, "FramesUI: media path unknown; call LibStub(\"FramesUI-1.0\"):SetMediaPath(...)")
	return self.mediaPath .. name
end

-- A font file of the library, or a game font path as is.
function FUI:FontFile(name)
	if name:find("\\", 1, true) then return name end
	assert(self.fontPath, "FramesUI: media path unknown; call LibStub(\"FramesUI-1.0\"):SetMediaPath(...)")
	return self.fontPath .. name
end

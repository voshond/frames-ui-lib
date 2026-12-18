local addonName, ns = ...

--[[
The FramesUI gallery: every border piece and component, in game. /fui
opens it; /fui <page> opens a page (pieces, compare, components, choices, windows, actions,
layout, sketch, glow, symbols, settings, quests, lab).
Pages build the first time they show.
]]
local FUI = LibStub("FramesUI-1.0")
local UI = FUI:New(addonName)
ns.UI = UI

local Gallery = { pages = {}, order = {} }
ns.Gallery = Gallery

local WIDTH, HEIGHT = 1140, 620
local PRESETS = { "grey", "gold", "bagsmith" }

-- Runs apply now and again on every theme change, for page art that is
-- coloured by hand rather than through a widget.
function Gallery.Themed(apply)
	apply()
	UI:Register({ Apply = apply })
end

--[[
Client check results (labs): plain text lines, kept in SavedVariables as
FramesUIGalleryResults[key] = { build, time, lines } (WTF/Account/<account>/
SavedVariables/FramesUI_Gallery.lua after a /reload or logout), and shown
in a read-only box with a Copy button.
]]
function Gallery.SaveResults(key, lines)
	FramesUIGalleryResults = FramesUIGalleryResults or {}
	local version, build = GetBuildInfo()
	local entry = { build = version .. "." .. build, time = date("%Y-%m-%d %H:%M:%S"), lines = lines }
	FramesUIGalleryResults[key] = entry
	return entry
end

function Gallery.ResultsText(entry)
	return string.format("Client %s, %s\n%s", entry.build, entry.time, table.concat(entry.lines, "\n"))
end

-- A read-only text box for a results entry, with a Copy button under it:
-- the client has no clipboard API, so Copy selects the text for Ctrl+C.
-- Returns the box; box:ShowResults(entry) fills it.
function Gallery.ResultsBox(UI, parent, width, height)
	local text = ""
	local box = UI:TextBox(parent, {
		width = width, height = height, placeholder = "No results yet",
		onChange = function(widget, _, userInput) if userInput then widget:SetText(text) end end,
	})
	local copy = UI:Button(parent, {
		text = "Copy", size = "sm", width = 80, tooltip = "Selects the results: press Ctrl+C",
		onClick = function()
			box:SetFocus()
			box.edit:HighlightText()
		end,
	})
	copy:SetPoint("TOPLEFT", box:GetFrame(), "BOTTOMLEFT", 0, -8)
	box.copy = copy
	function box:ShowResults(entry)
		text = entry and Gallery.ResultsText(entry) or ""
		self:SetText(text)
	end
	return box
end

-- build(UI, frame) fills `frame`, the page area.
function Gallery:AddPage(key, title, build)
	self.pages[key] = { key = key, title = title, build = build }
	self.order[#self.order + 1] = key
end

function Gallery:Build()
	if self.window then return end
	local panel = UI:Panel(UIParent, {
		name = "FramesUIGalleryWindow", width = WIDTH, height = HEIGHT, title = "FramesUI", header = 40,
		closable = true, movable = true,
	})
	self.window = panel
	local frame = panel:GetFrame()
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:Hide()
	tinsert(UISpecialFrames, "FramesUIGalleryWindow")

	local header = panel:GetHeader()

	local close = panel.close

	self.presetIndex = 1
	local theme = UI:Button(header, {
		text = "Theme: grey", size = "sm", width = 104,
		onClick = function(button) Gallery:NextTheme(button) end,
	})
	theme:SetPoint("RIGHT", close:GetFrame(), "LEFT", -10, 0)

	-- The page tabs, left of the theme button: the close button sits as far
	-- from the right wall as from the header's lines.
	local tabs = {}
	for index, key in ipairs(self.order) do tabs[index] = { value = key, label = self.pages[key].title } end
	local margin = (panel.headerHeight - close:GetHeight()) / 2
	self.tabs = UI:Tabs(panel, {
		tabs = tabs, value = self.order[1],
		right = margin + close:GetWidth() + 10 + theme:GetWidth() + 16,
		onChange = function(_, key) Gallery:Show(key) end,
	})
end

function Gallery:NextTheme(button)
	self.presetIndex = self.presetIndex % #PRESETS + 1
	local preset = PRESETS[self.presetIndex]
	UI:SetTheme({ preset = preset })
	button:SetText("Theme: " .. preset)
end

-- Shows a page (the first one without a key), building it on first use.
function Gallery:Show(key)
	self:Build()
	key = self.pages[key] and key or self.current or self.order[1]
	local page = self.pages[key]
	if not page.frame then
		page.frame = CreateFrame("Frame", nil, self.window:GetContent())
		page.frame:SetAllPoints()
		page.build(UI, page.frame)
	end
	for otherKey, other in pairs(self.pages) do
		if other.frame then other.frame:SetShown(otherKey == key) end
	end
	self.tabs:SetValue(key)
	self.current = key
	self.window:Show()
	return page.frame
end

function Gallery:Toggle(key)
	if self.window and self.window:IsShown() and (key == nil or key == self.current) then
		self.window:Hide()
		return
	end
	self:Show(key)
end

SLASH_FRAMESUIGALLERY1 = "/fui"
SlashCmdList.FRAMESUIGALLERY = function(message)
	local key = message and message:match("^%s*(%S+)") or nil
	Gallery:Toggle(key and key:lower() or nil)
end

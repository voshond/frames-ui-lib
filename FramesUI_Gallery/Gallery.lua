local addonName, ns = ...

--[[
The FramesUI gallery: every border piece and component, in game. /fui
opens it; /fui <page> opens a page (pieces, compare, components, fields, choices, windows,
actions, layout, sketch, glow, symbols, settings, quests, lab, tables).
Pages build the first time they show.
]]
local FUI = LibStub("FramesUI-1.0")
local PRESETS = { "bagsmith", "grey", "gold" }
local UI = FUI:New(addonName, { preset = PRESETS[1] })
ns.UI = UI

local Gallery = { pages = {}, order = {} }
ns.Gallery = Gallery

local WIDTH, HEIGHT, NAV = 1280, 672, 140
-- Room under a scrolling page's lowest child.
local PAGE_MARGIN = 16

local SECTIONS = {
	{ title = "Artwork", pages = { "pieces", "compare", "glow", "symbols" } },
	{ title = "Controls", pages = { "components", "fields", "choices", "actions", "tables" } },
	{ title = "Structure", pages = { "windows", "layout", "sketch" } },
	{ title = "Examples", pages = { "settings", "quests", "lab" } },
}

local function Navigation(pages)
	local items = {}
	for _, section in ipairs(SECTIONS) do
		items[#items + 1] = { text = section.title, header = true }
		for _, key in ipairs(section.pages) do
			items[#items + 1] = { id = key, text = pages[key].title }
		end
	end
	return items
end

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

--[[
How tall a page's content is: from its top down to the lowest shown child
frame or region, and at least the page area's height.
]]
function Gallery.ContentHeight(frame, minimum)
	local top = frame:GetTop()
	if not top then return minimum end
	local lowest = top
	local function Visit(...)
		for index = 1, select("#", ...) do
			local region = select(index, ...)
			local bottom = region:IsShown() and region:GetBottom()
			if bottom and bottom < lowest then lowest = bottom end
		end
	end
	Visit(frame:GetChildren())
	Visit(frame:GetRegions())
	return math.max(minimum, top - lowest + PAGE_MARGIN)
end

-- Fits a page's scroll area to its content: now, and once more after text
-- measured late has settled.
function Gallery:FitPage(page)
	local function Fit()
		if page.area.released then return end
		page.area:SetContentHeight(Gallery.ContentHeight(page.frame, page.frame:GetHeight()))
	end
	Fit()
	C_Timer.After(0, Fit)
end

-- build(UI, frame) fills `frame`, the page area. A page taller than the
-- area scrolls.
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

	self.presetIndex = self.presetIndex or 1
	self.themeButton = UI:Button(header, {
		text = "Theme: " .. PRESETS[self.presetIndex], size = "sm", width = 122,
		onClick = function() self:SetPreset(PRESETS[self.presetIndex % #PRESETS + 1]) end,
	})
	self.themeButton:SetPoint("RIGHT", close:GetFrame(), "LEFT", -10, 0)

	self.layout = UI:SplitPanel(frame, {
		width = WIDTH, height = HEIGHT - panel.headerHeight, border = false, padding = "lg",
		-- The page pane's padding is its scroll area's: the bar stays flush.
		panes = { { key = "nav", size = NAV, fixed = true, padding = 0 }, { key = "page", padding = 0 } },
	})
	self.layout:SetPoint("TOPLEFT", 0, -panel.headerHeight)
	-- SplitPanel already stops at the inner edge of the header and bottom rails.
	local pane = self.layout:GetPane("nav")
	local backing = pane:CreateTexture(nil, "BACKGROUND")
	backing:SetAllPoints()
	Gallery.Themed(function() backing:SetColorTexture(UI:ColorRGBA("background")) end)
	self.nav = UI:NavList(pane, {
		width = pane:GetWidth(), height = pane:GetHeight(), items = Navigation(self.pages), backing = "background",
		onSelect = function(_, key) self:Show(key) end,
	})
	self.nav:SetPoint("TOPLEFT")
end

function Gallery:SetPreset(preset)
	for i, name in ipairs(PRESETS) do
		if name == preset then self.presetIndex = i end
	end
	UI:SetTheme({ preset = preset })
	if self.themeButton then self.themeButton:SetText("Theme: " .. preset) end
end

-- Shows a page (the first one without a key), building it on first use.
function Gallery:Show(key)
	self:Build()
	key = self.pages[key] and key or self.current or self.order[1]
	local page = self.pages[key]
	if not page.frame then
		local pane = self.layout:GetPane("page")
		page.area = UI:ScrollArea(pane, { width = pane:GetWidth(), height = pane:GetHeight(), padding = "lg" })
		page.area:SetPoint("TOPLEFT")
		page.frame = CreateFrame("Frame", nil, page.area:GetContent())
		-- As wide as the content, which leaves room for the bar while it shows.
		page.frame:SetPoint("TOPLEFT")
		page.frame:SetPoint("TOPRIGHT")
		page.frame:SetHeight(pane:GetHeight() - 2 * UI:Spacing("lg"))
		page.build(UI, page.frame)
	end
	for otherKey, other in pairs(self.pages) do
		if other.area then other.area:GetFrame():SetShown(otherKey == key) end
	end
	self:FitPage(page)
	self.nav:Select(key)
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

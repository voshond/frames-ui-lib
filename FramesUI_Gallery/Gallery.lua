local addonName, ns = ...

--[[
The FramesUI gallery: every border piece and component, in game. /fui
opens it; /fui <page> opens a page (pieces, compare, components, sketch).
Pages build the first time they show.
]]
local FUI = LibStub("FramesUI-1.0")
local UI = FUI:New(addonName)
ns.UI = UI

local Gallery = { pages = {}, order = {} }
ns.Gallery = Gallery

local WIDTH, HEIGHT = 900, 620
local PRESETS = { "grey", "gold" }

-- Runs apply now and again on every theme change, for page art that is
-- coloured by hand rather than through a widget.
function Gallery.Themed(apply)
	apply()
	UI:Register({ Apply = apply })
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
		closable = true,
	})
	self.window = panel
	local frame = panel:GetFrame()
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:Hide()
	tinsert(UISpecialFrames, "FramesUIGalleryWindow")

	local header = panel:GetHeader()
	header:EnableMouse(true)
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function() frame:StartMoving() end)
	header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

	local close = panel.close

	self.presetIndex = 1
	local theme = UI:Button(header, {
		text = "Theme: grey", size = "sm", width = 104,
		onClick = function(button) Gallery:NextTheme(button) end,
	})
	theme:SetPoint("RIGHT", close:GetFrame(), "LEFT", -10, 0)

	self.tabs = {}
	local previous
	for index = #self.order, 1, -1 do
		local key = self.order[index]
		local tab = UI:Button(header, {
			text = self.pages[key].title, variant = "ghost", size = "sm",
			onClick = function() Gallery:Show(key) end,
		})
		tab:SetPoint("RIGHT", previous and previous:GetFrame() or theme:GetFrame(), "LEFT", previous and -4 or -16, 0)
		self.tabs[key] = tab
		previous = tab
	end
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
		if self.tabs[otherKey] then self.tabs[otherKey]:SetSelected(otherKey == key) end
	end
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

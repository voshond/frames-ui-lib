local Helpers = require("helpers")
local Mock = Helpers.Mock

-- Widgets a quest log is built from: ProgressBar, Badge, Icon tooltips,
-- VirtualList, ContextMenu and Diagram.

local function State(region) return region.__state end

local function Setup(theme)
	local FUI = Helpers.LoadLibrary()
	return FUI, FUI:New("Host", theme)
end

-- A font string with the body font, as a row's create would make.
local function Label(UI, frame)
	local text = frame:CreateFontString(nil, "OVERLAY")
	text:SetFont(UI:Font("body"))
	return text
end

local function Types()
	local types = {}
	for _, object in ipairs(Mock.objects) do types[object.__type] = true end
	return types
end

describe("ProgressBar #components", function()
	it("fills value / max of its width, from textures only", function()
		local _, UI = Setup()
		local bar = UI:ProgressBar(UIParent, { width = 200, height = 10, value = 3, max = 8 })
		assert.equals(75, State(bar.fill).width)
		assert.is_true(State(bar.fill).shown ~= false)
		assert.is_nil(Types().StatusBar)
		bar:SetValue(10)
		assert.equals(200, State(bar.fill).width)
		bar:SetValue(0)
		assert.is_false(State(bar.fill).shown)
		bar:SetValue(5, 10)
		assert.equals(100, State(bar.fill).width)
		assert.same({ 5, 10 }, { bar:GetValue() })
	end)

	it("takes its colours from theme.progress or the caller", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local bar = UI:ProgressBar(UIParent, { value = 1 })
		assert.same(colors.accent, State(bar.fill).vertexColor)
		assert.same(colors.sunken, State(bar.track).vertexColor)
		bar:SetColor("success")
		assert.same(colors.success, State(bar.fill).vertexColor)
		bar:SetColor({ 1, 0, 0, 1 })
		assert.same({ 1, 0, 0, 1 }, State(bar.fill).vertexColor)
	end)

	it("shows value / max, a string or a function's text", function()
		local _, UI = Setup()
		local bar = UI:ProgressBar(UIParent, { value = 2, max = 5, text = true })
		assert.equals("2 / 5", bar.text:GetText())
		bar:SetValue(3)
		assert.equals("3 / 5", bar.text:GetText())
		bar:SetText(function(value, max) return math.floor(value / max * 100) .. "%" end)
		assert.equals("60%", bar.text:GetText())
		bar:SetText("Done")
		assert.equals("Done", bar.text:GetText())
	end)

	it("follows its width when sized from outside", function()
		local _, UI = Setup()
		local bar = UI:ProgressBar(UIParent, { width = 100, value = 1, max = 4 })
		bar:SetWidth(400)
		assert.equals(100, State(bar.fill).width)
	end)
end)

describe("Badge #components", function()
	it("is as wide as its text, at least as wide as tall, with cut corners", function()
		local FUI, UI = Setup()
		local badge = UI:Badge(UIParent, { text = "33" })
		assert.equals(16, badge:GetHeight())
		assert.is_true(badge:GetWidth() >= 16)
		-- One physical pixel: 768 / 1080 units at scale 1.
		local pixel = FUI.Pixel.Unit(badge:GetFrame())
		assert.same({ "TOPLEFT", badge:GetFrame(), "TOPLEFT", pixel, 0 }, State(badge.middle).points[1])
		assert.same({ "TOPLEFT", badge:GetFrame(), "TOPLEFT", 0, -pixel }, State(badge.left).points[1])
		local short = badge:GetWidth()
		badge:SetText("2 of 15 steps")
		assert.is_true(badge:GetWidth() > short)
		assert.equals("2 of 15 steps", badge:GetText())
	end)

	it("takes theme.badge colours, or a token or colour of the caller's", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local badge = UI:Badge(UIParent, { text = "2/5" })
		assert.same(colors.surfaceHover, State(badge.middle).vertexColor)
		assert.same(colors.heading, State(badge.text).textColor)
		badge:SetColor({ 1, 0.5, 0.25, 1 }, "onAccent")
		assert.same({ 1, 0.5, 0.25, 1 }, State(badge.left).vertexColor)
		assert.same(colors.onAccent, State(badge.text).textColor)
		UI:SetTheme({ preset = "gold" })
		assert.same({ 1, 0.5, 0.25, 1 }, State(badge.right).vertexColor)
	end)
end)

describe("Icon tooltips #components", function()
	it("shows a hyperlink, an item or a spell in GameTooltip on hover", function()
		local _, UI = Setup()
		local tooltip = Helpers.StubTooltip()
		local icon = UI:Icon(UIParent, { texture = 134400, tooltip = { hyperlink = "|Hquest:176:10|h[Wanted]|h" } })
		local frame = icon:GetFrame()
		frame:RunScript("OnEnter")
		assert.same({ "SetOwner", frame, "ANCHOR_RIGHT" }, tooltip.calls[1])
		assert.same({ "SetHyperlink", "|Hquest:176:10|h[Wanted]|h" }, tooltip.calls[2])
		assert.is_true(tooltip.shown)
		frame:RunScript("OnLeave")
		assert.is_false(tooltip.shown)
		icon:SetTooltip({ itemID = 6948 })
		frame:RunScript("OnEnter")
		assert.same({ "SetItemByID", 6948 }, tooltip.calls[#tooltip.calls - 1])
		icon:SetTooltip({ spellID = 8690 })
		frame:RunScript("OnEnter")
		assert.same({ "SetSpellByID", 8690 }, tooltip.calls[#tooltip.calls - 1])
	end)

	it("lets a function fill the tooltip, and shows none without a spec", function()
		local _, UI = Setup()
		local tooltip = Helpers.StubTooltip()
		local seen
		local icon = UI:Icon(UIParent, { texture = 134400, tooltipAnchor = "ANCHOR_LEFT", tooltip = function(tip, widget)
			seen = widget
			tip:SetText("Hearthstone")
		end })
		icon:GetFrame():RunScript("OnEnter")
		assert.equals(icon, seen)
		assert.same({ "SetOwner", icon:GetFrame(), "ANCHOR_LEFT" }, tooltip.calls[1])
		assert.same({ "SetText", "Hearthstone" }, tooltip.calls[2])
		icon:SetTooltip(nil)
		local count = #tooltip.calls
		icon:GetFrame():RunScript("OnEnter")
		assert.equals(count, #tooltip.calls)
	end)
end)


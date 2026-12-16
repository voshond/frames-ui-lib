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


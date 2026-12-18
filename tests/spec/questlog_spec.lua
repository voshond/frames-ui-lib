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

-- The widget types created from Mock.objects[first] on: Blizzard's own
-- frames, loaded with the mock, come before.
local function Types(first)
	local types = {}
	for index = first, #Mock.objects do types[Mock.objects[index].__type] = true end
	return types
end

describe("ProgressBar #components", function()
	it("fills value / max of its track's fill, from textures only", function()
		local _, UI = Setup()
		local first = #Mock.objects + 1
		local bar = UI:ProgressBar(UIParent, { width = 200, value = 3, max = 8 })
		local inner = bar:InnerWidth()
		assert.equals(200 - 2 * bar.box:GetInset(), inner)
		assert.equals(inner * 3 / 8, State(bar.fill).width)
		assert.same({ "TOPLEFT", bar.box.fill, "TOPLEFT", 0, 0 }, State(bar.fill).points[1])
		assert.is_nil(Types(first).StatusBar)
		bar:SetValue(10)
		assert.equals(inner, State(bar.fill).width)
		bar:SetValue(0)
		assert.is_false(State(bar.fill).shown)
		bar:SetValue(5, 10)
		assert.equals(inner / 2, State(bar.fill).width)
		assert.same({ 5, 10 }, { bar:GetValue() })
	end)

	it("is a thin Slider track, or as tall as the Slider's with text", function()
		local _, UI = Setup()
		local thin = UI:ProgressBar(UIParent, { value = 1 })
		local size, texel = thin.box:GetMetrics()
		assert.equals(18 * texel, thin:GetHeight())
		assert.is_true(thin.box.opts.thin)
		-- Its corners draw the walls: no side edges.
		assert.is_false(State(thin.box.edges.left).shown)
		assert.is_true(State(thin.box.edges.top).shown)
		local tall = UI:ProgressBar(UIParent, { value = 1, text = true })
		assert.equals(2 * size, tall:GetHeight())
		assert.is_true(State(tall.box.edges.left).shown)
		local slider = UI:Slider(UIParent, {})
		assert.equals(slider.track:GetHeight(), tall:GetHeight())
	end)

	it("takes its colours from theme.progress or the caller", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local bar = UI:ProgressBar(UIParent, { value = 1 })
		assert.same(colors.accent, State(bar.fill).vertexColor)
		assert.same(colors.background, State(bar.box.fill).vertexColor)
		assert.same(colors.border, State(bar.box.corners.tl).vertexColor)
		bar:SetColor("success")
		assert.same(colors.success, State(bar.fill).vertexColor)
		bar:SetColor({ 1, 0, 0, 1 })
		assert.same({ 1, 0, 0, 1 }, State(bar.fill).vertexColor)
	end)

	it("divides into segments on whole pixels", function()
		local FUI, UI = Setup()
		local bar = UI:ProgressBar(UIParent, { width = 200, value = 2, max = 4, segments = 4 })
		local pixel = FUI.Pixel.Unit(bar:GetFrame())
		local shown = 0
		for _, mark in ipairs(bar.marks) do
			if State(mark).shown ~= false then shown = shown + 1 end
		end
		assert.equals(3, shown)
		local first = bar.marks[1]
		assert.equals(pixel, State(first).width)
		local x = State(first).points[1][4] + pixel / 2
		assert.is_true(math.abs(x / pixel - math.floor(x / pixel + 0.5)) < 1e-6)
		assert.is_true(math.abs(x - bar:InnerWidth() / 4) <= pixel)
		assert.same(UI.theme.colors.borderDisabled, State(first).vertexColor)
		bar:SetSegments(nil)
		assert.is_false(State(first).shown)
	end)

	it("marks milestones, lit once the value reaches them", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local bar = UI:ProgressBar(UIParent, { width = 200, value = 1, max = 8, milestones = { 4, { value = 6, color = "success" } } })
		assert.same(colors.borderHover, State(bar.marks[1]).vertexColor)
		assert.same(colors.borderHover, State(bar.marks[2]).vertexColor)
		bar:SetValue(4)
		assert.same(colors.heading, State(bar.marks[1]).vertexColor)
		bar:SetValue(7)
		assert.same(colors.success, State(bar.marks[2]).vertexColor)
		-- Milestones are values: a new max moves them.
		local before = State(bar.marks[1]).points[1][4]
		bar:SetValue(7, 16)
		assert.is_true(State(bar.marks[1]).points[1][4] < before)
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
		assert.equals(bar:InnerWidth() / 4, State(bar.fill).width)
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

-- A quest log: a zone header and `count` quests under it, then another zone.
local function QuestItems(count)
	local items = { { type = "zone", name = "Elwynn Forest" } }
	for index = 1, count do items[#items + 1] = { type = "quest", name = "Quest " .. index } end
	items[#items + 1] = { type = "zone", name = "Westfall" }
	items[#items + 1] = { type = "quest", name = "The Defias" }
	return items
end

local function QuestList(UI, items, opts)
	local binds = {}
	opts = opts or {}
	opts.width, opts.height = 200, opts.height or 100
	opts.items = items
	opts.rowTypes = {
		zone = { height = 20, header = true,
			create = function(row) row.text = Label(UI, row) end,
			bind = function(row, item) binds[#binds + 1] = item; row.text:SetText(item.name) end },
		quest = { height = 20,
			create = function(row) row.text = Label(UI, row) end,
			bind = function(row, item) binds[#binds + 1] = item; row.text:SetText(item.name) end },
	}
	return UI:VirtualList(UIParent, opts), binds
end

describe("VirtualList #components", function()
	it("makes only the rows in view, of the item's type", function()
		local _, UI = Setup()
		local items = QuestItems(100)
		local list, binds = QuestList(UI, items)
		-- 100 units tall, 20 a row: five rows, a sixth when one is cut.
		assert.is_true(#list.rows <= 6)
		assert.equals(5, #binds)
		assert.equals("zone", list:GetRow(items[1]).type)
		assert.equals("quest", list:GetRow(items[2]).type)
		assert.equals("Quest 1", list:GetRow(items[2]).text:GetText())
		assert.same({ "TOPLEFT", list.area:GetContent(), "TOPLEFT", 0, -20 }, State(list:GetRow(items[2])).points[1])
		assert.equals(102 * 20 + 20, list.area:GetContentHeight())
	end)

	it("makes no client call on a scroll step that brings no row in or out", function()
		local _, UI = Setup()
		local items = QuestItems(100)
		local list = QuestList(UI, items)
		list.area:ScrollTo(41, true)
		local calls = Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(45, true) end)
		assert.equals(0, calls)
	end)

	it("binds and anchors only rows that come into view", function()
		local _, UI = Setup()
		local items = QuestItems(100)
		local list, binds = QuestList(UI, items)
		local before = #binds
		list.area:ScrollTo(20, true)
		-- The zone's row left the top, a new quest row came in at the bottom.
		assert.equals(before + 1, #binds)
		assert.equals(items[6], binds[#binds])
		list.area:ScrollTo(0, true)
		-- Back and forth, each row shows its own item again, unbound and unmoved.
		local calls = Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(20, true) end)
		assert.equals(before + 1, #binds)
		assert.equals(2, calls)
		-- A pooled row taking a new item: bound, anchored, shown.
		calls = Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(40, true) end)
		assert.equals(items[7], binds[#binds])
		assert.equals(5, calls)
		-- The scroll area itself: the content's height (for the range, then
		-- for the thumb), the offset, the thumb's point.
		calls = Helpers.CountClientCalls("Components/ScrollArea", function() list.area:ScrollTo(45, true) end)
		assert.equals(4, calls)
	end)

	it("hides a collapsed header's items, as its caller says", function()
		local _, UI = Setup()
		local items = QuestItems(3)
		local toggles = {}
		local list = QuestList(UI, items, { onToggle = function(_, item, collapsed)
			toggles[#toggles + 1] = { item.name, collapsed }
			return item.name ~= "Westfall"
		end })
		list:GetRow(items[1]):GetScript("OnClick")(list:GetRow(items[1]), "LeftButton")
		assert.same({ { "Elwynn Forest", true } }, toggles)
		assert.is_true(items[1].collapsed)
		assert.is_nil(list:GetRow(items[2]))
		assert.equals(3 * 20, list.area:GetContentHeight())
		-- onToggle returned false: Westfall stays open.
		local westfall = list:GetRow(items[5])
		westfall:GetScript("OnClick")(westfall, "LeftButton")
		assert.is_nil(items[5].collapsed)
		list:SetCollapsed(items[1], false)
		assert.is_not_nil(list:GetRow(items[2]))
		assert.equals(2, #toggles)
	end)

	it("calls back with the item on left and right clicks and hover", function()
		local _, UI = Setup()
		local items = QuestItems(3)
		local heard = {}
		local list = QuestList(UI, items, {
			onClick = function(_, item, _, button) heard[#heard + 1] = { "click", item.name, button } end,
			onRightClick = function(_, item) heard[#heard + 1] = { "right", item.name } end,
			onEnter = function(_, item) heard[#heard + 1] = { "enter", item.name } end,
			onLeave = function(_, item) heard[#heard + 1] = { "leave", item.name } end,
		})
		local row = list:GetRow(items[2])
		row:RunScript("OnEnter")
		row:RunScript("OnClick", "LeftButton")
		row:RunScript("OnClick", "RightButton")
		row:RunScript("OnLeave")
		assert.same({
			{ "enter", "Quest 1" }, { "click", "Quest 1", "LeftButton" }, { "right", "Quest 1" }, { "leave", "Quest 1" },
		}, heard)
	end)

	it("scrolls an item into view, and says when one is hidden", function()
		local _, UI = Setup()
		local items = QuestItems(100)
		local list = QuestList(UI, items)
		assert.is_true(list:ScrollToItem(items[51], true))
		assert.equals(50 * 20 + 20 - 100, list.area:GetScroll())
		assert.is_not_nil(list:GetRow(items[51]))
		list:SetCollapsed(items[1], true)
		assert.is_false(list:ScrollToItem(items[51], true))
	end)

	it("marks the chosen item's row, and only its row", function()
		local _, UI = Setup()
		local items = QuestItems(5)
		local list = QuestList(UI, items, { selected = items[2] })
		assert.is_true(State(list:GetRow(items[2]).selectedFill).shown)
		assert.same(UI.theme.colors.selected, State(list:GetRow(items[2]).selectedFill).vertexColor)
		list:SetSelected(items[3])
		assert.is_false(State(list:GetRow(items[2]).selectedFill).shown)
		assert.is_true(State(list:GetRow(items[3]).marker).shown)
		assert.equals(items[3], list:GetSelected())
	end)

	it("binds again on RefreshItem, Rebind and a theme change, not on SetItems with the same tables", function()
		local _, UI = Setup()
		local items = QuestItems(5)
		local list, binds = QuestList(UI, items)
		local count = #binds
		list:SetItems(items)
		assert.equals(count, #binds)
		items[2].name = "Renamed"
		list:RefreshItem(items[2])
		assert.equals("Renamed", list:GetRow(items[2]).text:GetText())
		list:Rebind()
		assert.equals(count + 1 + 5, #binds)
		UI:SetTheme({ preset = "gold" })
		assert.equals(count + 1 + 10, #binds)
	end)

	-- Quests as tall as their objectives: 20, and 10 for each objective.
	local function TallQuestList(UI, items, opts)
		local measured = {}
		opts = opts or {}
		opts.width, opts.height = 200, opts.height or 100
		opts.items = items
		opts.rowTypes = {
			zone = { height = 20, header = true,
				create = function(row) row.text = Label(UI, row) end,
				bind = function(row, item) row.text:SetText(item.name) end },
			quest = { height = function(item, list)
					measured[#measured + 1] = item
					assert.is_not_nil(list.SetItems)
					return 20 + 10 * item.objectives
				end,
				create = function(row) row.text = Label(UI, row) end,
				bind = function(row, item) row.text:SetText(item.name) end },
		}
		return UI:VirtualList(UIParent, opts), measured
	end

	local function TallItems(objectives)
		local items = { { type = "zone", name = "Elwynn Forest" } }
		for index, count in ipairs(objectives) do items[#items + 1] = { type = "quest", name = "Quest " .. index, objectives = count } end
		items[#items + 1] = { type = "zone", name = "Westfall" }
		return items
	end

	local function Top(list, item) return -State(list:GetRow(item)).points[1][5] end

	it("gives rows a number or a function's height, measured once and not on a scroll step", function()
		local _, UI = Setup()
		local items = TallItems({ 0, 2, 1, 3, 0, 0, 0, 0 })
		local list, measured = TallQuestList(UI, items, { height = 60 })
		assert.equals(20, list:GetRow(items[1]):GetHeight())
		assert.equals(20, list:GetRow(items[2]):GetHeight())
		assert.equals(40, list:GetRow(items[3]):GetHeight())
		assert.equals(40, Top(list, items[3]))
		assert.equals(20 + (20 + 40 + 30 + 50 + 4 * 20) + 20, list.area:GetContentHeight())
		assert.equals(8, #measured)
		-- The wheel steps by the smallest number height.
		assert.equals(20, list:SmallestHeight())
		list.area:ScrollTo(70, true)
		assert.equals(80, Top(list, items[4]))
		assert.equals(110, Top(list, items[5]))
		local calls = Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(75, true) end)
		assert.equals(0, calls)
		assert.equals(8, #measured)
		-- Pooled rows of other heights: sized as well as anchored.
		list.area:ScrollTo(160, true)
		for index = 6, 8 do assert.equals(20, list:GetRow(items[index]):GetHeight()) end
		-- One zone row and three quest rows, of any height.
		assert.equals(4, #list.rows)
		assert.equals(8, #measured)
	end)

	it("steps the wheel by 20 units when every height is a function", function()
		local _, UI = Setup()
		local list = UI:VirtualList(UIParent, { rowTypes = {
			quest = { height = function() return 50 end, create = function() end, bind = function() end },
		} })
		assert.equals(20, list:SmallestHeight())
	end)

	it("takes an item's own height over its row type's", function()
		local _, UI = Setup()
		local items = TallItems({ 1, 1 })
		items[1].height = 32
		items[2].height = 12
		local list = TallQuestList(UI, items)
		assert.equals(32, list:GetRow(items[1]):GetHeight())
		assert.equals(12, list:GetRow(items[2]):GetHeight())
		assert.equals(44, Top(list, items[3]))
		assert.equals(32 + 12 + 30 + 20, list.area:GetContentHeight())
	end)

	it("resizes a row whose height changed and moves the rows below", function()
		local _, UI = Setup()
		local items = TallItems({ 2, 1, 0 })
		local list, measured = TallQuestList(UI, items, { height = 200 })
		local row = list:GetRow(items[2])
		assert.equals(90, Top(list, items[4]))
		items[2].objectives = 1
		list:RefreshItem(items[2])
		assert.equals(row, list:GetRow(items[2]))
		assert.equals(30, row:GetHeight())
		assert.equals(50, Top(list, items[3]))
		assert.equals(80, Top(list, items[4]))
		assert.equals(20 + 30 + 30 + 20 + 20, list.area:GetContentHeight())
		-- The same height again moves nothing.
		local calls = Helpers.CountClientCalls("Components/VirtualList", function() list:RefreshItem(items[2]) end)
		assert.equals(0, calls)
		-- SetItems and Rebind measure every item again.
		items[3].objectives = 4
		list:SetItems(items)
		assert.equals(60, list:GetRow(items[3]):GetHeight())
		assert.equals(110, Top(list, items[4]))
		items[3].height = 25
		local count = #measured
		list:Rebind()
		assert.equals(25, list:GetRow(items[3]):GetHeight())
		assert.equals(75, Top(list, items[4]))
		assert.equals(count + 2, #measured)
	end)

	it("collapses and scrolls to items by their own heights", function()
		local _, UI = Setup()
		local items = TallItems({ 3, 3, 3 })
		items[#items + 1] = { type = "quest", name = "The Defias", objectives = 5 }
		local list, measured = TallQuestList(UI, items)
		assert.equals(20 + 3 * 50 + 20 + 70, list.area:GetContentHeight())
		assert.is_true(list:ScrollToItem(items[6], true))
		-- Its bottom at the view's bottom: 190 + 70 - 100.
		assert.equals(160, list.area:GetScroll())
		local count = #measured
		list:SetCollapsed(items[1], true)
		assert.equals(count, #measured)
		assert.equals(20 + 20 + 70, list.area:GetContentHeight())
		assert.is_nil(list:GetRow(items[2]))
		assert.equals(40, Top(list, items[6]))
		assert.equals(70, list:GetRow(items[6]):GetHeight())
		-- A hidden item measured on RefreshItem shows at its new height.
		items[2].objectives = 0
		list:RefreshItem(items[2])
		list:SetCollapsed(items[1], false)
		assert.equals(20, list:GetRow(items[2]):GetHeight())
		assert.equals(40, Top(list, items[3]))
	end)

	it("calls onDoubleClick with the item on a second left click", function()
		local _, UI = Setup()
		local items = QuestItems(3)
		local heard = {}
		local list
		list = QuestList(UI, items, {
			onDoubleClick = function(_, item, row) heard[#heard + 1] = { "double", item.name, row == list:GetRow(item) } end,
			onRightClick = function(_, item) heard[#heard + 1] = { "right", item.name } end,
		})
		local row = list:GetRow(items[2])
		row:RunScript("OnDoubleClick", "LeftButton")
		row:RunScript("OnDoubleClick", "RightButton")
		assert.same({ { "double", "Quest 1", true }, { "right", "Quest 1" } }, heard)
		local plain = QuestList(UI, QuestItems(1))
		assert.is_nil(plain:GetRow(plain:GetItems()[2]):GetScript("OnDoubleClick"))
	end)
end)

describe("Nav rows in a VirtualList #components", function()
	-- The texture coordinates a symbol has (plain finish).
	local function SymbolCoords(name)
		local texture = UIParent:CreateTexture()
		LibStub("FramesUI-1.0").Pieces.SetSymbol(texture, name, "plain")
		return State(texture).texCoords
	end

	local function NavItems()
		return {
			{ type = "zone", text = "Redridge Mountains", badge = "15-26", badgeColor = { 1, 0.82, 0, 1 } },
			{ type = "quest", text = "Blackrock Menace", checked = false, badge = "21" },
			{ type = "quest", text = "Shadow Magic", depth = 1 },
			{ type = "group", text = "Elsewhere" },
			{ type = "quest", text = "Look to the Stars", checked = true },
		}
	end

	local function NavRowList(UI, items, opts)
		opts = opts or {}
		opts.width, opts.height, opts.items = 240, opts.height or 200, items
		opts.rowTypes = {
			zone = UI:NavHeaderRow({ height = 28 }),
			group = UI:NavHeaderRow({ height = 24, haloSide = "right", collapsible = false }),
			quest = UI:NavItemRow({ check = true, onCheck = opts.onCheck }),
		}
		return UI:VirtualList(UIParent, opts)
	end

	it("mirrors the header halo and resets it when a row is reused", function()
		local _, UI = Setup()
		local items = NavItems()
		local list = NavRowList(UI, items)
		local row = list:GetRow(items[1])
		assert.same({ 0, 1, 0, 1 }, State(row.bloom).texCoords)
		assert.same({ 1, 0.5, 0, 1 }, State(list:GetRow(items[4]).bloom).texCoords)
		items[1].haloSide = "left"
		list:RefreshItem(items[1])
		assert.same({ 0.5, 1, 0, 1 }, State(list:GetRow(items[1]).bloom).texCoords)
		items[1].haloSide = nil
		list:RefreshItem(items[1])
		assert.same({ 0, 1, 0, 1 }, State(list:GetRow(items[1]).bloom).texCoords)
	end)

	it("draws a header's title, badge and chevron, and turns the chevron as it folds", function()
		local _, UI = Setup({ preset = "gold" })
		local items = NavItems()
		local list = NavRowList(UI, items)
		local row = list:GetRow(items[1])
		assert.equals(28, row:GetHeight())
		assert.equals("Redridge Mountains", row.text:GetText())
		assert.same(UI.theme.colors.category, State(row.text).textColor)
		assert.equals("15-26", row.badge:GetText())
		assert.same({ 1, 0.82, 0, 1 }, State(row.badge.middle).vertexColor)
		assert.same(SymbolCoords("keyboard_arrow_up"), State(row.chevron).texCoords)
		assert.is_nil(row.highlight)
		row:RunScript("OnClick", "LeftButton")
		assert.is_true(items[1].collapsed)
		assert.is_nil(list:GetRow(items[2]))
		assert.same(SymbolCoords("keyboard_arrow_down"), State(row.chevron).texCoords)
		-- Motion is off in specs: the turn lands at once.
		assert.equals(0, State(row.chevron).rotation)
		list:SetCollapsed(items[1], false)
		assert.same(SymbolCoords("keyboard_arrow_up"), State(row.chevron).texCoords)
		-- A header that only groups: no chevron, its badge at the right edge.
		local group = list:GetRow(items[4])
		assert.is_false(State(group.chevron).shown)
		assert.is_nil(group.badge)
	end)

	it("draws items indented, with a badge and a checkbox that doesn't choose the row", function()
		local _, UI = Setup()
		local items = NavItems()
		local checks, clicks = {}, {}
		local list = NavRowList(UI, items, {
			onCheck = function(_, item, checked) checks[#checks + 1] = { item.text, checked } end,
			onClick = function(_, item) clicks[#clicks + 1] = item.text end,
		})
		local row = list:GetRow(items[2])
		assert.equals(20, row:GetHeight())
		assert.equals("Blackrock Menace", row.text:GetText())
		assert.equals("21", row.badge:GetText())
		assert.is_true(row.mark:IsShown())
		assert.is_false(row.mark:GetChecked())
		row.mark:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(items[2].checked)
		assert.same({ { "Blackrock Menace", true } }, checks)
		assert.same({}, clicks)
		-- No checked field: no box; depth indents the text.
		local deeper = list:GetRow(items[3])
		assert.is_false(deeper.mark:IsShown())
		assert.equals(8 + 12, State(deeper.text).points[1][4])
		assert.is_true(list:GetRow(items[5]).mark:GetChecked())
	end)

	it("keeps the list's call budget per scroll step", function()
		local _, UI = Setup()
		-- Rows of 20, as the VirtualList specs measure them.
		local items = { { type = "zone", text = "Zone", height = 20 } }
		for index = 1, 100 do items[#items + 1] = { type = "quest", text = "Quest " .. index, checked = index % 2 == 0 } end
		local list = NavRowList(UI, items, { height = 100 })
		list.area:ScrollTo(41, true)
		assert.equals(0, Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(45, true) end))
		list.area:ScrollTo(0, true)
		list.area:ScrollTo(20, true)
		list.area:ScrollTo(0, true)
		-- Back and forth: the rows show their own items again, unbound.
		assert.equals(2, Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(20, true) end))
		-- A row showing its own item again, the one it showed at 41.
		assert.equals(2, Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(40, true) end))
		-- A pooled row taking a new item: bound (in Rows), anchored, shown.
		assert.equals(5, Helpers.CountClientCalls("Components/VirtualList", function() list.area:ScrollTo(60, true) end))
	end)
end)

describe("ContextMenu #components", function()
	local function Rows(menu, depth)
		local level = menu.levels[depth or 1]
		local rows = {}
		for _, row in ipairs(level.rows) do
			if row.item then rows[#rows + 1] = row end
		end
		return rows
	end

	it("opens at the cursor with titles, ticks, icons and separators", function()
		local _, UI = Setup()
		Mock.cursor.x, Mock.cursor.y = 300, 400
		local menu = UI:OpenMenu({
			{ text = "Quest", isTitle = true, haloSide = "right" },
			{ text = "Track", icon = 132320, checked = true },
			{ text = "Share", icon = 132320, checked = false },
			{ separator = true },
			{ text = "Abandon" },
		})
		assert.is_true(UI:IsMenuOpen())
		assert.is_true(menu.frame:IsShown())
		local level = menu.levels[1]
		assert.same({ "TOPLEFT", UIParent, "BOTTOMLEFT", 300, 400 }, State(level).points[1])
		local rows = Rows(menu)
		assert.equals(5, #rows)
		assert.same(UI.theme.colors.category, State(rows[1].text).textColor)
		assert.is_false(rows[1].rail.hidden)
		assert.is_true(State(rows[1].bloom).shown)
		assert.same({ 1, 0.5, 0, 1 }, State(rows[1].bloom).texCoords)
		-- A tick takes its row's icon column.
		assert.is_true(State(rows[2].check).shown)
		assert.is_false(rows[2].icon:IsShown())
		assert.is_false(State(rows[3].check).shown)
		assert.is_true(rows[3].icon:IsShown())
		assert.equals("chamfer", rows[3].icon.box.opts.corners)
		-- Ticks and icons share one column: the text starts past it once.
		assert.equals(32, State(rows[3].text).points[1][4])
		assert.is_true(rows[2].rail.hidden)
		assert.is_false(rows[4].rail.hidden)
		assert.is_false(State(rows[4].bloom).shown)
		assert.equals(9, rows[4]:GetHeight())
	end)

	it("calls onClick and closes; titles and disabled items do nothing", function()
		local _, UI = Setup()
		local clicked = {}
		local items = {
			{ text = "Title", isTitle = true, onClick = function() clicked[#clicked + 1] = "title" end },
			{ text = "Off", disabled = true, onClick = function() clicked[#clicked + 1] = "off" end },
			{ text = "Go", onClick = function(item, menu) clicked[#clicked + 1] = item.text; assert.is_not_nil(menu) end },
		}
		local menu = UI:OpenMenu(items)
		local rows = Rows(menu)
		rows[1]:RunScript("OnClick", "LeftButton")
		rows[2]:RunScript("OnClick", "LeftButton")
		assert.is_true(menu:IsOpen())
		rows[3]:RunScript("OnClick", "LeftButton")
		assert.same({ "Go" }, clicked)
		assert.is_false(menu:IsOpen())
		assert.is_false(menu.frame:IsShown())
	end)

	it("keeps open with keepOpen and asks checked functions again", function()
		local _, UI = Setup()
		local tracked = false
		local menu = UI:OpenMenu({
			{ text = "Track", keepOpen = true, checked = function() return tracked end, onClick = function() tracked = not tracked end },
		})
		local row = Rows(menu)[1]
		assert.is_false(State(row.check).shown)
		row:RunScript("OnClick", "LeftButton")
		assert.is_true(menu:IsOpen())
		assert.is_true(State(row.check).shown)
	end)

	it("opens submenus on hover and closes them on another row", function()
		local _, UI = Setup()
		local picked
		local menu = UI:OpenMenu({
			{ text = "Map", submenu = { { text = "Here", onClick = function() picked = "here" end } } },
			{ text = "Other" },
		})
		local rows = Rows(menu)
		assert.is_true(State(rows[1].arrow).shown)
		rows[1]:RunScript("OnEnter")
		local child = menu.levels[2]
		assert.is_true(child:IsShown())
		assert.same({ "TOPLEFT", rows[1] }, { State(child).points[1][1], State(child).points[1][2] })
		rows[2]:RunScript("OnEnter")
		assert.is_false(child:IsShown())
		rows[1]:RunScript("OnClick", "LeftButton")
		assert.is_true(child:IsShown())
		Rows(menu, 2)[1]:RunScript("OnClick", "LeftButton")
		assert.equals("here", picked)
		assert.is_false(menu:IsOpen())
	end)

	it("closes on a click outside and on Escape, and reuses its frames", function()
		local _, UI = Setup()
		local menu = UI:OpenMenu({ { text = "A" } })
		local level = menu.levels[1]
		menu.frame:RunScript("OnClick", "LeftButton")
		assert.is_false(menu:IsOpen())
		local again = UI:OpenMenu({ { text = "B" }, { text = "C" } })
		assert.equals(menu, again)
		assert.equals(level, again.levels[1])
		menu.frame:RunScript("OnKeyDown", "A")
		assert.is_true(menu:IsOpen())
		menu.frame:RunScript("OnKeyDown", "ESCAPE")
		assert.is_false(menu:IsOpen())
	end)

	it("opens under an anchor", function()
		local _, UI = Setup()
		local button = UI:Button(UIParent, { text = "More" })
		local menu = UI:OpenMenu({ { text = "A" } }, { anchor = button })
		assert.same({ "TOPLEFT", button:GetFrame(), "BOTTOMLEFT", 0, -2 }, State(menu.levels[1]).points[1])
	end)

	it("opens on a right click on a widget or frame from AttachMenu", function()
		local _, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		local asked
		UI:AttachMenu(frame, function(target)
			asked = target
			return { { text = "Inspect" } }
		end)
		frame:RunScript("OnMouseUp", "LeftButton")
		assert.is_false(UI:IsMenuOpen())
		frame:RunScript("OnMouseUp", "RightButton")
		assert.equals(frame, asked)
		assert.is_true(UI:IsMenuOpen())
		assert.equals("Inspect", Rows(UI.menu)[1].text:GetText())
		UI:CloseMenu()
		local icon = UI:Icon(UIParent, { texture = 134400 })
		UI:AttachMenu(icon, { { text = "Link" } })
		icon:GetFrame():RunScript("OnMouseUp", "RightButton")
		assert.equals("Link", Rows(UI.menu)[1].text:GetText())
	end)
end)

-- A chain: 1 above 2 and 3, 3 above 4.
local function Chain()
	return {
		nodes = {
			{ id = 1, x = 100, y = 0, width = 100, height = 30, title = "One" },
			{ id = 2, x = 0, y = 80, width = 100, height = 30, title = "Two" },
			{ id = 3, x = 200, y = 80, width = 100, height = 30, title = "Three" },
			{ id = 4, x = 200, y = 160, width = 100, height = 30, title = "Four" },
		},
		links = { { from = 1, to = 2 }, { from = 1, to = 3, color = "accent" }, { from = 3, to = 4 } },
	}
end

local function ChainDiagram(UI, opts)
	opts = opts or {}
	opts.width, opts.height = opts.width or 400, opts.height or 300
	local diagram = UI:Diagram(UIParent, opts)
	local creates, binds = 0, {}
	diagram:SetGraph(Chain(), {
		create = function(frame) creates = creates + 1; frame.text = Label(UI, frame) end,
		bind = function(frame, node) binds[#binds + 1] = node.id; frame.text:SetText(node.title) end,
	}, { fit = opts.fit })
	return diagram, function() return creates end, binds
end

-- The mock screen's pixel in UIParent's units (tests/helpers.lua), and a
-- value on whole pixels of a region `scale` times as large.
local PIXEL = 768 / 1080
local function Snap(value, scale)
	local pixel = PIXEL / (scale or 1)
	return math.floor(value / pixel + 0.5) * pixel
end

local function Near(expected, actual)
	assert.is_true(math.abs(expected - actual) < 1e-6, string.format("expected %s, got %s", expected, actual))
end

-- The link textures in use: pieces and strips, and shadows.
local function Strokes(diagram)
	local strokes = {}
	for index = 1, diagram.usedStrokes do strokes[index] = diagram.strokes[index] end
	return strokes
end

local function Names(strokes)
	local names = {}
	for index, stroke in ipairs(strokes) do names[index] = stroke.name end
	return names
end

describe("Diagram #components", function()
	it("places and binds pooled node frames on the canvas, on whole pixels", function()
		local _, UI = Setup()
		local diagram, creates, binds = ChainDiagram(UI)
		assert.equals(4, creates())
		assert.same({ 1, 2, 3, 4 }, binds)
		local frame = diagram:GetNodeFrame(2)
		assert.equals("Two", frame.text:GetText())
		-- The padding (24) around the graph, snapped to the canvas's pixels.
		local point = State(frame).points[1]
		assert.same({ "TOPLEFT", diagram.canvas, "TOPLEFT" }, { point[1], point[2], point[3] })
		Near(Snap(24), point[4])
		Near(-Snap(104), point[5])
		Near(Snap(124) - Snap(24), frame:GetWidth())
		diagram:SetGraph(Chain())
		assert.equals(4, creates())
	end)

	it("draws each node in a box, chosen ones with the accent line and glow", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI, { selected = 3 })
		local box = diagram:GetNodeFrame(1).box
		assert.equals("border", box.borderToken)
		assert.equals("outer", box.opts.shadow)
		assert.equals("accent", diagram:GetNodeFrame(3).box.borderToken)
		assert.is_true(diagram:GetNodeFrame(3).box.glowShown)
		diagram:GetNodeFrame(1):RunScript("OnEnter")
		assert.equals("borderHover", box.borderToken)
		diagram:GetNodeFrame(1):RunScript("OnLeave")
		diagram:SetSelected(1)
		assert.equals("accent", box.borderToken)
		assert.is_false(diagram:GetNodeFrame(3).box.glowShown)
		assert.equals(1, diagram:GetSelected())
		-- A node of the caller's marked selected keeps the look.
		local graph = Chain()
		graph.nodes[4].selected = true
		diagram:SetGraph(graph)
		assert.equals("accent", diagram:GetNodeFrame(4).box.borderToken)
		-- box = false: the caller draws the nodes.
		local bare = ChainDiagram(UI, { box = false })
		assert.is_nil(bare:GetNodeFrame(1).box)
	end)

	it("shows node.text without a renderer", function()
		local _, UI = Setup()
		local diagram = UI:Diagram(UIParent, { width = 400, height = 300 })
		local graph = Chain()
		graph.nodes[1].text = "Start"
		diagram:SetGraph(graph)
		assert.equals("Start", diagram:GetNodeFrame(1).text:GetText())
	end)

	it("joins parents and children with border lines, turns and branches", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI)
		local strokes = Strokes(diagram)
		-- Node 1: its stem, the bar (a turn into 2, a branch under 1, a turn
		-- into 3, each in three columns, the strips between) and a drop into
		-- each child. Node 3 sits right above 4: one straight line.
		assert.same({
			"strip.v3", "turn.se", "turn.se", "turn.se", "strip.h3", "branch.new", "branch.new", "branch.new",
			"strip.h3", "turn.sw", "turn.sw", "turn.sw", "strip.v3", "strip.v3", "strip.v3",
		}, Names(strokes))
		local cell, texel = diagram.cell, diagram.texel
		assert.equals(14 * texel, cell)
		local function Left(region) return State(region).points[1][4] end
		local function Top(region) return -State(region).points[1][5] end
		-- A junction's columns: the west arm, the line's own, the east arm.
		Near(Left(strokes[6]) + 2 * texel, Left(strokes[7]))
		Near(texel, State(strokes[7]).width)
		Near(Left(strokes[7]) + texel, Left(strokes[8]))
		Near(11 * texel, State(strokes[8]).width)
		-- Every line of a family on the same columns and row: the stem and
		-- the branch, each drop and its turn.
		Near(Left(strokes[1]), Left(strokes[6]))
		Near(Left(strokes[2]), Left(strokes[13]))
		Near(Left(strokes[10]), Left(strokes[14]))
		for index = 2, 12 do Near(Top(strokes[2]), Top(strokes[index])) end
		-- Strips run from one piece's cell to the next.
		Near(Left(strokes[2]) + cell, Left(strokes[5]))
		Near(Left(strokes[6]) - Left(strokes[2]) - cell, State(strokes[5]).width)
		-- The stem leaves node 1's bottom, the drops end at the children's tops.
		local one, two = diagram.places[1], diagram.places[2]
		Near(one.y + one.height, Top(strokes[1]))
		Near(Top(strokes[2]), Top(strokes[1]) + State(strokes[1]).height)
		Near(two.y, Top(strokes[13]) + State(strokes[13]).height)
		-- The line's middle sits under the node's middle, within a pixel.
		assert.is_true(math.abs(Left(strokes[1]) + 2.5 * texel - (one.x + one.width / 2)) <= PIXEL / 2 + 1e-9)
		-- Tees on the boxes: out of node 1's bottom, into node 2's top.
		local frame1, frame2 = diagram:GetNodeFrame(1), diagram:GetNodeFrame(2)
		assert.same({ "BOTTOMLEFT", frame1, "BOTTOMLEFT" }, { unpack(State(frame1.tees.bottom).points[1], 1, 3) })
		assert.same({ "TOPLEFT", frame2, "TOPLEFT" }, { unpack(State(frame2.tees.top).points[1], 1, 3) })
		Near(Left(strokes[1]) - one.x, State(frame1.tees.bottom).points[1][4])
		assert.is_nil(frame2.tees.bottom)
	end)

	it("shades every line on both sides with one shadow tier", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI)
		-- Nine strokes and five tees, one shadow each.
		assert.equals(14, diagram.usedShades)
		local pad, texel = LibStub("FramesUI-1.0").Atlas.pad, diagram.texel
		local shade = diagram.shades[1]
		assert.same({ 0, 0, 0, 1 }, State(shade).vertexColor)
		-- A strip's shadow runs past it by the same pad on either side.
		local points = State(shade).points
		Near(-pad * texel, points[1][4])
		Near(pad * texel, points[2][4])
		UI:SetTheme({ colors = {}, diagram = { shadow = false } })
		assert.equals(0, diagram.usedShades)
		assert.is_false(State(shade).shown)
	end)

	it("colours a link's parts over plain ones", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI)
		local strokes = Strokes(diagram)
		-- 1 -> 3 is accent: the stem, the bar from 1 to 3 and the drop into 3.
		-- The branch under 1 lights its stem and its east arm, the turn into
		-- 3 its west arm and its drop: never past the line it turns at.
		local colors = {}
		for index, stroke in ipairs(strokes) do colors[index] = stroke.color or false end
		assert.same({
			"accent", false, false, false, false, false, "accent", "accent",
			"accent", "accent", "accent", false, false, "accent", false,
		}, colors)
		assert.same(UI.theme.colors.border, State(strokes[2]).vertexColor)
		assert.same(UI.theme.colors.accent, State(strokes[9]).vertexColor)
		local function Sublevel(stroke)
			local sublevel
			for _, call in ipairs(stroke.__calls) do
				if call[1] == "SetDrawLayer" then sublevel = call[3] end
			end
			return sublevel
		end
		assert.equals(0, Sublevel(strokes[2]))
		assert.equals(1, Sublevel(strokes[9]))
		-- A plain tee takes its box's line colour, a coloured one the link's.
		assert.same(UI.theme.colors.border, State(diagram:GetNodeFrame(2).tees.top).vertexColor)
		assert.same(UI.theme.colors.accent, State(diagram:GetNodeFrame(3).tees.top).vertexColor)
		diagram:SetSelected(2)
		assert.same(UI.theme.colors.accent, State(diagram:GetNodeFrame(2).tees.top).vertexColor)
	end)

	it("measures boxes and lines again once a zoom settles", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI)
		local frame = diagram:GetNodeFrame(2)
		local texel = diagram.texel
		local applied = 0
		local apply = frame.box.Apply
		frame.box.Apply = function(box) applied = applied + 1; return apply(box) end
		diagram:SetZoom(0.5, true)
		-- Twice the canvas units per pixel: whole pixels again at 0.5.
		Near(2 * texel, diagram.texel)
		local point = State(frame).points[1]
		Near(Snap(24, 0.5), point[4])
		-- Its box measures again (the mock's frames don't inherit the scale).
		assert.equals(1, applied)
		-- The same zoom again measures nothing: only the pane's size is read.
		local calls = Helpers.CountClientCalls("Components/Diagram", function() diagram:SetZoom(0.5, true) end)
		assert.equals(4, calls)
		assert.equals(1, applied)
		-- Ctrl+wheel steps measure once, after the wheel rests.
		Helpers.keys.control = true
		diagram.frame:RunScript("OnMouseWheel", 1)
		diagram.frame:RunScript("OnMouseWheel", 1)
		Helpers.keys.control = false
		assert.equals(1, applied)
		diagram.lines:RunScript("OnUpdate", 0.1)
		assert.equals(1, applied)
		diagram.lines:RunScript("OnUpdate", 0.1)
		assert.equals(2, applied)
		assert.is_nil(diagram.lines:GetScript("OnUpdate"))
	end)

	it("fits the graph into the pane, down to minZoom", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI, { width = 400, height = 300 })
		assert.equals(1, diagram:GetZoom())
		local small = ChainDiagram(UI, { width = 174, height = 120, minZoom = 0.2 })
		assert.is_true(math.abs(small:GetZoom() - 0.5) < 1e-9)
		local tiny = ChainDiagram(UI, { width = 40, height = 40, minZoom = 0.4 })
		assert.equals(0.4, tiny:GetZoom())
		assert.equals(0.4, State(tiny.canvas).scale)
	end)

	it("zooms with SetZoom and Ctrl+wheel, within its bounds", function()
		local _, UI = Setup()
		local zooms = {}
		local diagram = ChainDiagram(UI, { width = 200, height = 150, onZoom = function(_, zoom) zooms[#zooms + 1] = zoom end })
		diagram:SetZoom(1, true)
		assert.equals(1, diagram:GetZoom())
		diagram:SetZoom(5, true)
		assert.equals(1.5, diagram:GetZoom())
		assert.equals(1.5, State(diagram.canvas).scale)
		Helpers.keys.control = true
		diagram.frame:RunScript("OnMouseWheel", -1)
		Helpers.keys.control = false
		assert.is_true(math.abs(diagram:GetZoom() - 1.5 / 1.15) < 1e-9)
		assert.equals(diagram:GetZoom(), zooms[#zooms])
	end)

	it("scrolls with the wheel, Shift+wheel and a drag, and stays on the graph", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI, { width = 200, height = 100, fit = false })
		diagram:ScrollTo(0, 0, true)
		diagram.frame:RunScript("OnMouseWheel", -1)
		assert.same({ 0, 40 }, { diagram:GetScroll() })
		Helpers.keys.shift = true
		diagram.frame:RunScript("OnMouseWheel", -1)
		Helpers.keys.shift = false
		assert.same({ 40, 40 }, { diagram:GetScroll() })
		-- The canvas moves in whole pixels.
		assert.same({ "TOPLEFT", diagram.frame, "TOPLEFT", -Snap(40), Snap(40) }, State(diagram.canvas).points[1])
		diagram:ScrollTo(-500, 9999, true)
		-- The canvas is 348 by 238: the view stops at its edges.
		assert.same({ 0, 138 }, { diagram:GetScroll() })
		Mock.cursor.x, Mock.cursor.y = 100, 100
		diagram.frame:RunScript("OnMouseDown", "LeftButton")
		Mock.cursor.x, Mock.cursor.y = 70, 80
		diagram.frame:RunScript("OnUpdate", 0.016)
		diagram.frame:RunScript("OnMouseUp", "LeftButton")
		assert.same({ 30, 118 }, { diagram:GetScroll() })
		assert.is_nil(diagram.frame:GetScript("OnUpdate"))
	end)

	it("centres a node, and centres a graph smaller than the pane", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI, { width = 200, height = 100, fit = false })
		assert.is_true(diagram:CenterOn(4, true))
		-- Node 4's middle is (274, 199); the view is 200 by 100.
		assert.same({ 148, 138 }, { diagram:GetScroll() })
		assert.is_false(diagram:CenterOn(99, true))
		local wide = ChainDiagram(UI, { width = 600, height = 400, fit = false })
		assert.same({ (348 - 600) / 2, (238 - 400) / 2 }, { wide:GetScroll() })
	end)

	it("calls back on node clicks and hover, but not after a drag", function()
		local _, UI = Setup()
		local heard = {}
		local diagram = ChainDiagram(UI, {
			onNodeClick = function(_, node, _, button) heard[#heard + 1] = { "click", node.id, button } end,
			onNodeEnter = function(_, node) heard[#heard + 1] = { "enter", node.id } end,
			onNodeLeave = function(_, node) heard[#heard + 1] = { "leave", node.id } end,
		})
		local frame = diagram:GetNodeFrame(3)
		frame:RunScript("OnEnter")
		frame:RunScript("OnMouseDown", "LeftButton")
		frame:RunScript("OnMouseUp", "LeftButton")
		frame:RunScript("OnClick", "LeftButton")
		frame:RunScript("OnClick", "RightButton")
		frame:RunScript("OnLeave")
		assert.same({ { "enter", 3 }, { "click", 3, "LeftButton" }, { "click", 3, "RightButton" }, { "leave", 3 } }, heard)
		Mock.cursor.x, Mock.cursor.y = 0, 0
		frame:RunScript("OnMouseDown", "LeftButton")
		Mock.cursor.x = 50
		diagram.frame:RunScript("OnUpdate", 0.016)
		frame:RunScript("OnMouseUp", "LeftButton")
		frame:RunScript("OnClick", "LeftButton")
		assert.equals(4, #heard)
	end)

	it("restyles its lines with the theme", function()
		local _, UI = Setup()
		local diagram = ChainDiagram(UI)
		UI:SetTheme({ preset = "gold" })
		assert.same(UI.theme.colors.border, State(Strokes(diagram)[2]).vertexColor)
	end)
end)

describe("Diamond #components", function()
	it("reuses its textures and snaps at the new scale without resizing the row", function()
		local FUI, UI = Setup()
		local row = CreateFrame("Frame", nil, UIParent)
		row:SetSize(180, 24)
		local mark = UI:Diamond(row, { size = 11 })
		mark:SetPoint("CENTER", row, "RIGHT")
		local body, core = mark.body, mark.core
		assert.same(UI.theme.colors.accent, State(body).vertexColor)
		mark:Hide()
		mark:GetFrame():SetScale(1.5)
		mark:SetColor("danger")
		UI:SetTheme({ colors = { danger = { 1, 0, 0, 0.5 } } })
		assert.is_false(mark:IsShown())
		mark:Show()
		assert.is_true(mark:IsShown())
		assert.equals(body, mark.body)
		assert.equals(core, mark.core)
		assert.same(UI.theme.colors.danger, State(body).vertexColor)
		assert.equals(0.5, core:GetAlpha())
		local size = FUI.Pixel.Snap(mark:GetFrame(), 11)
		assert.equals(size, mark:GetWidth())
		assert.equals(size * 3, body:GetWidth())
		mark:Release()
		assert.is_false(mark:IsShown())
		assert.equals(180, row:GetWidth())
		assert.equals(24, row:GetHeight())
	end)
end)

describe("Row beams #components", function()
	it("suppresses native hover on selection and restores it on reuse", function()
		local FUI, UI = Setup()
		assert.is_false(FUI.motion)
		local first, nextItem = { type = "quest" }, { type = "quest" }
		local list = UI:VirtualList(UIParent, {
			beamEdge = "left", rowTypes = { quest = UI:NavItemRow() },
			items = { first }, selected = first,
		})
		local row = list:GetRow(first)
		assert.is_true(row.selectedFill:IsShown())
		assert.is_false(row.marker:IsShown())
		assert.is_false(row.highlight:IsShown())
		list:SetItems({ nextItem })
		assert.equals(row, list:GetRow(nextItem))
		assert.is_false(row.selectedFill:IsShown())
		assert.is_true(row.highlight:IsShown())
		list:SetSelected(nextItem)
		UI:SetTheme({ preset = "gold" })
		assert.same(UI.theme.colors.selected, State(row.selectedFill).vertexColor)
		assert.is_false(row.highlight:IsShown())
		list:SetSelected(nil)
		assert.is_true(row.highlight:IsShown())
	end)

	it("keeps strong beams brighter through theme changes and row reuse", function()
		local FUI, UI = Setup()
		local first, second = { type = "quest" }, { type = "quest" }
		local list = UI:VirtualList(UIParent, {
			beamEdge = "right", beamStyle = "strong", rowTypes = { quest = UI:NavItemRow() },
			items = { first }, selected = first,
		})
		local row = list:GetRow(first)
		assert.is_not_nil(State(row.selectedFill).texture:find("BeamStrong", 1, true))
		assert.equals(math.min(1, UI.theme.colors.selected[4] * 2), State(row.selectedFill).vertexColor[4])
		assert.is_false(row.highlight:IsShown())
		list:SetItems({ second })
		assert.equals(row, list:GetRow(second))
		assert.is_true(row.highlight:IsShown())
		list:SetSelected(second)
		UI:SetTheme({ preset = "gold" })
		assert.equals(math.min(1, UI.theme.colors.selected[4] * 2), State(row.selectedFill).vertexColor[4])
		assert.is_false(row.highlight:IsShown())
		assert.is_false(FUI.motion)
		local nav = UI:NavList(UIParent, {
			beamEdge = "top", beamStyle = "strong", items = { { id = "a" } }, value = "a",
		})
		local navRow = nav.rows[1]
		local selected = State(navRow.wash).vertexColor
		navRow:GetScript("OnEnter")(navRow)
		assert.same(selected, State(navRow.wash).vertexColor)
		assert.equals(math.min(1, UI.theme.colors.selected[4] * 2), selected[4])
	end)

	it("uses one tint for a hovered selection and clears it on a header", function()
		local _, UI = Setup()
		local nav = UI:NavList(UIParent, {
			beamEdge = "bottom", items = { { id = "a" } }, value = "a",
		})
		local row = nav.rows[1]
		local tint = State(row.wash).vertexColor
		row:GetScript("OnEnter")(row)
		assert.same(UI.theme.colors.selected, tint)
		assert.same(tint, State(row.wash).vertexColor)
		assert.is_false(row.marker:IsShown())
		nav:SetItems({ { id = "b" } })
		assert.same(UI.theme.colors.hover, State(row.wash).vertexColor)
		nav:SetItems({ { id = "header", header = true } })
		assert.equals(row, nav.rows[1])
		assert.is_false(row.wash:IsShown())
	end)
end)

describe("QuestRow #components", function()
	local YELLOW = { 1, 0.82, 0, 1 }
	local MEMBER = { texture = 132320, texCoord = { 0, 0.25, 0, 0.25 } }

	local function Quest(fields)
		local quest = {
			type = "quest", title = "Westfall Stew", level = 14, color = YELLOW, chain = "2/5", checked = true,
			objectives = { { text = "Meat: 4/6", have = 4, need = 6 }, { text = "Find Salma" } },
			rewards = { { texture = 134400, count = 5 }, { texture = 134401 } }, xp = 450, money = "25s",
		}
		for key, value in pairs(fields or {}) do quest[key] = value end
		return quest
	end

	local function QuestLog(UI, items, opts)
		local questRow = UI:QuestRow(opts)
		local list = UI:VirtualList(UIParent, { width = 300, height = 400, rowTypes = { quest = questRow }, items = items })
		return list, questRow
	end

	it("is as tall as its title, its objectives, its foot and the gap", function()
		local _, UI = Setup()
		assert.equals(22 + 2 * 17 + 22 + 8, UI:QuestRowHeight(Quest()))
		assert.equals(22 + 8, UI:QuestRowHeight({ title = "Bare" }))
		assert.equals(22 + 22 + 8, UI:QuestRowHeight({ title = "Party", party = { MEMBER } }))
		local items = { Quest() }
		local list = QuestLog(UI, items)
		assert.equals(22 + 2 * 17 + 22 + 8, State(list:GetRow(items[1])).height)
	end)

	it("shows the level pill, the chain, a bar for a counted objective and the foot", function()
		local _, UI = Setup()
		local items = { Quest() }
		local list = QuestLog(UI, items)
		local row = list:GetRow(items[1])
		assert.equals("14", row.level:GetText())
		assert.same(YELLOW, State(row.level.middle).vertexColor)
		assert.equals("2/5", row.chain:GetText())
		assert.equals("Westfall Stew", row.title:GetText())
		assert.is_false(State(row.tick).shown)
		assert.is_true(row.check:GetChecked())
		local counted, plain = row.lines[1], row.lines[2]
		assert.same({ 4, 6 }, { counted.bar:GetValue() })
		assert.equals(32 + 72 + 6, counted.x)
		assert.is_nil(plain.bar)
		assert.equals(32, plain.x)
		assert.equals(2, #row.rewards)
		assert.equals("450 XP", row.xp.fs:GetText())
		assert.equals("25s", row.money.fs:GetText())
		assert.same(UI.theme.colors.experience, State(row.xp.fs).textColor)
	end)

	it("ticks a done quest in the pill's place, its lines in the success colour", function()
		local _, UI = Setup()
		local items = { Quest({ done = true, objectives = { { text = "Ready to turn in" } } }) }
		local list = QuestLog(UI, items)
		local row = list:GetRow(items[1])
		assert.is_true(State(row.tick).shown)
		assert.is_false(State(row.level:GetFrame()).shown)
		assert.same({ "LEFT", row.tick, "RIGHT", 5, 0 }, State(row.title).points[1])
		assert.same(UI.theme.colors.success, State(row.lines[1].fs).textColor)
	end)

	it("makes no client call binding the same quest again, and few for another", function()
		local _, UI = Setup()
		local items = { Quest(), Quest({ title = "Red Leather Bandanas", level = 15,
			objectives = { { text = "Bandana: 9/15", have = 9, need = 15 }, { text = "Find Salma" } } }) }
		local list, questRow = QuestLog(UI, { items[1] })
		local row = list:GetRow(items[1])
		local function Bind(item) return Helpers.CountClientCalls("FramesUI/", function() questRow.bind(row, item, list) end) end
		assert.equals(0, Bind(items[1]))
		-- Its title, the level pill's text and size, the chain pill hidden,
		-- the title's anchors, the bar's segments and value, the first line's
		-- words: nothing that stayed the same.
		items[2].chain = nil
		assert.equals(31, Bind(items[2]))
		assert.equals(0, Bind(items[2]))
	end)

	it("paints a deferred party later, right to left", function()
		local _, UI = Setup()
		local defer = true
		local items = { Quest({ party = { MEMBER, MEMBER } }) }
		local list, questRow = QuestLog(UI, items, { deferParty = function() return defer end })
		local row = list:GetRow(items[1])
		assert.is_true(row.partyPending)
		assert.equals(0, #row.members)
		assert.is_true(questRow.PaintParty(row))
		assert.equals(2, #row.members)
		assert.is_false(questRow.PaintParty(row))
		local first, second = State(row.members[1]:GetFrame()).points[1], State(row.members[2]:GetFrame()).points[1]
		assert.equals(-8, first[4])
		assert.equals(-8 - 18, second[4])
		assert.equals(132320, State(row.members[1].texture).texture)
	end)

	it("calls the reward hooks with the item and the reward, and forwards a click to the list", function()
		local _, UI = Setup()
		local tooltip = Helpers.StubTooltip()
		local entered, clicked
		local items = { Quest({ rewards = { { texture = 134400, tooltip = { itemID = 2589 } } } }) }
		local list = QuestLog(UI, items, {})
		list.opts.onClick = function(_, item, _, button) clicked = { item, button } end
		local frame = list:GetRow(items[1]).rewards[1]:GetFrame()
		frame:RunScript("OnEnter")
		assert.same({ "SetItemByID", 2589 }, tooltip.calls[2])
		frame:RunScript("OnMouseUp", "LeftButton")
		assert.same({ items[1], "LeftButton" }, clicked)
		local hooked = QuestLog(UI, items, { onRewardEnter = function(_, item, reward) entered = { item, reward } end })
		hooked:GetRow(items[1]).rewards[1]:GetFrame():RunScript("OnEnter")
		assert.same({ items[1], items[1].rewards[1] }, entered)
	end)

	it("sets its fonts and colours again on a theme change", function()
		local _, UI = Setup()
		local items = { Quest() }
		local list = QuestLog(UI, items)
		local row = list:GetRow(items[1])
		UI:SetTheme({ preset = "gold" })
		assert.same(UI.theme.colors.experience, State(row.xp.fs).textColor)
		assert.same(UI.theme.colors.questObjective, State(row.lines[2].fs).textColor)
	end)
end)

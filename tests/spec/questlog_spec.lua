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
			{ text = "Quest", isTitle = true },
			{ text = "Track", checked = true },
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
		assert.is_true(State(rows[2].check).shown)
		assert.is_false(State(rows[3].check).shown)
		assert.is_true(State(rows[3].icon).shown)
		assert.is_true(State(rows[4].line).shown)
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


local _, ns = ...

--[[
A quest log's parts: a VirtualList of zones (NavHeaderRow, with a level
range badge) and quests (a compact Checkbox to track, Badges for levels,
ProgressBars for objectives, item Icons with tooltips, a ContextMenu on a
right click), and a Diagram of the chosen quest's chain.
]]
local LOG_WIDTH, LOG_HEIGHT, COLUMN, CHAIN_WIDTH, CHAIN_HEIGHT = 300, 470, 324, 600, 300
local ZONE_HEIGHT, QUEST_HEIGHT, PAD = 28, 42, 6
local PLAYER_LEVEL = 20

-- Blizzard's quest difficulty colours, by level against the player's.
local function LevelColor(level)
	local gap = level - PLAYER_LEVEL
	if gap >= 5 then return { 1, 0.1, 0.1, 1 } end
	if gap >= 3 then return { 1, 0.5, 0.25, 1 } end
	if gap >= -2 then return { 1, 0.82, 0, 1 } end
	if gap >= -8 then return { 0.25, 0.75, 0.25, 1 } end
	return { 0.5, 0.5, 0.5, 1 }
end

local ZONES = {
	{ "Elwynn Forest", { { "The Fargodeep Mine", 7 }, { "Gold Dust Exchange", 7 }, { "Report to Gryan", 9 }, { "A Fishy Peril", 10 } } },
	{ "Westfall", { { "Westfall Stew", 14 }, { "Red Leather Bandanas", 15 }, { "The Defias Brotherhood", 18 },
		{ "Patrolling Westfall", 14 }, { "Keeper of the Flame", 16 }, { "Poor Old Blanchy", 14 } } },
	{ "Redridge Mountains", { { "Blackrock Menace", 21 }, { "Shadow Magic", 24 }, { "Messenger to Stormwind", 18 },
		{ "Wanted: Lieutenant Fangore", 26 }, { "Encroaching Gnolls", 15 } } },
	{ "Duskwood", { { "The Night Watch", 24 }, { "Worgen in the Woods", 25 }, { "Look to the Stars", 22 } } },
}

-- Zones and their quests, each quest with an objective done so far. A
-- zone's badge is its quests' level range, coloured by the highest.
local function LogItems()
	local items = {}
	for zoneIndex, zone in ipairs(ZONES) do
		local low, high
		for _, quest in ipairs(zone[2]) do
			low, high = math.min(low or quest[2], quest[2]), math.max(high or quest[2], quest[2])
		end
		items[#items + 1] = {
			type = "zone", name = zone[1], collapsed = zoneIndex == 4 or nil,
			badge = low .. "-" .. high, badgeColor = LevelColor(high), badgeTextColor = "onAccent",
		}
		for index, quest in ipairs(zone[2]) do
			local needed = 4 + index % 3 * 3
			items[#items + 1] = {
				type = "quest", name = quest[1], level = quest[2], done = (index * 3) % (needed + 1), needed = needed,
				itemID = 2589 + index, tracked = index % 2 == 1,
			}
		end
	end
	return items
end

-- A quest: a compact Checkbox to track it, its level, name and progress.
local function QuestRow(UI)
	return {
		height = QUEST_HEIGHT,
		create = function(row)
			row.track = UI:Checkbox(row, {
				compact = true,
				onChange = function(_, checked) if row.item then row.item.tracked = checked end end,
			})
			-- Centred on the row, as the icon is; the title line stays on top.
			row.track:SetPoint("LEFT", PAD, 0)
			local track = row.track:GetFrame()
			row.level = UI:Badge(row, {})
			row.level:SetPoint("LEFT", row, "TOPLEFT", PAD + track:GetWidth() + 4, -(2 + track:GetHeight() / 2))
			row.text = UI:Text(row, { style = "body" })
			row.text:SetPoint("LEFT", row.level:GetFrame(), "RIGHT", 6, 0)
			row.text:SetPoint("RIGHT", row, "RIGHT", -(PAD + 30), 0)
			row.bar = UI:ProgressBar(row, {})
			row.bar:SetPoint("BOTTOMLEFT", PAD + 24, 5)
			row.bar:SetPoint("BOTTOMRIGHT", -(PAD + 30), 5)
			row.icon = UI:Icon(row, { size = 24, overlay = false })
			row.icon:SetPoint("RIGHT", -PAD, 0)
		end,
		bind = function(row, item)
			row.track:SetChecked(item.tracked, true)
			row.level:SetText(tostring(item.level))
			row.level:SetColor(LevelColor(item.level), "onAccent")
			row.text:SetText(item.name)
			row.bar:SetValue(item.done, item.needed)
			row.bar:SetSegments(item.needed)
			row.bar:SetColor(item.done >= item.needed and "success" or nil)
			row.icon:SetTexture(134400 + item.itemID % 7)
			row.icon:SetTooltip({ itemID = item.itemID })
		end,
	}
end

local function QuestMenu(UI, item)
	return {
		{ text = item.name, isTitle = true },
		{ text = "Track", checked = function() return item.tracked == true end, keepOpen = true, onClick = function() item.tracked = not item.tracked end },
		{ text = "Share", icon = 132320, disabled = true },
		{ text = "Show on map", submenu = {
			{ text = "Quest giver" },
			{ text = "Objectives" },
			{ text = "Turn in" },
		} },
		{ separator = true },
		{ text = "Abandon" },
	}
end

local function Log(UI, page)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetSize(LOG_WIDTH, LOG_HEIGHT)
	holder:SetPoint("TOPLEFT")
	local box = UI:Box(holder, { fill = "background", shadow = "inner" })
	local pad = box:GetInset()
	local items = LogItems()
	local list = UI:VirtualList(holder, {
		width = LOG_WIDTH - 2 * pad, height = LOG_HEIGHT - 2 * pad,
		rowTypes = { zone = UI:NavHeaderRow({ height = ZONE_HEIGHT }), quest = QuestRow(UI) },
		items = items,
		onRightClick = function(_, item)
			if item.type == "quest" then UI:OpenMenu(QuestMenu(UI, item)) end
		end,
	})
	list:SetPoint("TOPLEFT", pad, -pad)
	ns.Gallery.questLog = list
end

-- The chain of "Report to Gryan": two quests before it, three after.
local CHAIN = {
	nodes = {
		{ id = "mine", x = 210, y = 0, title = "The Fargodeep Mine", step = "1/6" },
		{ id = "gold", x = 0, y = 80, title = "Gold Dust Exchange", step = "2/6" },
		{ id = "fish", x = 420, y = 80, title = "A Fishy Peril", step = "2/6" },
		{ id = "gryan", x = 0, y = 160, title = "Report to Gryan", step = "3/6", selected = true },
		{ id = "stew", x = 0, y = 240, title = "Westfall Stew", step = "4/6" },
		{ id = "bandanas", x = 210, y = 240, title = "Red Leather Bandanas", step = "5/6" },
		{ id = "defias", x = 420, y = 240, title = "The Defias Brotherhood", step = "6/6" },
	},
	links = {
		{ from = "mine", to = "gold", color = "accent" }, { from = "mine", to = "fish" },
		{ from = "gold", to = "gryan", color = "accent" },
		{ from = "gryan", to = "stew" }, { from = "gryan", to = "bandanas" }, { from = "gryan", to = "defias" },
	},
}
for _, node in ipairs(CHAIN.nodes) do node.width, node.height = 180, 40 end

local function ChainNode(UI)
	return {
		-- The diagram draws each node's box (frame.box) and its chosen look.
		create = function(frame)
			frame.text = UI:Text(frame, { style = "label" })
			frame.text:SetPoint("LEFT", 10, 0)
			frame.step = UI:Badge(frame, { color = "accentMuted" })
			frame.step:SetPoint("RIGHT", -8, 0)
		end,
		bind = function(frame, node)
			frame.text:SetText(node.title)
			frame.step:SetText(node.step)
		end,
	}
end

local function Chain(UI, page)
	local heading = UI:Heading(page, { text = "Quest chain", level = 3 })
	heading:SetPoint("TOPLEFT", COLUMN, 0)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetSize(CHAIN_WIDTH, CHAIN_HEIGHT)
	holder:SetPoint("TOPLEFT", COLUMN, -24)
	local box = UI:Box(holder, { fill = "background", shadow = "inner" })
	local pad = box:GetInset()
	local diagram = UI:Diagram(holder, {
		width = CHAIN_WIDTH - 2 * pad, height = CHAIN_HEIGHT - 2 * pad, minZoom = 0.5,
	})
	diagram:SetPoint("TOPLEFT", pad, -pad)
	diagram:SetGraph(CHAIN, ChainNode(UI), { focus = "gryan" })
	ns.Gallery.chain = diagram
end

-- Bars and pills on their own, and a button that opens a menu under it.
local function Parts(UI, page)
	local y = CHAIN_HEIGHT + 40
	local heading = UI:Heading(page, { text = "Progress bars, badges and menus", level = 3 })
	heading:SetPoint("TOPLEFT", COLUMN, -y)
	local bars = {
		{ value = 3, max = 8, segments = 8 },
		{ value = 5, max = 10, milestones = { 3, 6, { value = 9, color = "success" } } },
		{ value = 3, max = 8, text = true },
		{ value = 8, max = 8, text = "Complete", color = "success", segments = 8 },
		{ value = 0.35, max = 1, text = function(value) return math.floor(value * 100) .. "%" end, color = "danger" },
	}
	local top = y + 24
	for _, spec in ipairs(bars) do
		spec.width = 180
		local bar = UI:ProgressBar(page, spec)
		bar:SetPoint("TOPLEFT", COLUMN, -top)
		top = top + bar:GetHeight() + 6
	end
	local badges = {
		{ text = "33", color = LevelColor(33), textColor = "onAccent" },
		{ text = "20", color = LevelColor(20), textColor = "onAccent" },
		{ text = "12", color = LevelColor(12), textColor = "onAccent" },
		{ text = "2/5", color = "accentMuted" },
		{ text = "Elite" },
	}
	local x = COLUMN + 200
	for _, spec in ipairs(badges) do
		local badge = UI:Badge(page, spec)
		badge:SetPoint("TOPLEFT", x, -(y + 24))
		x = x + badge:GetWidth() + 6
	end
	local more = UI:Button(page, { text = "Menu", size = "sm", glyph = "chevron" })
	more:SetPoint("TOPLEFT", COLUMN + 200, -(y + 50))
	more.opts.onClick = function()
		UI:OpenMenu(QuestMenu(UI, { name = "Report to Gryan" }), { anchor = more })
	end
	ns.Gallery.menuButton = more
end

ns.Gallery:AddPage("quests", "Quests", function(UI, page)
	Log(UI, page)
	Chain(UI, page)
	Parts(UI, page)
end)

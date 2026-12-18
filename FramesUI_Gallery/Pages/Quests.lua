local _, ns = ...

--[[
A quest log's parts: a VirtualList of zones (NavHeaderRow, with a level
range badge) and quests (QuestRow: a compact Checkbox to track, Badges for
the level and chain step, ProgressBars for counted objectives, compact Icons
for rewards and the party), lit from the left, a ContextMenu on a right
click, and a Diagram of the chosen quest's chain.
]]
local LOG_WIDTH, LOG_HEIGHT, COLUMN, CHAIN_WIDTH, CHAIN_HEIGHT = 300, 470, 324, 600, 300
local ZONE_HEIGHT = 24
local PLAYER_LEVEL = 20

-- Blizzard's quest difficulty colours, by level against the player's: one
-- table each, as QuestRow compares colours by identity.
local RED, ORANGE, YELLOW, GREEN, GREY =
	{ 1, 0.1, 0.1, 1 }, { 1, 0.5, 0.25, 1 }, { 1, 0.82, 0, 1 }, { 0.25, 0.75, 0.25, 1 }, { 0.5, 0.5, 0.5, 1 }
local function LevelColor(level)
	local gap = level - PLAYER_LEVEL
	if gap >= 5 then return RED end
	if gap >= 3 then return ORANGE end
	if gap >= -2 then return YELLOW end
	if gap >= -8 then return GREEN end
	return GREY
end

-- The class icons' sheet and three of its cells (Blizzard's CLASS_ICON_TCOORDS).
local CLASSES = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local PARTY = {
	{ texture = CLASSES, texCoord = { 0, 0.25, 0, 0.25 } },
	{ texture = CLASSES, texCoord = { 0.49609375, 0.7421875, 0.25, 0.5 }, desaturated = true },
	{ texture = CLASSES, texCoord = { 0.25, 0.49609375, 0, 0.25 }, color = "danger", desaturated = true },
}

-- Each quest: its name, level, and what sets it apart (done, a chain step,
-- objectives, rewards, a party).
local ZONES = {
	{ "Elwynn Forest", {
		{ "The Fargodeep Mine", 7, done = true, chain = "1/6", objectives = { "Ready to turn in" }, xp = 420 },
		{ "Gold Dust Exchange", 7, chain = "2/6", objectives = { { "Gold Dust collected", 3, 10 } },
			rewards = { 2589 }, xp = 450, money = "25s" },
		{ "Report to Gryan", 9, chain = "3/6", objectives = { "Speak to Gryan Stoutmantle" }, xp = 300, party = 3 },
		{ "A Fishy Peril", 10, objectives = { { "Murloc Fins", 2, 8 }, { "Murloc Scales", 5, 5 } },
			rewards = { 2590, 2591, 2592 }, xp = 650, money = "1g 5s" },
	} },
	{ "Westfall", {
		{ "Westfall Stew", 14, objectives = { { "Stringy Vulture Meat", 4, 6 }, { "Goretusk Snout", 1, 3 },
			{ "Okra", 0, 3 } }, rewards = { 2593 }, xp = 1150, party = 2 },
		{ "Red Leather Bandanas", 15, objectives = { { "Red Leather Bandana", 9, 15 } }, money = "50s" },
		{ "The Defias Brotherhood", 18, chain = "4/6", objectives = { "Find the Defias hideout" },
			rewards = { 2594, 2595 }, xp = 1500 },
		{ "Poor Old Blanchy", 14, done = true, objectives = { "Ready to turn in" }, rewards = { 2596 }, xp = 900 },
	} },
	{ "Redridge Mountains", { { "Blackrock Menace", 21, objectives = { { "Blackrock Champion", 6, 12 } } },
		{ "Shadow Magic", 24, objectives = { { "Midnight Orb", 1, 3 } }, rewards = { 2597, 2598 }, xp = 2100 },
		{ "Wanted: Lieutenant Fangore", 26, objectives = { "Kill Lieutenant Fangore" }, money = "2g" } } },
	{ "Duskwood", { { "The Night Watch", 24, objectives = { { "Skeletal Fiend", 3, 15 } } },
		{ "Look to the Stars", 22, objectives = { "Speak to Jitters" } } } },
}

local function Objectives(list)
	local out = {}
	for index, spec in ipairs(list) do
		if type(spec) == "string" then
			out[index] = { text = spec }
		else
			out[index] = { text = spec[1] .. ": " .. spec[2] .. "/" .. spec[3], have = spec[2], need = spec[3],
				done = spec[2] >= spec[3] }
		end
	end
	return out
end

local function Rewards(list)
	local out = {}
	for index, itemID in ipairs(list or {}) do
		out[index] = { texture = 134400 + itemID % 7, count = index == 1 and 5 or nil, tooltip = { itemID = itemID } }
	end
	return out
end

local function Party(count)
	if not count then return nil end
	local out = {}
	for index = 1, count do out[index] = PARTY[index] end
	return out
end

-- Zones and their quests. A zone's badge is its quests' level range,
-- coloured by the highest.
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
			items[#items + 1] = {
				type = "quest", title = quest[1], name = quest[1], level = quest[2], color = LevelColor(quest[2]),
				done = quest.done, chain = quest.chain, checked = index % 2 == 1,
				objectives = Objectives(quest.objectives), rewards = Rewards(quest.rewards),
				xp = quest.xp, money = quest.money, party = Party(quest.party),
			}
		end
	end
	return items
end

local function QuestMenu(UI, item)
	return {
		{ text = item.name, isTitle = true },
		{ text = "Track", checked = function() return item.checked == true end, keepOpen = true, onClick = function() item.checked = not item.checked end },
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
		beamEdge = "left",
		rowTypes = { zone = UI:NavHeaderRow({ height = ZONE_HEIGHT, haloSide = "left" }), quest = UI:QuestRow() },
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

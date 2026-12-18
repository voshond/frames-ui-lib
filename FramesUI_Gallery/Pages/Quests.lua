local _, ns = ...
local FUI = LibStub("FramesUI-1.0")

--[[
A quest log's parts: a VirtualList of zones (NavHeaderRow, with a level
range badge) and quests, lit from the left, a ContextMenu on a right click,
and a Diagram of the chosen quest's chain.

The quest row is an example composition, MagicMap's "A3" look built here
from the library's primitives: a compact Checkbox to track, Badges for the
level and chain step, ProgressBars for counted objectives, compact Icons
for rewards and the party. A row like it belongs to the addon that uses it.
]]
local LOG_WIDTH, LOG_HEIGHT, COLUMN, CHAIN_WIDTH, CHAIN_HEIGHT = 300, 470, 324, 600, 300
local ZONE_HEIGHT = 24
local PLAYER_LEVEL = 20

-- Blizzard's quest difficulty colours, by level against the player's: one
-- table each, as the quest row compares colours by identity.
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
	{ texture = CLASSES, texCoord = { 0.25, 0.49609375, 0, 0.25 }, color = { 1, 0.35, 0.3, 1 }, desaturated = true },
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

-- The quest row: its title line, a line per objective, a foot of rewards,
-- experience and money with the party at its right, the tracking box
-- centred in its own column on the left.
local CHECK_COLUMN = 30
local X0 = CHECK_COLUMN + 2 -- where the title, lines and foot start
local ROW_PAD = 8
local TOP, LINE, FOOT = 22, 17, 22 -- the title line's, an objective's and the foot's height
local ROW_GAP = 8 -- between rows: half above, half below
local INSET = ROW_GAP / 2
local TITLE_Y = -INSET - TOP / 2
local BAR_WIDTH, BAR_GAP, SEGMENTS = 72, 6, 12
local REWARD, REWARD_GAP, MEMBER, MEMBER_GAP = 18, 3, 16, 2
local TICK, MARKER_GAP, CHAIN_GAP, FACT_GAP = 16, 5, 6, 8
-- The row's own colours: done, an objective's words, the experience, the money and a member.
local DONE, OBJECTIVE, XP, WHITE = { 0.25, 0.75, 0.25, 1 }, { 0.8, 0.8, 0.8, 1 }, { 0.6, 0.6, 1, 1 }, { 1, 1, 1, 1 }

local function HasFoot(item)
	return #item.rewards > 0 or item.xp ~= nil or item.money ~= nil or item.party ~= nil
end

local function QuestHeight(item)
	return TOP + #item.objectives * LINE + (HasFoot(item) and FOOT or 0) + ROW_GAP
end

-- Shows or hides region, a widget or a region, when holder[key] says it
-- is the other way: no client call for a state it already has.
local function Shown(holder, key, region, shown)
	if holder[key] == shown then return end
	holder[key] = shown
	region:SetShown(shown)
end

local function QuestRow(UI)
	local borderSize -- measured on the first row, for every icon and box

	local function Font(fs, style, color)
		fs:SetFont(UI:Font(style))
		if color then fs:SetTextColor(color[1], color[2], color[3], color[4]) end
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		return fs
	end

	-- Objective line k: its words, right anchored once at its fixed middle.
	local function Line(row, k)
		local line = row.lines[k]
		if not line then
			line = { fs = Font(row:CreateFontString(nil, "ARTWORK"), "small"), mid = -INSET - TOP - (k - 1) * LINE - LINE / 2, shown = true }
			line.fs:SetPoint("RIGHT", row, "TOPRIGHT", -ROW_PAD, line.mid)
			row.lines[k] = line
		end
		return line
	end

	local function Icon(row, list, size)
		local icon = UI:Icon(row, { compact = true, size = size, borderSize = borderSize })
		icon.isShown = true
		list[#list + 1] = icon
		return icon
	end

	-- A fact of the foot (the experience or the money) at x; x past it.
	local function Fact(row, fact, text, x)
		Shown(fact, "shown", fact.fs, text ~= nil)
		if text == nil then return x end
		if fact.text ~= text then
			fact.text = text
			fact.fs:SetText(text)
			fact.width = FUI.Widget.TextWidth(fact.fs)
		end
		if fact.x ~= x or fact.mid ~= row.footMid then
			fact.x, fact.mid = x, row.footMid
			fact.fs:SetPoint("LEFT", row, "TOPLEFT", x, row.footMid)
		end
		return x + fact.width + FACT_GAP
	end

	-- Icons in a row, from x by step (negative: right to left), each
	-- painted by paint(icon, entry) when its entry changed.
	local function Icons(row, icons, size, entries, point, x, step, paint)
		for k, entry in ipairs(entries) do
			local icon = icons[k] or Icon(row, icons, size)
			if icon.entry ~= entry then
				icon.entry = entry
				paint(icon, entry)
			end
			if icon.mid ~= row.footMid then
				icon.mid = row.footMid
				icon:SetPoint(point, row, "TOP" .. point, x + (k - 1) * step, row.footMid)
			end
			Shown(icon, "isShown", icon, true)
		end
		for k = #entries + 1, #icons do Shown(icons[k], "isShown", icons[k], false) end
	end

	local function PaintReward(icon, reward)
		icon:SetTexture(reward.texture)
		icon:SetCount(reward.count)
		icon:SetTooltip(reward.tooltip)
	end

	local function PaintMember(icon, member)
		local texture, coords, color = icon.texture, member.texCoord, member.color or WHITE
		texture:SetTexture(member.texture)
		texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		texture:SetVertexColor(color[1], color[2], color[3], color[4])
		texture:SetDesaturated(member.desaturated == true)
	end

	return {
		height = function(item) return QuestHeight(item) end,
		create = function(row, list)
			borderSize = borderSize or UI:BorderSize(list:GetFrame())
			row.check = UI:Checkbox(row, {
				compact = true, size = 2 * borderSize,
				onChange = function(_, checked) if row.item then row.item.checked = checked end end,
			})
			row.check:SetPoint("CENTER", row, "LEFT", CHECK_COLUMN / 2 + 2, 0)
			row.level = UI:Badge(row, {})
			row.level:SetPoint("LEFT", row, "TOPLEFT", X0, TITLE_Y)
			row.tick = row:CreateTexture(nil, "ARTWORK")
			row.tick:SetSize(TICK, TICK)
			row.tick:SetPoint("LEFT", row, "TOPLEFT", X0, TITLE_Y)
			FUI.Pieces.SetIcon(row.tick, "check")
			row.tick:SetVertexColor(DONE[1], DONE[2], DONE[3], DONE[4])
			row.tick:Hide()
			row.chain = UI:Badge(row, {})
			row.chain:SetPoint("RIGHT", row, "TOPRIGHT", -ROW_PAD, TITLE_Y)
			row.title = Font(row:CreateFontString(nil, "ARTWORK"), "body")
			row.xp = { fs = Font(row:CreateFontString(nil, "ARTWORK"), "small", XP), shown = true }
			row.money = { fs = Font(row:CreateFontString(nil, "ARTWORK"), "small", WHITE), shown = true }
			row.lines, row.rewards, row.members, row.cache = {}, {}, {}, {}
			-- (a Badge applies itself again on every OnShow: both start shown)
			row.shown = { tick = false, level = true, chain = true }
		end,
		bind = function(row, item)
			local shown, cache = row.shown, row.cache
			-- The title line: the level pill, or a tick once done; the chain step.
			local done = item.done == true
			Shown(shown, "tick", row.tick, done)
			Shown(shown, "level", row.level, not done)
			if not done and cache.level ~= item.level then
				cache.level = item.level
				row.level:SetText(tostring(item.level))
			end
			if cache.color ~= item.color then
				cache.color = item.color
				row.level:SetColor(item.color, "onAccent")
				row.title:SetTextColor(item.color[1], item.color[2], item.color[3])
			end
			Shown(shown, "chain", row.chain, item.chain ~= nil)
			if item.chain and cache.chain ~= item.chain then
				cache.chain = item.chain
				row.chain:SetText(item.chain)
			end
			local layout = (done and "tick" or "pill") .. (item.chain and "+chain" or "")
			if cache.layout ~= layout then
				cache.layout = layout
				row.title:ClearAllPoints()
				row.title:SetPoint("LEFT", done and row.tick or row.level:GetFrame(), "RIGHT", MARKER_GAP, 0)
				if item.chain then
					row.title:SetPoint("RIGHT", row.chain:GetFrame(), "LEFT", -CHAIN_GAP, 0)
				else
					row.title:SetPoint("RIGHT", row, "TOPRIGHT", -ROW_PAD, TITLE_Y)
				end
			end
			if cache.title ~= item.title then
				cache.title = item.title
				row.title:SetText(item.title)
			end
			row.check:SetChecked(item.checked == true, true)
			-- The objectives: a bar before a counted one's words.
			for k, objective in ipairs(item.objectives) do
				local line = Line(row, k)
				Shown(line, "shown", line.fs, true)
				local counted = not done and objective.need ~= nil and objective.need > 1
				if counted then
					if not line.bar then
						line.bar = UI:ProgressBar(row, { width = BAR_WIDTH })
						line.bar:SetPoint("LEFT", row, "TOPLEFT", X0, line.mid)
						line.barShown = true
					end
					Shown(line, "barShown", line.bar, true)
					local need = objective.need
					local segments = need <= SEGMENTS and need or 0
					if line.segments ~= segments then
						line.segments = segments
						line.bar:SetSegments(segments)
					end
					line.bar:SetValue(math.min(objective.have, need), need)
				elseif line.bar then
					Shown(line, "barShown", line.bar, false)
				end
				local x = counted and X0 + BAR_WIDTH + BAR_GAP or X0
				if line.x ~= x then
					line.x = x
					line.fs:SetPoint("LEFT", row, "TOPLEFT", x, line.mid)
				end
				local color = (done or objective.done) and DONE or OBJECTIVE
				if line.color ~= color then
					line.color = color
					line.fs:SetTextColor(color[1], color[2], color[3], color[4])
				end
				if line.text ~= objective.text then
					line.text = objective.text
					line.fs:SetText(objective.text)
				end
			end
			for k = #item.objectives + 1, #row.lines do
				local line = row.lines[k]
				Shown(line, "shown", line.fs, false)
				if line.bar then Shown(line, "barShown", line.bar, false) end
			end
			-- The foot.
			row.footMid = -INSET - TOP - #item.objectives * LINE - FOOT / 2
			Icons(row, row.rewards, REWARD, item.rewards, "LEFT", X0, REWARD + REWARD_GAP, PaintReward)
			local x = X0 + #item.rewards * (REWARD + REWARD_GAP) + (#item.rewards > 0 and REWARD_GAP or 0)
			x = Fact(row, row.xp, item.xp and (item.xp .. " XP"), x)
			Fact(row, row.money, item.money, x)
			Icons(row, row.members, MEMBER, item.party or {}, "RIGHT", -ROW_PAD, -(MEMBER + MEMBER_GAP), PaintMember)
		end,
	}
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
		rowTypes = { zone = UI:NavHeaderRow({ height = ZONE_HEIGHT, haloSide = "left" }), quest = QuestRow(UI) },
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

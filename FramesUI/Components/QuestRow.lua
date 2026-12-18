local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A quest log's quest as a VirtualList row type: plain data in, no quest API
called. Mix it with a NavHeaderRow for the zones; the quest log's look
lights rows from the left (beamEdge = "left", haloSide = "left").

	local quest = UI:QuestRow({
		onCheck = function(list, item, checked) end,              -- the tracking box
		onRewardEnter = function(list, item, reward, frame) end,  -- default: reward.tooltip in GameTooltip
		onRewardLeave = function(list, item, reward, frame) end,
		onRewardClick = function(list, item, reward, frame, mouseButton) end,  -- default: the row's click
		deferParty = function(list) return busy end,              -- or true: bind leaves the party out
		paintMember = function(texture, member, row) end,         -- default: member's texture, texCoord, color, desaturated
	})
	local list = UI:VirtualList(parent, {
		beamEdge = "left",
		rowTypes = { zone = UI:NavHeaderRow({ haloSide = "left" }), quest = quest },
		items = { {
			type = "quest", title = "Report to Gryan", level = 9, color = difficulty,   -- color: title and pill
			done = false, chain = "3/6", checked = true,
			objectives = { { text = "Defias Thugs slain: 4/12", have = 4, need = 12 }, { text = "Find Gryan" } },
			rewards = { { texture = 134400, count = 2, tooltip = { itemID = 2589 } } }, xp = 450, money = "1g 20s",
			party = { { texture = classIcons, texCoord = { 0, 0.25, 0, 0.25 } } },
		} },
		onClick = ..., onEnter = ..., onLeave = ...,   -- the row's own hooks are the list's
	})
	quest.PaintParty(list:GetRow(item))   -- paints a deferred party; false when nothing waited

Top down, left aligned past the tracking box's column (a compact Checkbox
centred top to bottom; check = false leaves it out):
  * the title line: the level in a Badge pill in item.color (done: a tick
    in the success colour in its place), the title, and item.chain a pill
    at the right
  * a line per objective: a counted one (need of 2 or more, bar ~= false)
    has a segmented ProgressBar before its words; a done quest's lines and
    an objective with done = true are in the success colour
  * the foot: item.rewards as compact chamfered Icons, item.xp (a number:
    "450 XP") and item.money; the party's compact Icons at its right
  * half the row gap above and below
UI:QuestRowHeight(item) is the row type's height: VirtualList asks it on
SetItems, RefreshItem and Rebind.

Bind cost: each region remembers what it shows, so binding the same data
again makes no client call, and a new quest costs only what differs. Lines
and bars sit at fixed places per index and are anchored once; texts and
colours are set when they change. Colour tables are compared by identity:
pass shared tables. A theme change binds everything again in full.

The party: with deferParty, bind hides the old quest's members and leaves
row.partyPending set; PaintParty(row) paints them later (a few rows a
frame, say). Colours: theme.quest.
]]
local Widget = FUI.Widget

local COLUMN = 30 -- the tracking box's column
local X0 = COLUMN + 2 -- where the title, lines and foot start
local PADDING = 8
local TOP, LINE, FOOT = 22, 17, 22 -- the title line's, an objective's and the foot's height
local GAP = 8 -- between rows: half above, half below
local INSET = GAP / 2
local TITLE_Y = -INSET - TOP / 2
local BAR_WIDTH, BAR_GAP, SEGMENTS = 72, 6, 12
local REWARD, REWARD_GAP = 18, 3
local MEMBER, MEMBER_GAP = 16, 2
local TICK = 16
local MARKER_GAP, CHAIN_GAP, FACT_GAP = 5, 6, 8

local QuestRow = {}
FUI.QuestRow = QuestRow

local function HasFoot(item)
	local rewards, party = item.rewards, item.party
	if (rewards and #rewards > 0) or item.xp or item.money then return true end
	return party ~= nil and #party > 0
end

-- The row's height: its title, a line per objective, its foot, the gap.
function QuestRow.Height(item)
	local objectives = item.objectives
	return TOP + (objectives and #objectives or 0) * LINE + (HasFoot(item) and FOOT or 0) + GAP
end

-- Counted: two or more to do, shown with a bar.
local function Counted(item, objective)
	return not item.done and objective.need ~= nil and objective.need > 1 and objective.bar ~= false
end

local function XpText(xp)
	if not xp then return nil end
	return type(xp) == "number" and (xp .. " XP") or tostring(xp)
end

function QuestRow.New(context, opts)
	opts = opts or {}
	local check = opts.check ~= false
	local borderSize -- measured on the first row, for every icon and box of this type
	local rowType = { height = function(item) return QuestRow.Height(item) end }

	local function Font(fs, style)
		fs:SetFont(context:Font(style))
		return fs
	end

	-- Objective line k: its words, right anchored once at its fixed middle.
	local function Line(row, k)
		local line = row.lines[k]
		if not line then
			local fs = Font(row:CreateFontString(nil, "ARTWORK"), "small")
			fs:SetJustifyH("LEFT")
			fs:SetWordWrap(false)
			line = { fs = fs, mid = -INSET - TOP - (k - 1) * LINE - LINE / 2, shown = true }
			fs:SetPoint("RIGHT", row, "TOPRIGHT", -PADDING, line.mid)
			row.lines[k] = line
		end
		return line
	end

	local function Bar(row, line)
		if not line.bar then
			line.bar = context:ProgressBar(row, { width = BAR_WIDTH })
			line.bar:SetPoint("LEFT", row, "TOPLEFT", X0, line.mid)
			line.barShown = true
		end
		return line.bar
	end

	local function RewardEnter(frame)
		local row = frame.row
		if not row.item then return end
		if opts.onRewardEnter then return opts.onRewardEnter(row.list, row.item, frame.reward, frame) end
		Widget.ShowTooltip(frame, frame.reward.tooltip, nil, "ANCHOR_LEFT")
	end
	local function RewardLeave(frame)
		local row = frame.row
		if opts.onRewardLeave then return opts.onRewardLeave(row.list, row.item, frame.reward, frame) end
		if frame.reward and frame.reward.tooltip then GameTooltip:Hide() end
	end
	local function RewardClick(frame, mouseButton)
		local row = frame.row
		if not row.item then return end
		if opts.onRewardClick then return opts.onRewardClick(row.list, row.item, frame.reward, frame, mouseButton) end
		row.list:Click(row, mouseButton)
	end

	local function Icon(row, size)
		local icon = context:Icon(row, { compact = true, size = size, borderSize = borderSize })
		icon.isShown = true
		return icon
	end

	local function Reward(row, k)
		local icon = row.rewards[k]
		if not icon then
			icon = Icon(row, REWARD)
			local frame = icon:GetFrame()
			frame.row = row
			frame:EnableMouse(true)
			frame:SetScript("OnEnter", RewardEnter)
			frame:SetScript("OnLeave", RewardLeave)
			frame:SetScript("OnMouseUp", RewardClick)
			row.rewards[k] = icon
		end
		return icon
	end

	-- Shows or hides a widget or region whose last state is in holder[key].
	local function Shown(holder, key, region, shown)
		if holder[key] == shown then return end
		holder[key] = shown
		region:SetShown(shown)
	end

	-- A fact of the foot (the experience or the money) at x on the foot's
	-- line; x past it.
	local function Fact(row, fact, text, x)
		Shown(fact, "shown", fact.fs, text ~= nil)
		if text == nil then return x end
		if fact.text ~= text then
			fact.text = text
			fact.fs:SetText(text)
			fact.width = Widget.TextWidth(fact.fs)
		end
		if fact.x ~= x or fact.mid ~= row.footMid then
			fact.x, fact.mid = x, row.footMid
			fact.fs:SetPoint("LEFT", row, "TOPLEFT", x, row.footMid)
		end
		return x + fact.width + FACT_GAP
	end

	local function PaintMember(texture, member)
		if member.texture ~= nil then texture:SetTexture(member.texture) end
		local coords = member.texCoord
		if coords then texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
		local color = member.color
		texture:SetVertexColor(context:ColorRGBA(color or "heading"))
		texture:SetDesaturated(member.desaturated == true)
	end

	-- The party's icons at the foot's right, right to left.
	local function Party(row, party)
		local count = party and #party or 0
		local paint = opts.paintMember or PaintMember
		for k = 1, count do
			local icon = row.members[k]
			if not icon then
				icon = Icon(row, MEMBER)
				row.members[k] = icon
			end
			local member = party[k]
			if icon.member ~= member then
				icon.member = member
				paint(icon.texture, member, row)
			end
			if icon.mid ~= row.footMid then
				icon.mid = row.footMid
				icon:SetPoint("RIGHT", row, "TOPRIGHT", -PADDING - (k - 1) * (MEMBER + MEMBER_GAP), row.footMid)
			end
			Shown(icon, "isShown", icon, true)
		end
		for k = count + 1, #row.members do
			local icon = row.members[k]
			icon.member = nil
			Shown(icon, "isShown", icon, false)
		end
	end

	-- Paints the party bind left out; false when none waited.
	function rowType.PaintParty(row)
		if not (row and row.partyPending and row.item) then return false end
		row.partyPending = false
		Party(row, row.item.party)
		return true
	end

	-- Fonts and colours of the current theme; every cache forgotten, so
	-- the bind after sets everything again.
	local function Restyle(row)
		row.theme = context.theme
		row.cache = {}
		local styles = context.theme.quest
		Font(row.title, "body")
		row.tick:SetVertexColor(context:ColorRGBA(styles.done))
		for _, line in ipairs(row.lines) do
			Font(line.fs, "small")
			line.color = nil
		end
		Font(row.xp.fs, "small")
		row.xp.fs:SetTextColor(context:ColorRGBA(styles.xp))
		Font(row.money.fs, "small")
		row.money.fs:SetTextColor(context:ColorRGBA(styles.money))
		row.xp.text, row.money.text = nil, nil
		for _, icon in ipairs(row.rewards) do icon.textureValue, icon.countValue = nil, nil end
		for _, icon in ipairs(row.members) do icon.member = nil end
	end

	function rowType.create(row, list)
		borderSize = borderSize or opts.borderSize or context:BorderSize(list:GetFrame())
		row.list = list
		if check then
			row.check = context:Checkbox(row, {
				compact = true, size = 2 * borderSize,
				onChange = function(_, checked)
					local item = row.item
					if not item then return end
					item.checked = checked
					if opts.onCheck then opts.onCheck(list, item, checked) end
				end,
			})
			row.check:SetPoint("CENTER", row, "LEFT", COLUMN / 2 + 2, 0)
		end
		row.level = context:Badge(row, { text = "" })
		row.level:SetPoint("LEFT", row, "TOPLEFT", X0, TITLE_Y)
		row.tick = row:CreateTexture(nil, "ARTWORK")
		row.tick:SetSize(TICK, TICK)
		row.tick:SetPoint("LEFT", row, "TOPLEFT", X0, TITLE_Y)
		FUI.Pieces.SetIcon(row.tick, "check")
		row.tick:Hide()
		row.chain = context:Badge(row, { text = "" })
		row.chain:SetPoint("RIGHT", row, "TOPRIGHT", -PADDING, TITLE_Y)
		row.title = row:CreateFontString(nil, "ARTWORK")
		row.title:SetJustifyH("LEFT")
		row.title:SetWordWrap(false)
		row.xp = { fs = row:CreateFontString(nil, "ARTWORK"), shown = true }
		row.money = { fs = row:CreateFontString(nil, "ARTWORK"), shown = true }
		row.lines, row.rewards, row.members = {}, {}, {}
		-- (a Badge applies itself again on every OnShow: both start shown)
		row.questState = { tick = false, level = true, chain = true }
		Restyle(row)
	end

	function rowType.bind(row, item, list)
		if row.theme ~= context.theme then Restyle(row) end
		local state, cache, styles = row.questState, row.cache, context.theme.quest
		-- The title line.
		local done = item.done == true
		local pill = item.level ~= nil and not done
		Shown(state, "tick", row.tick, done)
		Shown(state, "level", row.level, pill)
		if pill then
			local text = tostring(item.level)
			if cache.level ~= text then
				cache.level = text
				row.level:SetText(text)
			end
			if cache.levelColor ~= item.color then
				cache.levelColor = item.color
				row.level:SetColor(item.color, "onAccent")
			end
		end
		local chain = item.chain
		Shown(state, "chain", row.chain, chain ~= nil)
		if chain and cache.chain ~= chain then
			cache.chain = chain
			row.chain:SetText(chain)
		end
		local layout = (done and "tick" or pill and "pill" or "none") .. (chain and "+chain" or "")
		if cache.titleLayout ~= layout then
			cache.titleLayout = layout
			local title = row.title
			title:ClearAllPoints()
			if done then
				title:SetPoint("LEFT", row.tick, "RIGHT", MARKER_GAP, 0)
			elseif pill then
				title:SetPoint("LEFT", row.level:GetFrame(), "RIGHT", MARKER_GAP, 0)
			else
				title:SetPoint("LEFT", row, "TOPLEFT", X0, TITLE_Y)
			end
			if chain then
				title:SetPoint("RIGHT", row.chain:GetFrame(), "LEFT", -CHAIN_GAP, 0)
			else
				title:SetPoint("RIGHT", row, "TOPRIGHT", -PADDING, TITLE_Y)
			end
		end
		local text = item.title or ""
		if cache.title ~= text then
			cache.title = text
			row.title:SetText(text)
		end
		local color = item.titleColor or item.color or styles.title
		if cache.titleColor ~= color then
			cache.titleColor = color
			row.title:SetTextColor(context:ColorRGBA(color))
		end
		if row.check then row.check:SetChecked(item.checked == true, true) end
		-- The objectives: a line each at its fixed place.
		local objectives = item.objectives or {}
		for k, objective in ipairs(objectives) do
			local line = Line(row, k)
			Shown(line, "shown", line.fs, true)
			local counted = Counted(item, objective)
			if counted then
				local bar = Bar(row, line)
				Shown(line, "barShown", bar, true)
				local need = objective.need
				local segments = need <= SEGMENTS and need or 0
				if line.segments ~= segments then
					line.segments = segments
					bar:SetSegments(segments)
				end
				bar:SetValue(math.min(objective.have or 0, need), need)
			elseif line.bar then
				Shown(line, "barShown", line.bar, false)
			end
			local x = counted and X0 + BAR_WIDTH + BAR_GAP or X0
			if line.x ~= x then
				line.x = x
				line.fs:SetPoint("LEFT", row, "TOPLEFT", x, line.mid)
			end
			local lineColor = (done or objective.done) and styles.done or styles.objective
			if line.color ~= lineColor then
				line.color = lineColor
				line.fs:SetTextColor(context:ColorRGBA(lineColor))
			end
			local words = objective.text or ""
			if line.text ~= words then
				line.text = words
				line.fs:SetText(words)
			end
		end
		for k = #objectives + 1, #row.lines do
			local line = row.lines[k]
			Shown(line, "shown", line.fs, false)
			if line.bar then Shown(line, "barShown", line.bar, false) end
		end
		-- The foot: rewards and facts on the left, the party on the right.
		row.footMid = -INSET - TOP - #objectives * LINE - FOOT / 2
		local rewards = item.rewards or {}
		local x = X0
		for k, reward in ipairs(rewards) do
			local icon = Reward(row, k)
			icon:GetFrame().reward = reward
			if icon.textureValue ~= reward.texture then
				icon.textureValue = reward.texture
				icon:SetTexture(reward.texture)
			end
			local count = reward.count and reward.count > 1 and reward.count or nil
			if icon.countValue ~= count then
				icon.countValue = count
				icon:SetCount(count)
			end
			if icon.mid ~= row.footMid then
				icon.mid = row.footMid
				icon:SetPoint("LEFT", row, "TOPLEFT", x, row.footMid)
			end
			Shown(icon, "isShown", icon, true)
			x = x + REWARD + REWARD_GAP
		end
		for k = #rewards + 1, #row.rewards do
			local icon = row.rewards[k]
			icon:GetFrame().reward = nil
			Shown(icon, "isShown", icon, false)
		end
		if #rewards > 0 then x = x + REWARD_GAP end
		x = Fact(row, row.xp, XpText(item.xp), x)
		Fact(row, row.money, item.money or nil, x)
		local defer = opts.deferParty
		if type(defer) == "function" then defer = defer(list) end
		if defer then
			row.partyPending = true
			Party(row, nil)
		else
			row.partyPending = false
			Party(row, item.party)
		end
	end

	return rowType
end

function FUI.Context:QuestRow(opts)
	return QuestRow.New(self, opts)
end

function FUI.Context:QuestRowHeight(item)
	return QuestRow.Height(item)
end

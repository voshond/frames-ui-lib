local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Hover and selection are directional light from the left edge
(beamEdge, default "left"; "right", "top" or "bottom" turn it, false keeps
the flat wash and the left bar). Selection wins on hover. Set beamStyle =
"strong" for a brighter beam with a wider hotspot.

A long list that only makes the rows in view, with row types of the
caller's own: a quest log, a bag, a roster.

	local list = UI:VirtualList(parent, {
		width = 260, height = 400,
		rowTypes = {
			zone = { height = 22, header = true,
				create = function(row, list) row.text = row:CreateFontString(nil, "OVERLAY") ... end,
				bind = function(row, item, list) row.text:SetText(item.name) end },
			quest = { height = function(item, list) return 20 + 14 * #item.objectives end,
				create = ..., bind = ... },
		},
		items = {
			{ type = "zone", name = "Elwynn Forest" },
			{ type = "quest", name = "A Threat Within" },
		},
		selected = item,                                     -- the chosen item (a fill and a bar)
		onClick = function(list, item, row, mouseButton) end,  -- a left click
		onRightClick = function(list, item, row) end,
		onDoubleClick = function(list, item, row) end,       -- a second left click
		onEnter = function(list, item, row) end, onLeave = function(list, item, row) end,
		onToggle = function(list, item, collapsed) end,      -- return false: stay as it is
	})
	list:SetItems(items); list:ScrollToItem(item); list:SetSelected(item)
	list:SetCollapsed(item, true); list:RefreshItem(item); list:Rebind()

Every item has a type, a key of rowTypes. A row type gives its rows'
height, create(row) (once per row: its regions and frames) and
bind(row, item) (shows an item on the row). UI:NavHeaderRow and
UI:NavItemRow are ready-made row types in a NavList's look (Rows.lua). The height is a number or
function(item, list), and a number in item.height wins over both. Heights
are Lua only: the list asks for an item's height on SetItems, RefreshItem
and Rebind, never on a scroll step. A row whose height changed is resized
there, and the rows below it move. A row is a Button made by the
list; create adds to it, and the list keeps what it made (row.highlight,
the hover wash; row.selectedFill and row.marker, the chosen row's look).
highlight = false on a row type leaves the wash out.

Headers: an item is a header when item.header or its row type's header is
true. A header with collapsed = true hides the items after it up to the
next header of its level or less (item.level, 0 by default). A left click
on a header turns its collapsed (calling onToggle first, which can say no
by returning false) and then calls onClick. SetCollapsed sets it and calls
nothing. The list writes item.collapsed on the caller's item.

Cost per scroll step: rows sit at fixed places in the scrolled content, so
a step that brings no row in or out makes no client call at all. A row
that comes into view is taken from its type's pool, preferring the row that
showed the same item last, binds only when its item changed, and is
anchored again only when its place changed. Rows that leave are hidden and
go back to their pool. Items are matched by identity: SetItems with the
same tables binds nothing again. RefreshItem(item) and Rebind() bind again
when an item's data changed; a theme change binds every row again.

The list scrolls in a ScrollArea (list.area) with its bar. Colours:
theme.virtual.
]]
local VirtualList = FUI.Widget:Extend("VirtualList")

local WIDTH, HEIGHT, MARKER, WHEEL_ROWS = 240, 300, 2, 3

function VirtualList:OnCreate(parent, opts)
	FUI.Highlight.ListEdge(opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame:SetSize(opts.width or WIDTH, opts.height or HEIGHT)
	self.rowTypes = opts.rowTypes or {}
	self.selected = opts.selected
	-- type -> free rows; item -> the row showing it; all rows ever made;
	-- item -> its height, asked once per SetItems, RefreshItem or Rebind.
	self.pools, self.active, self.rows, self.heightOf = {}, {}, {}, {}
	-- item -> the row that showed it last, while that row keeps it bound.
	self.lastRow = setmetatable({}, { __mode = "k" })
	self.viewHeight = frame:GetHeight() or 0
	self.area = self.context:ScrollArea(frame, {
		step = opts.step or WHEEL_ROWS * self:SmallestHeight(),
		onScroll = function(_, offset) self:Refresh(offset) end,
	})
	self.area:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	self.area:SetSize(frame:GetWidth() or 0, self.viewHeight)
	frame:HookScript("OnSizeChanged", function(_, width, height)
		if self.released or type(height) ~= "number" then return end
		self.viewHeight = height
		self.area:SetSize(width, height)
		self:Refresh(nil, true)
	end)
	self.items = opts.items or {}
	self:Layout()
end

-- The wheel step's row: the smallest numeric height (a function height
-- can't be asked without an item), 20 without one.
function VirtualList:SmallestHeight()
	local smallest
	for _, rowType in pairs(self.rowTypes) do
		local height = rowType.height
		if type(height) == "number" and (not smallest or height < smallest) then smallest = height end
	end
	return smallest or 20
end

function VirtualList:RowType(item)
	local rowType = self.rowTypes[item.type]
	if not rowType then error("FramesUI: VirtualList has no row type " .. tostring(item.type), 3) end
	return rowType
end

-- An item's height: item.height, else its row type's number or function.
function VirtualList:MeasureItem(item)
	if type(item.height) == "number" then return item.height end
	local height = self:RowType(item).height
	if type(height) == "function" then return height(item, self) end
	return height
end

function VirtualList:ItemHeight(item)
	local height = self.heightOf[item]
	if not height then
		height = self:MeasureItem(item)
		self.heightOf[item] = height
	end
	return height
end

function VirtualList:IsHeader(item)
	return item.header == true or self:RowType(item).header == true
end

-- Fonts and colours follow the theme: every row binds again (not on the
-- first Apply, right after the rows were bound).
function VirtualList:OnApply(theme)
	if not self.applied then
		self.applied = true
		return
	end
	self:Rebind()
end

function VirtualList:ApplyState()
	for _, row in ipairs(self.rows) do self:StyleRow(row) end
end

function VirtualList:StyleRow(row)
	local styles = self.context.theme.virtual
	if row.highlight then FUI.Highlight.RowColor(self.context, row.highlight, styles.hover, self.opts.beamEdge, self.opts.beamStyle) end
	FUI.Highlight.RowColor(self.context, row.selectedFill, styles.selected, self.opts.beamEdge, self.opts.beamStyle)
	row.marker:SetVertexColor(self.context:ColorRGBA(styles.marker))
end

-- The items that show (none under a collapsed header), each one's top and
-- height in the content, and the content's height.
function VirtualList:Layout()
	local shown, tops, heights, indexOf, top = {}, {}, {}, {}, 0
	local hideBelow
	for _, item in ipairs(self.items) do
		local header = self:IsHeader(item)
		local level = item.level or 0
		if hideBelow and header and level <= hideBelow then hideBelow = nil end
		if not hideBelow then
			local index = #shown + 1
			local height = self:ItemHeight(item)
			shown[index], tops[index], heights[index], indexOf[item] = item, top, height, index
			top = top + height
			if header and item.collapsed then hideBelow = level end
		end
	end
	self.shown, self.tops, self.heights, self.indexOf = shown, tops, heights, indexOf
	self.first = nil
	self.area:SetContentHeight(top)
	self:Refresh(nil, true)
end

-- The index of the shown item at `offset` from the content's top.
function VirtualList:IndexAt(offset)
	local tops = self.tops
	local low, high = 1, #tops
	while low < high do
		local middle = math.ceil((low + high) / 2)
		if tops[middle] <= offset then low = middle else high = middle - 1 end
	end
	return low
end

--[[
Puts the items in view on rows. offset: the content's scroll (the area's
by default). Without `force`, a range of items in view that didn't change
costs nothing.
]]
function VirtualList:Refresh(offset, force)
	if self.released or not self.shown then return end
	offset = offset or self.area:GetScroll()
	local shown, tops = self.shown, self.tops
	local first, last = 1, 0
	if #shown > 0 then
		first = self:IndexAt(offset)
		last = first
		local bottom = offset + self.viewHeight
		while last < #shown and tops[last + 1] < bottom do last = last + 1 end
	end
	if not force and first == self.first and last == self.last then return end
	self.first, self.last = first, last
	local indexOf = self.indexOf
	-- In creation order, not pairs(): the pool order decides which free row
	-- a new item takes, and it must not change from one session to the next.
	for _, row in ipairs(self.rows) do
		local item = row.item
		local index = item and indexOf[item]
		if item and (not index or index < first or index > last) then self:Free(item, row) end
	end
	local heights = self.heights
	for index = first, last do self:Place(shown[index], tops[index], heights[index]) end
end

-- Shows `item` on a row at `top`, `height` tall: binds, anchors and sizes
-- only what changed.
function VirtualList:Place(item, top, height)
	local row = self.active[item]
	if not row then
		row = self:Take(item)
		self.active[item] = row
		row.item = item
	end
	if row.boundItem ~= item then
		row.boundItem = item
		self.lastRow[item] = row
		self:RowType(item).bind(row, item, self)
	end
	if row.top ~= top then
		row.top = top
		local content = self.area:GetContent()
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
		row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -top)
	end
	if row.rowHeight ~= height then
		row.rowHeight = height
		row:SetHeight(height)
	end
	local selected = item == self.selected
	if row.isSelected ~= selected then
		row.isSelected = selected
		row.selectedFill:SetShown(selected)
		row.marker:SetShown(selected and not self.opts.beamEdge)
		-- Let the client track hover across recycled rows, but suppress
		-- its HIGHLIGHT layer while the selection beam is visible.
		if self.opts.beamEdge and row.highlight then row.highlight:SetShown(not selected) end
	end
	if not row.visible then
		row.visible = true
		row:Show()
	end
end

-- A free row of the item's type: the one that showed it last if it is
-- still free, else any, else a new one.
function VirtualList:Take(item)
	local name = item.type
	local pool = self.pools[name]
	if not pool then
		pool = {}
		self.pools[name] = pool
	end
	local last = self.lastRow[item]
	if last and last.item == nil and last.type == name and last.boundItem == item then
		for index = #pool, 1, -1 do
			if pool[index] == last then
				table.remove(pool, index)
				return last
			end
		end
	end
	local row = table.remove(pool)
	return row or self:NewRow(name)
end

function VirtualList:Free(item, row)
	self.active[item] = nil
	row.item = nil
	row.visible = false
	row:Hide()
	local pool = self.pools[row.type]
	pool[#pool + 1] = row
end

function VirtualList:NewRow(name)
	local rowType = self.rowTypes[name]
	local row = CreateFrame("Button", nil, self.area:GetContent())
	row.type = name
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.selectedFill = row:CreateTexture(nil, "BACKGROUND", nil, -8)
	FUI.Highlight.RowTexture(row.selectedFill, self.opts.beamEdge, self.opts.beamStyle)
	row.selectedFill:Hide()
	row.marker = row:CreateTexture(nil, "BACKGROUND", nil, -7)
	row.marker:SetColorTexture(1, 1, 1, 1)
	row.marker:SetPoint("TOPLEFT")
	row.marker:SetPoint("BOTTOMLEFT")
	row.marker:SetWidth(MARKER)
	row.marker:Hide()
	row.isSelected = false
	if rowType.highlight ~= false then
		-- The client shows a Button's HIGHLIGHT layer under the mouse by itself.
		row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
		FUI.Highlight.RowTexture(row.highlight, self.opts.beamEdge, self.opts.beamStyle)
	end
	row:SetScript("OnClick", function(_, mouseButton) self:Click(row, mouseButton) end)
	if self.opts.onDoubleClick then
		-- The client sends a second click within the double-click time here,
		-- not to OnClick.
		row:SetScript("OnDoubleClick", function(_, mouseButton) self:DoubleClick(row, mouseButton) end)
	end
	row:SetScript("OnEnter", function()
		if row.item and self.opts.onEnter then self.opts.onEnter(self, row.item, row) end
	end)
	row:SetScript("OnLeave", function()
		if row.item and self.opts.onLeave then self.opts.onLeave(self, row.item, row) end
	end)
	rowType.create(row, self)
	self:StyleRow(row)
	self.rows[#self.rows + 1] = row
	return row
end

function VirtualList:Click(row, mouseButton)
	local item = row.item
	if not item or self.state.disabled then return end
	if mouseButton == "RightButton" then
		if self.opts.onRightClick then self.opts.onRightClick(self, item, row) end
		return
	end
	if self:IsHeader(item) then self:Toggle(item) end
	if self.opts.onClick then self.opts.onClick(self, item, row, mouseButton) end
end

function VirtualList:DoubleClick(row, mouseButton)
	if mouseButton == "RightButton" then return self:Click(row, mouseButton) end
	local item = row.item
	if not item or self.state.disabled then return end
	self.opts.onDoubleClick(self, item, row)
end

-- A click on a header: onToggle may keep it as it is by returning false.
function VirtualList:Toggle(item)
	local collapsed = not item.collapsed
	if self.opts.onToggle and self.opts.onToggle(self, item, collapsed) == false then return end
	self:SetCollapsed(item, collapsed)
end

--[[
Collapses or expands a header's items, without calling onToggle. The
header's row, while in view, hears it through its row type's
toggle(row, item, list, collapsed) when it has one (a chevron turning).
]]
function VirtualList:SetCollapsed(item, collapsed)
	collapsed = collapsed == true
	if (item.collapsed == true) == collapsed then return end
	item.collapsed = collapsed
	self:Layout()
	local row, toggle = self.active[item], self:RowType(item).toggle
	if row and toggle then toggle(row, item, self, collapsed) end
end

function VirtualList:IsCollapsed(item)
	return item.collapsed == true
end

-- New items, measured again. Rows keep the items they show when the same
-- tables come back.
function VirtualList:SetItems(items)
	self.items = items or {}
	self.heightOf = {}
	self:Layout()
end

function VirtualList:GetItems()
	return self.items
end

-- Marks an item as chosen (nil: none), without calling anything.
function VirtualList:SetSelected(item)
	if item == self.selected then return end
	self.selected = item
	self:Refresh(nil, true)
end

function VirtualList:GetSelected()
	return self.selected
end

-- The row showing `item`, or nil while it is out of view.
function VirtualList:GetRow(item)
	return self.active[item]
end

-- Binds an item's row again and measures it, when its data changed. A new
-- height moves the rows below.
function VirtualList:RefreshItem(item)
	local row = self.active[item]
	if row then
		row.boundItem = item
		self:RowType(item).bind(row, item, self)
	else
		local last = self.lastRow[item]
		if last and last.boundItem == item then last.boundItem = nil end
	end
	local height = self:MeasureItem(item)
	if height ~= self.heightOf[item] then
		self.heightOf[item] = height
		if self.indexOf[item] then self:Layout() end
	end
end

-- Measures every item and binds every row again on its next showing, and
-- the rows in view now.
function VirtualList:Rebind()
	for _, row in ipairs(self.rows) do row.boundItem = nil end
	self.heightOf = {}
	self:Layout()
end

--[[
Scrolls just enough to show `item`. Returns false when it doesn't show:
it isn't in the list, or a collapsed header hides it (expand that first).
]]
function VirtualList:ScrollToItem(item, instant)
	local index = self.indexOf[item]
	if not index then return false end
	self.area:ScrollIntoView(self.tops[index], self.heights[index], instant)
	return true
end

function VirtualList:OnRelease()
	self.area:Release()
	local opts = self.opts
	opts.onClick, opts.onRightClick, opts.onDoubleClick, opts.onEnter, opts.onLeave, opts.onToggle = nil, nil, nil, nil, nil, nil
end

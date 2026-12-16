local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A long list that only makes the rows in view, with row types of the
caller's own: a quest log, a bag, a roster.

	local list = UI:VirtualList(parent, {
		width = 260, height = 400,
		rowTypes = {
			zone = { height = 22, header = true,
				create = function(row, list) row.text = row:CreateFontString(nil, "OVERLAY") ... end,
				bind = function(row, item, list) row.text:SetText(item.name) end },
			quest = { height = 20, create = ..., bind = ... },
		},
		items = {
			{ type = "zone", name = "Elwynn Forest" },
			{ type = "quest", name = "A Threat Within" },
		},
		selected = item,                                     -- the chosen item (a fill and a bar)
		onClick = function(list, item, row, mouseButton) end,  -- a left click
		onRightClick = function(list, item, row) end,
		onEnter = function(list, item, row) end, onLeave = function(list, item, row) end,
		onToggle = function(list, item, collapsed) end,      -- return false: stay as it is
	})
	list:SetItems(items); list:ScrollToItem(item); list:SetSelected(item)
	list:SetCollapsed(item, true); list:RefreshItem(item); list:Rebind()

Every item has a type, a key of rowTypes. A row type gives its rows'
height, create(row) (once per row: its regions and frames) and
bind(row, item) (shows an item on the row). A row is a Button made by the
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
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame:SetSize(opts.width or WIDTH, opts.height or HEIGHT)
	self.rowTypes = opts.rowTypes or {}
	self.selected = opts.selected
	-- type -> free rows; item -> the row showing it; all rows ever made.
	self.pools, self.active, self.rows = {}, {}, {}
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

function VirtualList:SmallestHeight()
	local smallest
	for _, rowType in pairs(self.rowTypes) do
		if not smallest or rowType.height < smallest then smallest = rowType.height end
	end
	return smallest or 20
end

function VirtualList:RowType(item)
	local rowType = self.rowTypes[item.type]
	if not rowType then error("FramesUI: VirtualList has no row type " .. tostring(item.type), 3) end
	return rowType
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
	if row.highlight then row.highlight:SetVertexColor(self.context:ColorRGBA(styles.hover)) end
	row.selectedFill:SetVertexColor(self.context:ColorRGBA(styles.selected))
	row.marker:SetVertexColor(self.context:ColorRGBA(styles.marker))
end

-- The items that show (none under a collapsed header), each one's top in
-- the content, and the content's height.
function VirtualList:Layout()
	local shown, tops, indexOf, top = {}, {}, {}, 0
	local hideBelow
	for _, item in ipairs(self.items) do
		local header = self:IsHeader(item)
		local level = item.level or 0
		if hideBelow and header and level <= hideBelow then hideBelow = nil end
		if not hideBelow then
			local index = #shown + 1
			shown[index], tops[index], indexOf[item] = item, top, index
			top = top + self:RowType(item).height
			if header and item.collapsed then hideBelow = level end
		end
	end
	self.shown, self.tops, self.indexOf = shown, tops, indexOf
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
	for item, row in pairs(self.active) do
		local index = indexOf[item]
		if not index or index < first or index > last then self:Free(item, row) end
	end
	for index = first, last do self:Place(shown[index], tops[index]) end
end

-- Shows `item` on a row at `top`: binds and anchors only what changed.
function VirtualList:Place(item, top)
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
	local selected = item == self.selected
	if row.isSelected ~= selected then
		row.isSelected = selected
		row.selectedFill:SetShown(selected)
		row.marker:SetShown(selected)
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
	row:SetHeight(rowType.height)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.selectedFill = row:CreateTexture(nil, "BACKGROUND", nil, -8)
	row.selectedFill:SetAllPoints()
	row.selectedFill:SetColorTexture(1, 1, 1, 1)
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
		row.highlight:SetAllPoints()
		row.highlight:SetColorTexture(1, 1, 1, 1)
	end
	row:SetScript("OnClick", function(_, mouseButton) self:Click(row, mouseButton) end)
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

-- A click on a header: onToggle may keep it as it is by returning false.
function VirtualList:Toggle(item)
	local collapsed = not item.collapsed
	if self.opts.onToggle and self.opts.onToggle(self, item, collapsed) == false then return end
	self:SetCollapsed(item, collapsed)
end

-- Collapses or expands a header's items, without calling onToggle.
function VirtualList:SetCollapsed(item, collapsed)
	collapsed = collapsed == true
	if (item.collapsed == true) == collapsed then return end
	item.collapsed = collapsed
	self:Layout()
end

function VirtualList:IsCollapsed(item)
	return item.collapsed == true
end

-- New items. Rows keep the items they show when the same tables come back.
function VirtualList:SetItems(items)
	self.items = items or {}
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

-- Binds an item's row again, when its data changed.
function VirtualList:RefreshItem(item)
	local row = self.active[item]
	if not row then
		local last = self.lastRow[item]
		if last and last.boundItem == item then last.boundItem = nil end
		return
	end
	row.boundItem = item
	self:RowType(item).bind(row, item, self)
end

-- Binds every row again on its next showing, and the rows in view now.
function VirtualList:Rebind()
	for _, row in ipairs(self.rows) do row.boundItem = nil end
	self:Refresh(nil, true)
end

--[[
Scrolls just enough to show `item`. Returns false when it doesn't show:
it isn't in the list, or a collapsed header hides it (expand that first).
]]
function VirtualList:ScrollToItem(item, instant)
	local index = self.indexOf[item]
	if not index then return false end
	self.area:ScrollIntoView(self.tops[index], self:RowType(item).height, instant)
	return true
end

function VirtualList:OnRelease()
	self.area:Release()
	local opts = self.opts
	opts.onClick, opts.onRightClick, opts.onEnter, opts.onLeave, opts.onToggle = nil, nil, nil, nil, nil
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A sidebar list to pick a page from, as in Blizzard's settings: gold
category headers with their entries under them.

	local nav = UI:NavList(parent, {
		width = 180, height = 320,
		items = {
			{ id = "frames", text = "Frames", header = true },
			{ id = "player", text = "Player" },
			{ id = "castbar", text = "Cast bar", depth = 1 },
		},
		value = "player",
		rowHeight = 20,
		onSelect = function(nav, id, item) end,
	})
	nav:SetItems(items); nav:Select("castbar"); nav:GetValue()

Headers can't be chosen: they take no hover and no click. depth indents
an item by a fixed step. The chosen row has the selected fill and an
accent bar; the row under the mouse shows the wash. A list taller than the
frame scrolls in a ScrollArea with its bar. Only the rows in view exist and
they are reused as the list scrolls, so a long list costs what a short one
does. onSelect fires on a click on another row; Select calls nothing and
scrolls the row into view. Colours: theme.nav.
]]
local NavList = FUI.Widget:Extend("NavList")

local WIDTH, HEIGHT, ROW_HEIGHT, PADDING, INDENT, MARKER, WHEEL_ROWS = 180, 300, 20, 8, 12, 2, 3

function NavList:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame:SetSize(opts.width or WIDTH, opts.height or HEIGHT)
	self.items = opts.items or {}
	self.value = opts.value
	self.rows = {}
	self.area = self.context:ScrollArea(frame, {
		step = WHEEL_ROWS * self:RowHeight(),
		onScroll = function() self:Refresh() end,
	})
	self.area:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	frame:HookScript("OnSizeChanged", function()
		if not self.released then self:Layout() end
	end)
end

function NavList:RowHeight()
	return self.opts.rowHeight or ROW_HEIGHT
end

function NavList:OnApply(theme)
	self:Layout()
	-- The first time, the chosen row starts in view.
	if not self.placed then
		self.placed = true
		self:ScrollToValue(true)
	end
end

function NavList:ApplyState()
	self:StyleRows()
end

-- The area as big as the frame, and the content as tall as every row.
function NavList:Layout()
	local frame = self.frame
	self.area:SetSize(frame:GetWidth() or 0, frame:GetHeight() or 0)
	self.area:SetContentHeight(#self.items * self:RowHeight())
	self:Refresh()
end

-- A row frame, made the first time the view needs that many.
function NavList:Row(slot)
	local row = self.rows[slot]
	if row then return row end
	row = CreateFrame("Button", nil, self.area:GetContent())
	row:RegisterForClicks("LeftButtonUp")
	row.fill = row:CreateTexture(nil, "BACKGROUND")
	row.fill:SetAllPoints()
	row.fill:SetColorTexture(1, 1, 1, 1)
	row.wash = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.wash:SetAllPoints()
	row.wash:SetColorTexture(1, 1, 1, 1)
	row.wash:SetVertexColor(1, 1, 1, 0)
	row.marker = row:CreateTexture(nil, "ARTWORK")
	row.marker:SetColorTexture(1, 1, 1, 1)
	row.marker:SetPoint("TOPLEFT")
	row.marker:SetPoint("BOTTOMLEFT")
	row.marker:SetWidth(MARKER)
	row.text = row:CreateFontString(nil, "OVERLAY")
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function() row.hover = true; self:StyleRows() end)
	row:SetScript("OnLeave", function() row.hover = false; self:StyleRows() end)
	row:SetScript("OnClick", function() self:Pick(row.item) end)
	self.rows[slot] = row
	return row
end

-- Puts the items in view on the rows, from the scroll frame's offset (it
-- moves on every step of an eased scroll).
function NavList:Refresh()
	-- The area scrolls once while it is made, before it is ours.
	if self.released or not self.area then return end
	local height = self:RowHeight()
	local offset = self.area.scroll:GetVerticalScroll() or 0
	local view = self.area.scroll:GetHeight() or 0
	local first = math.floor(offset / height) + 1
	local content = self.area:GetContent()
	local used = 0
	for index = first, math.min(#self.items, first + math.ceil(view / height)) do
		used = used + 1
		local item, row = self.items[index], self:Row(used)
		local top = -(index - 1) * height
		row.item = item
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, top)
		row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, top)
		row:SetHeight(height)
		row.text:SetFont(self.context:Font(item.header and "h3" or "body"))
		row.text:SetText(item.text or tostring(item.id))
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", PADDING + (item.depth or 0) * INDENT, 0)
		row.text:SetPoint("RIGHT", row, "RIGHT", -PADDING, 0)
		row:Show()
	end
	for slot = used + 1, #self.rows do
		self.rows[slot].item = nil
		self.rows[slot]:Hide()
	end
	self:StyleRows()
end

function NavList:StyleRows()
	local context, styles = self.context, self.context.theme.nav
	for _, row in ipairs(self.rows) do
		local item = row.item
		if item then
			local selected = not item.header and item.id == self.value
			local style = (item.header and styles.header)
				or (selected and styles.selected)
				or (self.state.disabled and styles.disabled)
				or (row.hover and styles.hover)
				or styles.normal
			row.fill:SetVertexColor(context:ColorRGBA(style.fill))
			row.text:SetTextColor(context:ColorRGBA(style.text))
			row.marker:SetShown(selected)
			row.marker:SetVertexColor(context:ColorRGBA(styles.selected.marker))
			FUI.Highlight.SetWash(context, row.wash, row.hover and not item.header and not self.state.disabled)
		end
	end
end

function NavList:IndexOf(id)
	for index, item in ipairs(self.items) do
		if not item.header and item.id == id then return index end
	end
end

-- Scrolls just enough to show the chosen row.
function NavList:ScrollToValue(instant)
	local index = self:IndexOf(self.value)
	if not index then return end
	local height = self:RowHeight()
	self.area:ScrollIntoView((index - 1) * height, height, instant)
end

-- A row was clicked.
function NavList:Pick(item)
	if not item or item.header or self.state.disabled then return end
	local changed = item.id ~= self.value
	self.value = item.id
	self:StyleRows()
	if changed and self.opts.onSelect then self.opts.onSelect(self, item.id, item) end
end

-- Chooses an item without calling onSelect, and scrolls it into view.
function NavList:Select(id)
	self.value = id
	self:StyleRows()
	self:ScrollToValue()
end

function NavList:GetValue()
	return self.value
end

-- New items; the chosen id stays chosen when it is still there.
function NavList:SetItems(items)
	self.items = items or {}
	self:Layout()
end

function NavList:OnRelease()
	self.area:Release()
	self.opts.onSelect = nil
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

local Widget = FUI.Widget
local Table = Widget:Extend("Table")
local numeric = { number = true, money = true, date = true }
local heights = { compact = 22, normal = 28, comfortable = 36 }

local function Copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for k, v in pairs(value) do result[k] = Copy(v) end
	return result
end

local function Value(c, row)
	if c.value then return c.value(row) end
	return row[c.id]
end

local function Display(c, row)
	local v = Value(c, row)
	if c.format then return tostring(c.format(v, row) or "") end
	return v == nil and "" or tostring(v)
end

local function Matches(c, row, filter)
	local v = Value(c, row)
	if c.predicate then return c.predicate(v, filter, row) end
	if c.type == "boolean" then return v == filter end
	if c.type == "category" then return filter[v] end
	if numeric[c.type] then
		return v ~= nil and (not filter.min or v >= filter.min) and (not filter.max or v <= filter.max)
	end
	local s, q = Display(c, row):lower(), filter.text:lower()
	if filter.mode == "equals" then return s == q end
	if filter.mode == "starts" then return s:sub(1, #q) == q end
	return s:find(q, 1, true)
end

function Table:Matches(row, query)
	for id, filter in pairs(self.prefs.filters) do
		if not Matches(self.byId[id], row, filter) then return false end
	end
	if query == "" then return true end
	for _, c in ipairs(self.columns) do
		if c.searchable ~= false and Display(c, row):lower():find(query, 1, true) then return true end
	end
	return false
end

local function Less(a, b)
	if a == nil then return false end
	if b == nil then return true end
	if type(a) == "boolean" then return not a and b end
	return a < b
end

function Table:Refresh()
	local items, sort = {}, self.prefs.sort
	local query = self.prefs.search:lower()
	self.keys = {}
	for index, row in ipairs(self.rows) do
		local key = row.id
		if self.opts.key then key = self.opts.key(row) end
		assert(key and not self.keys[key], "Table requires unique row keys")
		local item = { type = "data", key = key, data = row, index = index }
		self.keys[key] = item
		if not self.loading and self:Matches(row, query) then
			for i, rule in ipairs(sort) do item[i] = Value(self.byId[rule.id], row) end
			items[#items + 1] = item
		end
	end
	if #sort > 0 then
		table.sort(items, function(a, b)
			for i, rule in ipairs(sort) do
				if a[i] ~= b[i] then
					if rule.desc then return Less(b[i], a[i]) end
					return Less(a[i], b[i])
				end
			end
			return a.index < b.index
		end)
	end
	for i, item in ipairs(items) do item.rank = i end
	self.refreshing = true
	self.list:SetItems(items)
	self.refreshing = nil
	self:Layout()
end

function Table:SetRows(rows)
	self.rows = rows
	self:Refresh()
end

function Table:SetLoading(value)
	self.loading = value
	self:Refresh()
end

function Table:Summary()
	local count = #self.list.items
	local empty = count == 0
	self.message:SetText(self.loading and "Loading..." or #self.rows == 0 and "No data" or "No results")
	self.message:SetShown(empty)
	self.reset:SetShown(empty and not self.loading and #self.rows > 0)
	local footer = self.opts.footer
	if footer then
		self.footer:SetText(type(footer) == "function" and footer(count, self.rows, self) or footer)
	end
end

function Table:RefreshRow(key)
	local item = self.keys[key]
	if item and item.rank then self.list:RefreshItem(item) end
	self:Summary()
end

function Table:GetState()
	return Copy(self.prefs)
end

function Table:Changed()
	if self.opts.onState then self.opts.onState(self, self:GetState()) end
end

function Table:RestoreState(state)
	local p = { widths = {}, hidden = {}, filters = {}, sort = {}, search = state.search or "" }
	for _, c in ipairs(self.columns) do
		local id = c.id
		p.widths[id] = (state.widths or {})[id]
		p.hidden[id] = (state.hidden or {})[id]
		p.filters[id] = Copy((state.filters or {})[id])
	end
	for _, rule in ipairs(state.sort or {}) do
		if self.byId[rule.id] then p.sort[#p.sort + 1] = Copy(rule) end
	end
	self.prefs = p
	if not self:FirstVisible() then p.hidden = {} end
	if self.search then self.search:SetText(p.search) end
	self:CancelEdit()
	self:Refresh()
end

function Table:FirstVisible(except)
	for _, c in ipairs(self.columns) do
		if c.id ~= except and not self.prefs.hidden[c.id] then return c end
	end
end

function Table:SetVisible(id, visible)
	if not visible and not self:FirstVisible(id) then return end
	self.prefs.hidden[id] = not visible
	self:Layout()
	self:Changed()
end

function Table:Sort(id, direction, append)
	local rules, index = self.prefs.sort
	for i, rule in ipairs(rules) do if rule.id == id then index = i end end
	if not direction then
		direction = not index and "asc" or rules[index].desc and "clear" or "desc"
	end
	if not append then
		rules, index = {}, nil
	elseif index then
		table.remove(rules, index)
	end
	if direction ~= "clear" then
		table.insert(rules, index or #rules + 1, { id = id, desc = direction == "desc" })
	end
	self.prefs.sort = rules
	self:Refresh()
	self:Changed()
end

function Table:SetFilter(id, filter)
	self.prefs.filters[id] = Copy(filter)
	self:Refresh()
	self:Changed()
end

function Table:SetSearch(query)
	self.prefs.search = query
	if self.search and self.search:GetText() ~= query then self.search:SetText(query) end
	self:Refresh()
	self:Changed()
end

function Table:ClearFilters()
	self:CancelEdit()
	self.prefs.filters = {}
	self:SetSearch("")
end

function Table:Select(key)
	local mode = self.opts.selection
	if not mode then return end
	local selected = not self.selection[key]
	if mode == "single" then self.selection = {} end
	self.selection[key] = selected or nil
	for _, row in ipairs(self.list.rows) do
		if row.item then row.tint:SetShown(self.selection[row.item.key] == true) else row.boundItem = nil end
	end
	if self.opts.onSelect then self.opts.onSelect(self, Copy(self.selection)) end
end

local function Label(parent)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetWordWrap(false)
	return text
end

local function Paint(ui, text, token)
	text:SetFont(ui:Font("label"))
	text:SetTextColor(ui:ColorRGBA(token))
end

local function Fill(parent, layer)
	local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints()
	return texture
end

local function Place(frame, x, y, w, h)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", x, -y)
	frame:SetSize(math.max(1, w), math.max(1, h))
end

function Table:CreateRow(row)
	row.cells = {}
	row.stripe = Fill(row)
	row.tint = Fill(row)
	FUI.Highlight.RowTexture(row.tint, self.opts.beamEdge)
	if self.opts.rowLines then
		row.line = row:CreateTexture(nil, "ARTWORK")
		row.line:SetPoint("BOTTOMLEFT")
		row.line:SetPoint("BOTTOMRIGHT")
		row.line:SetHeight(1)
		row.line:SetAlpha(0.35)
	end
	for _, col in ipairs(self.columns) do
		local c = col
		local cell = CreateFrame("Frame", nil, row)
		row.cells[c.id] = cell
		if c.create then
			cell.widget = c.create(cell, self.context)
		elseif c.type == "icon" then
			cell.widget = self.context:Icon(cell, { size = 20 })
			cell.widget:SetPoint("CENTER")
		else
			cell.text = Label(cell)
			cell.text:SetPoint("LEFT", 6, 0)
			cell.text:SetJustifyH(c.align or (numeric[c.type] and "RIGHT" or "LEFT"))
		end
	end
end

function Table:Bind(row, item)
	-- SetItems can change the scrollbar. Layout binds once the width settles.
	if self.refreshing then return end
	local ui = self.context
	if row.layout ~= self.layout then
		row.layout = self.layout
		row.stripe:SetColorTexture(ui:ColorRGBA("text"))
		row.stripe:SetAlpha(0.045)
		FUI.Highlight.RowColor(ui, row.tint, "selected", self.opts.beamEdge)
		if row.line then row.line:SetColorTexture(ui:ColorRGBA("tableSeparator")) end
		for _, c in ipairs(self.columns) do
			local cell = row.cells[c.id]
			local pos = self.layout[c.id]
			cell:SetShown(pos ~= nil)
			if pos then
				Place(cell, pos.x, 0, pos.w, self.rowHeight)
				if cell.text then
					cell.text:SetWidth(math.max(1, pos.w - 12))
					Paint(ui, cell.text, "text")
				end
			end
		end
	end
	row.stripe:SetShown(self.opts.stripes == true and item.rank % 2 == 0)
	row.tint:SetShown(self.selection[item.key] == true)
	for _, pos in ipairs(self.layout) do
		local c = pos.column
		local cell = row.cells[c.id]
		if c.bind then
			c.bind(cell, Value(c, item.data), item.data, self)
		elseif cell.text then
			cell.full = Display(c, item.data)
			cell.text:SetText(cell.full)
		else
			cell.widget:SetTexture(Value(c, item.data))
		end
	end
end

-- Adjust flexible columns in order. A drag starts with the nearest neighbour.
local function Absorb(layout, first, delta, unsized)
	for i = first, #layout do
		local p = layout[i]
		if not p.fixed and (not unsized or not p.saved) then
			local width = math.max(p.min, math.min(p.max, p.w + delta))
			delta = delta - (width - p.w)
			p.w = width
			if delta == 0 then break end
		end
	end
	return delta
end

function Table:Measure(width, widths)
	widths = widths or self.prefs.widths
	local layout, total = {}, 0
	for _, c in ipairs(self.columns) do
		if not self.prefs.hidden[c.id] then
			local saved = widths[c.id]
			local p = { column = c, fixed = c.fixed, saved = saved, index = #layout + 1 }
			p.min, p.max = c.min or 48, c.max or math.huge
			p.w = c.fixed and c.width or math.max(p.min, math.min(p.max, saved or c.width or 120))
			total = total + p.w
			layout[p.index], layout[c.id] = p, p
		end
	end
	-- Distribute spare space across columns without explicit widths.
	local flexible = {}
	for _, p in ipairs(layout) do
		if not p.saved and not p.column.width then flexible[#flexible + 1] = p end
	end
	for i, p in ipairs(flexible) do
		local share = (width - total) / (#flexible - i + 1)
		local size = math.max(p.min, math.min(p.max, p.w + share))
		total = total + size - p.w
		p.w = size
	end
	local rest = Absorb(layout, 1, width - total, true)
	Absorb(layout, 1, rest)
	local x = 0
	for _, p in ipairs(layout) do
		p.x = x
		x = x + p.w
	end
	return layout
end

local function Limits(layout, p, first)
	local grow, shrink = 0, 0
	for i = first or p.index + 1, #layout do
		local nextPos = layout[i]
		if not nextPos.fixed then
			grow = grow + nextPos.max - nextPos.w
			shrink = shrink + nextPos.w - nextPos.min
		end
	end
	return math.max(p.min, p.w - grow), math.min(p.max, p.w + shrink)
end

function Table:Resize(id, width)
	local layout, p = self.layout, self.layout[id]
	if not p or p.fixed or p.column.resize == false then return end
	local neighbour = p.index + 1
	-- Reset and auto-fit can also target the final column.
	if p.index == #layout then
		local reverse = {}
		for i = #layout - 1, 1, -1 do reverse[#reverse + 1] = layout[i] end
		layout, neighbour = reverse, 1
	end
	local low, high = Limits(layout, p, neighbour)
	width = math.max(low, math.min(high, width))
	Absorb(layout, neighbour, p.w - width)
	p.w = width
	for _, pos in ipairs(self.layout) do
		if not pos.fixed then self.prefs.widths[pos.column.id] = pos.w end
	end
	self:Layout()
	self:Changed()
end

function Table:AutoFit(id)
	local c = self.byId[id]
	local measure = self.measure
	measure:SetText(c.label or id)
	local width = Widget.TextWidth(measure) + 40 + (c.icon and 24 or 0)
	for _, item in ipairs(self.list.items) do
		measure:SetText(Display(c, item.data))
		width = math.max(width, Widget.TextWidth(measure) + 12)
	end
	measure:SetText("")
	self:Resize(id, math.ceil(width))
end

function Table:Drag(rail, id)
	local p = self.layout[id]
	if not p or p.fixed or p.column.resize == false then return end
	local low, high = Limits(self.layout, p)
	local start = GetCursorPosition()
	local scale = self.frame:GetEffectiveScale()
	self.drag = rail
	rail:SetScript("OnUpdate", function()
		local delta = (GetCursorPosition() - start) / scale
		rail.target = math.max(low, math.min(high, p.w + delta))
		Place(self.guide, self.pad + p.x + rail.target, self.top, 2, self.span)
		self.guide:Show()
	end)
end

function Table:StopDrag(commit)
	local rail = self.drag
	if not rail then return end
	self.drag = nil
	rail:SetScript("OnUpdate", nil)
	self.guide:Hide()
	local width = rail.target
	rail.target = nil
	if commit and width then self:Resize(rail.id, width) end
end

function Table:CreateHeader(c)
	local id = c.id
	local header = CreateFrame("Button", nil, self.frame)
	self.headers[id] = header
	header.label = Label(header)
	header.label:SetPoint("LEFT", c.icon and 30 or 6, 0)
	header.label:SetJustifyH("LEFT")
	Paint(self.context, header.label, "heading")
	header.label:SetText(c.label or id)
	if c.icon then
		header.icon = self.context:Icon(header, { texture = c.icon, size = 20 })
		header.icon:SetPoint("LEFT", 5, 0)
	end
	local menu = CreateFrame("Button", nil, header)
	header.menu = menu
	menu:SetPoint("RIGHT", -4, 0)
	menu:SetSize(28, 24)
	menu.glyph = menu:CreateTexture(nil, "ARTWORK")
	menu.glyph:SetSize(18, 18)
	menu.filter = menu:CreateTexture(nil, "ARTWORK")
	menu.filter:SetSize(15, 15)
	menu.filter:SetPoint("RIGHT")
	FUI.Pieces.SetSymbol(menu.filter, "list_filter", "plain")
	menu.rank = Label(menu)
	menu.rank:SetPoint("RIGHT", menu.glyph, "LEFT", 2, 0)
	local function Open() self:Menu(c, header) end
	for _, button in ipairs({ header, menu }) do
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnEnter", function() menu.glyph:Show() end)
		button:SetScript("OnLeave", function() menu.glyph:SetShown(header.sorted) end)
	end
	menu:SetScript("OnClick", Open)
	header:SetScript("OnClick", function(_, button)
		if button == "RightButton" then Open() else self:Sort(id, nil, IsShiftKeyDown()) end
	end)

	local rail = CreateFrame("Button", nil, self.frame)
	header.rail, rail.id = rail, id
	rail:SetFrameLevel(self.frame:GetFrameLevel() + 15)
	--[[
	The column line: rails with an inner shadow on the table's frame. In a
	box, one runs over the header and one down the body, each teed into the
	lines it meets, so the header's rail crosses it. PlaceColumnLine places
	them; the button only takes the mouse.
	]]
	rail.lines = {}
	for index = 1, (self.box and self.opts.header ~= false) and 2 or 1 do
		rail.lines[index] = self.context:Rail(self.frame, {
			axis = "v", shadow = "inner", ends = self.box and "tee" or "none",
			from = { self.frame, "TOPLEFT" }, to = { self.frame, "TOPLEFT" },
		})
	end
	rail:SetScript("OnEnter", function() self:LightColumnLine(rail, true) end)
	rail:SetScript("OnLeave", function() self:LightColumnLine(rail, false) end)
	rail:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then self:Drag(rail, id) end
	end)
	rail:SetScript("OnMouseUp", function() self:StopDrag(true) end)
	rail:SetScript("OnDoubleClick", function()
		self:StopDrag(false)
		self:AutoFit(id)
	end)
end

function Table:Headers()
	for id, h in pairs(self.headers) do
		local p = self.layout[id]
		h:SetShown(p ~= nil and self.opts.header ~= false)
		h.rail:SetShown(p ~= nil and p.index < #self.layout)
		if p then
			local c, menu = p.column, h.menu
			local filtered = self.prefs.filters[id] ~= nil
			local symbol, rank
			for i, rule in ipairs(self.prefs.sort) do
				if rule.id == id then
					symbol = rule.desc and "keyboard_arrow_down" or "keyboard_arrow_up"
					if #self.prefs.sort > 1 then rank = i end
				end
			end
			h.sorted = symbol ~= nil
			local width = 22 + (filtered and 14 or 0) + (rank and 8 or 0)
			menu:SetWidth(width)
			menu.glyph:ClearAllPoints()
			menu.glyph:SetPoint("RIGHT", filtered and -14 or 0, 0)
			FUI.Pieces.SetSymbol(menu.glyph, symbol or "more_vert", "plain")
			menu.glyph:SetVertexColor(self.context:ColorRGBA(symbol and "accent" or "heading"))
			menu.glyph:SetShown(h.sorted)
			menu.filter:SetVertexColor(self.context:ColorRGBA("accent"))
			menu.filter:SetShown(filtered)
			Paint(self.context, menu.rank, "accent")
			menu.rank:SetText(rank and tostring(rank) or "")
			Paint(self.context, h.label, "heading")
			h.label:SetWidth(math.max(1, p.w - width - (c.icon and 34 or 10)))
			Place(h, self.pad + p.x, self.top, p.w, 28)
			local rail = h.rail
			local low, high = Limits(self.layout, p)
			rail:EnableMouse(not p.fixed and c.resize ~= false and low < high)
			Place(rail, self.pad + p.x + p.w - 4, self.top, 8, self.span)
			self:PlaceColumnLine(rail, self.pad + p.x + p.w)
		end
		self:LightColumnLine(h.rail, false)
	end
end

--[[
A column line's rails, their line at x. A tee's base is the third texel of
its cell from a line above (the top wall, the rail under the search or the
header's rail) and the twelfth into a line below (the header's rail, the
footer's rail or the bottom wall): the rail starts 3 texels above the first
and ends 2 below the second. Without a box the line runs from the header's
top to the list's bottom.
]]
function Table:PlaceColumnLine(rail, x)
	local stops, lines = self.lineStops, rail.lines
	local _, texel = lines[1]:GetMetrics()
	local left = x - 3 * texel
	local function Span(line, top, bottom)
		line.opts.from[3], line.opts.from[4] = left, -top
		line.opts.to[3], line.opts.to[4] = left, -bottom
		line:Apply()
	end
	if not self.box then
		Span(lines[1], stops.top, stops.bottom)
	elseif lines[2] then
		Span(lines[1], stops.top - 3 * texel, stops.header + 2 * texel)
		Span(lines[2], stops.header - 3 * texel, stops.bottom + 2 * texel)
	else
		Span(lines[1], stops.top - 3 * texel, stops.bottom + 2 * texel)
	end
end

-- Shows a column's line (columnLines = false: only while hovered), in the
-- hover colour while hovered.
function Table:LightColumnLine(rail, hovered)
	local shown = rail:IsShown() and (hovered or self.opts.columnLines ~= false)
	for _, line in ipairs(rail.lines) do
		if shown ~= not line.hidden then line:SetShown(shown) end
		line:SetColor(hovered and "borderHover" or "border")
	end
end

-- A horizontal rail draws its line on the fourth texel. Keep the line
-- outside the scroll viewport and tee both ends into the box walls.
local function RailAt(rail, offset)
	if not rail or rail.opts.from[4] == -offset then return end
	rail.opts.from[4], rail.opts.to[4] = -offset, -offset
	rail:Apply()
end

function Table:Layout()
	self:StopDrag(false)
	local texel = self.box and select(2, self.box:GetMetrics()) or 0
	local pad, trail = 4 * texel, 2 * texel
	local w = math.max(1, self.frame:GetWidth() - pad - trail)
	self.pad, self.top = pad, pad
	if self.search then
		local height = self.clear:ControlHeight()
		local width = self.clear:GetWidth()
		Place(self.search.frame, pad, pad, math.max(1, w - width - (self.box and texel or 4)), height)
		Place(self.clear.frame, pad + w - width, pad, width, height)
		self.top = pad + height + (self.box and texel or 6)
		RailAt(self.searchRail, self.top - 4 * texel)
		if self.clearRail then
			-- The tee bases meet the top wall and the rail below the search.
			local anchors = self.clearRail.opts
			anchors.from[3], anchors.from[4] = -pad, pad
			anchors.to[3], anchors.to[4] = -pad, -trail
			self.clearRail:Apply()
		end
	end
	local y = self.top + (self.opts.header == false and 0 or 28 + texel)
	local height = math.max(1, self.frame:GetHeight() - trail - y - (self.opts.footer and 26 + texel or 0))
	RailAt(self.topRail, y - 4 * texel)
	RailAt(self.bottomRail, y + height - 3 * texel)
	self.span = y + height - self.top
	-- The lines a column line meets: the top wall or the rail under the search,
	-- the header's rail, and the footer's rail or the bottom wall.
	self.lineStops = { top = self.top - texel, header = y - texel, bottom = y + height }
	Place(self.list.frame, pad, y, w, height)
	self.layout = self:Measure(self.list.area:GetContent():GetWidth())
	self:Headers()
	for _, row in ipairs(self.list.rows) do
		if row.item then self:Bind(row, row.item) else row.boundItem = nil end
	end
	Place(self.message, pad, y + height / 2 - 22, w, 20)
	Place(self.reset.frame, pad + w / 2 - 55, y + height / 2, 110, 26)
	Place(self.footer, pad, y + height + texel, w, 26)
	self:Summary()
end

function Table:CancelEdit()
	self.pending = nil
	self.frame:SetScript("OnUpdate", nil)
	self.editor:Hide()
end

function Table:Delay(callback)
	if self.pending and self.pending ~= callback then self.pending() end
	self.pending = callback
	local wait = 0.2
	self.frame:SetScript("OnUpdate", function(frame, elapsed)
		wait = wait - elapsed
		if wait <= 0 then
			frame:SetScript("OnUpdate", nil)
			self.pending = nil
			callback()
		end
	end)
end

function Table:Edit(c, mode)
	local editor, filter = self.editor, self.prefs.filters[c.id]
	editor.first.placeholder:SetText(c.type == "date" and "After" or numeric[c.type] and "Minimum" or "Value")
	editor.second.placeholder:SetText(c.type == "date" and "Before" or "Maximum")
	local range = numeric[c.type]
	editor:ClearAllPoints()
	editor:SetPoint("TOPLEFT", self.headers[c.id], "BOTTOMLEFT")
	editor:SetHeight(range and 110 or 76)
	editor.title:SetText((c.label or c.id) .. " / " .. mode)
	editor.second:SetShown(range == true)
	editor.first:SetText(range and tostring(filter and filter.min or "") or
		(c.predicate and tostring(filter or "") or filter and filter.text or ""))
	editor.second:SetText(range and tostring(filter and filter.max or "") or "")
	editor:Show()
	editor.first:SetFocus()
	editor.apply = function()
		local text = editor.first:GetText()
		local value
		if range then
			local min, max = tonumber(text), tonumber(editor.second:GetText())
			if min or max then value = { min = min, max = max } end
		elseif text ~= "" then
			value = c.predicate and text or { text = text, mode = mode }
		end
		self:SetFilter(c.id, value)
	end
end

function Table:Choices(c)
	local choices, id = {}, c.id
	local filter = self.prefs.filters[id]
	local function Add(text, action, checked)
		choices[#choices + 1] = { text = text, onClick = action, checked = checked }
	end
	Add("All", function() self:SetFilter(id, nil) end, function() return self.prefs.filters[id] == nil end)
	if c.type == "boolean" then
		Add("Yes", function() self:SetFilter(id, true) end, filter == true)
		Add("No", function() self:SetFilter(id, false) end, filter == false)
	elseif c.type == "category" then
		local seen = {}
		for _, row in ipairs(self.rows) do
			local v = Value(c, row)
			if v ~= nil and not seen[v] then
				seen[v] = true
				Add(tostring(v), function()
					local set = Copy(self.prefs.filters[id] or {})
					set[v] = not set[v] or nil
					self:SetFilter(id, next(set) and set or nil)
				end, function() return (self.prefs.filters[id] or {})[v] end)
				choices[#choices].keepOpen = true
			end
		end
	elseif numeric[c.type] then
		local title = c.type == "date" and "After / before" or "Min / max"
		Add(title, function() self:Edit(c, title) end)
	elseif c.predicate then
		Add("Value", function() self:Edit(c, "value") end)
	else
		for _, mode in ipairs({ "contains", "equals", "starts" }) do
			Add(mode == "starts" and "Starts with" or mode, function() self:Edit(c, mode) end)
		end
	end
	return choices
end

function Table:Menu(c, anchor)
	if self.pending then self.pending() end
	self:CancelEdit()
	local columns, id = {}, c.id
	for _, column in ipairs(self.columns) do
		local key = column.id
		columns[#columns + 1] = {
			text = column.label ~= "" and column.label or key, checked = not self.prefs.hidden[key],
			disabled = not self:FirstVisible(key),
			onClick = function() self:SetVisible(key, self.prefs.hidden[key] == true) end,
		}
	end
	self.context:OpenMenu({
		{ text = "Ascending", onClick = function() self:Sort(id, "asc") end },
		{ text = "Descending", onClick = function() self:Sort(id, "desc") end },
		{ text = "Clear sort", onClick = function() self:Sort(id, "clear", true) end },
		{ text = "Filter", submenu = self:Choices(c) },
		{ text = "Clear all filters", onClick = function() self:ClearFilters() end },
		{ text = "Hide column", disabled = not self:FirstVisible(id), onClick = function() self:SetVisible(id, false) end },
		{ text = "Columns", submenu = columns },
		{ text = "Reset width", disabled = c.fixed or c.resize == false, onClick = function()
			local defaults = self:Measure(self.list.area:GetContent():GetWidth(), {})
			self:Resize(id, defaults[id].w)
		end },
		{ text = "Reset layout", onClick = function() self:RestoreState({}) self:Changed() end },
	}, { anchor = anchor })
end

function Table:CreateEditor()
	local ui = self.context
	local editor = CreateFrame("Frame", nil, self.frame)
	self.editor = editor
	editor:SetWidth(210)
	editor:SetFrameStrata("FULLSCREEN_DIALOG")
	editor:SetFrameLevel(self.frame:GetFrameLevel() + 40)
	editor:SetClampedToScreen(true)
	editor:EnableMouse(true)
	editor.box = ui:Box(editor, { fill = "panel" })
	editor.title = Label(editor)
	editor.title:SetPoint("TOPLEFT", 12, -10)
	local function Field(y)
		local input = ui:Input(editor, {
			width = 186, height = 30,
			onChange = function(_, _, user)
				if user then self:Delay(editor.apply) end
			end,
			onSubmit = function() self:CancelEdit() editor.apply() end,
			onEscape = function() self:CancelEdit() return false end,
		})
		input:SetPoint("TOPLEFT", 12, -y)
		return input
	end
	editor.first, editor.second = Field(30), Field(64)
	editor.close = ui:CornerClose(editor, { target = editor })
	editor:Hide()
end

-- Rows light hover and selection from their bottom edge, brightest in the
-- middle like a centred header halo; beamEdge = false keeps the flat wash.
local BEAM_EDGE = "bottom"

function Table:OnCreate(parent, opts)
	if opts.beamEdge == nil then opts.beamEdge = BEAM_EDGE end
	local ui = self.context
	self.frame = CreateFrame("Frame", nil, parent)
	self.frame:SetSize(opts.width or 480, opts.height or 300)
	self.columns, self.byId, self.headers = opts.columns, {}, {}
	self.rows, self.selection, self.layout = opts.rows or {}, {}, {}
	self.rowHeight = heights[opts.density or "normal"]
	self.loading = opts.loading
	if opts.bordered then self.box = ui:Box(self.frame, { corners = opts.corners, fill = "panel" }) end
	self.message, self.footer, self.measure = Label(self.frame), Label(self.frame), Label(self.frame)
	self.footer:SetJustifyH("LEFT")
	self.reset = ui:Button(self.frame, { text = "Clear filters", size = "sm", onClick = function() self:ClearFilters() end })
	if opts.search then
		local function Search() self:SetSearch(self.search:GetText()) end
		local function Changed(_, text, user)
			-- SearchBox also clears through Escape and its clear icon.
			if self.prefs and (user or text ~= self.prefs.search) then self:Delay(Search) end
		end
		if self.box then
			self.search = ui:SearchBox(self.frame, { bare = true, onChange = Changed })
		else
			self.search = ui:Input(self.frame, { placeholder = "Search", onChange = Changed })
		end
		self.clear = ui:Button(self.frame, {
			width = 108, text = "Clear filters", symbol = "close", finish = "plain",
			variant = self.box and "tertiary" or "secondary",
			inset = not self.box, shine = not self.box,
			onClick = function() self:ClearFilters() end,
		})
	end
	self:CreateEditor()
	for _, c in ipairs(self.columns) do
		assert(type(c.id) == "string" and not self.byId[c.id], "Table requires unique column IDs")
		self.byId[c.id] = c
		self:CreateHeader(c)
	end
	self.guide = self.frame:CreateTexture(nil, "OVERLAY")
	self.guide:Hide()
	self.list = ui:VirtualList(self.frame, {
		height = 1,
		beamEdge = opts.beamEdge,
		rowTypes = { data = {
			height = self.rowHeight, highlight = opts.hover ~= false,
			create = function(row) self:CreateRow(row) end,
			bind = function(row, item) self:Bind(row, item) end,
		} },
		onClick = function(_, item, row)
			self:Select(item.key)
			if opts.onClick then opts.onClick(self, item.data, row) end
		end,
		onRightClick = function(_, item, row)
			if opts.onRightClick then opts.onRightClick(self, item.data, row) end
		end,
		onDoubleClick = opts.onDoubleClick and function(_, item, row) opts.onDoubleClick(self, item.data, row) end,
		onEnter = function(_, _, row)
			local clipped = {}
			for _, p in ipairs(self.layout) do
				local cell = row.cells[p.column.id]
				if cell.text and Widget.TextWidth(cell.text) > p.w - 12 then clipped[#clipped + 1] = cell.full end
			end
			if #clipped > 0 then Widget.ShowTooltip(row, table.concat(clipped, "\n")) end
		end,
		onLeave = function(_, _, row) if GameTooltip:IsOwned(row) then GameTooltip:Hide() end end,
	})
	if self.box then
		local function Rail()
			return ui:Rail(self.frame, {
				axis = "h", ends = "tee", shadow = "inner",
				from = { self.frame, "TOPLEFT" }, to = { self.frame, "TOPRIGHT" },
			})
		end
		if self.search then
			self.searchRail = Rail()
			self.clearRail = ui:Rail(self.frame, {
				axis = "v", ends = "tee", shadow = "inner",
				from = { self.clear.frame, "TOPLEFT" }, to = { self.clear.frame, "BOTTOMLEFT" },
			})
		end
		if opts.header ~= false then self.topRail = Rail() end
		if opts.footer then self.bottomRail = Rail() end
	end
	Paint(ui, self.message, "text")
	Paint(ui, self.footer, "textMuted")
	self:RestoreState(opts.state or {})
	self.frame:SetScript("OnSizeChanged", function() if not self.released then self:Layout() end end)
	self.frame:SetScript("OnHide", function() self:StopDrag(false) end)
end

function Table:OnApply()
	Paint(self.context, self.editor.title, "heading")
	Paint(self.context, self.footer, "textMuted")
	Paint(self.context, self.message, "text")
	Paint(self.context, self.measure, "text")
	self.guide:SetColorTexture(self.context:ColorRGBA("accent"))
	self:Layout()
end

function Table:OnRelease()
	self:StopDrag(false)
	self:CancelEdit()
	for _, row in ipairs(self.list.rows) do
		for _, cell in pairs(row.cells) do
			if cell.widget and cell.widget.Release then cell.widget:Release() end
		end
	end
	for _, h in pairs(self.headers) do
		if h.icon then h.icon:Release() end
		for _, line in ipairs(h.rail.lines) do line:Release() end
	end
	for _, widget in ipairs({ self.list, self.reset, self.editor.first, self.editor.second,
		self.editor.close, self.editor.box, self.search, self.clear }) do widget:Release() end
	if self.clearRail then self.clearRail:Release() end
	if self.searchRail then self.searchRail:Release() end
	if self.topRail then self.topRail:Release() end
	if self.bottomRail then self.bottomRail:Release() end
	if self.box then self.box:Release() end
end

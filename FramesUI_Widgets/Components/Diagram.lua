local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A canvas of boxes joined by elbow lines, that pans and zooms: a quest
chain, a talent tree, a recipe's parts.

	local diagram = UI:Diagram(parent, {
		width = 400, height = 300,
		minZoom = 0.4, maxZoom = 1.5,          -- the zoom's bounds (1 is the layout's own size)
		padding = 24,                          -- room around the nodes, in canvas units
		selected = 2,                          -- the chosen node's id (the accent line and glow)
		box = true,                            -- false: no box on the nodes, the caller draws them
		lineSize = 12,                         -- the links' nominal border size (theme.border.size)
		onNodeClick = function(diagram, node, frame, mouseButton) end,
		onNodeEnter = function(diagram, node, frame) end,
		onNodeLeave = function(diagram, node, frame) end,
		onZoom = function(diagram, zoom) end,
	})
	diagram:SetGraph({
		nodes = { { id = 1, x = 0, y = 0, width = 120, height = 32, text = "One" }, ... },
		links = { { from = 1, to = 2 }, { from = 1, to = 3, color = "accent" } },
	}, {
		create = function(frame, diagram) end,      -- once per pooled node frame
		bind = function(frame, node, diagram) end,  -- shows a node on its frame
	}, { focus = 2 })                               -- fit the pane, then centre node 2
	diagram:SetZoom(1); diagram:GetZoom(); diagram:CenterOn(2); diagram:Fit()
	diagram:ScrollTo(x, y); diagram:GetScroll(); diagram:GetNodeFrame(2); diagram:Rebind()
	diagram:SetSelected(2); diagram:GetSelected()

The caller lays the nodes out: x, y, width and height are canvas units
(y grows downwards), times opts.unit (1) when the layout is in cells. A
node frame is a Button the diagram makes, sizes and places; renderNode's
create adds to it once, and bind (or renderNode itself, when it is a
function) shows a node on it. Frames are pooled and reused by every
SetGraph. Extra fields on a node are the caller's. Without renderNode the
diagram shows node.text in the middle of the node (frame.text).

Nodes: each node frame has a box (frame.box: the tooltip border, as a
Panel's) in theme.diagram.node's look: normal, hover under the mouse, and
selected (the accent line and glow) for the node SetSelected chose and
for nodes with selected = true (the quest the chain is about). box = false
leaves the box out, for callers that draw their own.

Links are drawn as elbows from a parent's bottom middle to each child's
top middle: down to halfway between the parent and its highest child,
across, and down into the child. Every child of a parent turns at the same
height, so siblings share one bar. They are the border's own line (one
texel, as thick as a box's line) with the shadow tier theme.diagram.shadow
on both sides, as wide on each side. Turns and branches are pieces of
their own (turn.*, branch.*), so a corner or a junction has the same
shadow as the straight lines; a link leaves its parent's box and enters
its child's in a tee on the box's line. Lay nodes out at least two border
cells apart (about 20 units at zoom 1) so a bar fits between them. A
link's color (a token) draws over plain links (theme.diagram.line).
Lines sit on a frame above the nodes' shadows and their shadows under
the nodes.

The mouse wheel scrolls up and down, Shift+wheel left and right, and
Ctrl+wheel zooms around the cursor. Dragging the background or a node pans;
a click that moved the view is no click. SetGraph fits the whole graph into
the pane (fit = false keeps the zoom), never past zoom 1 nor below
minZoom, and focus centres a node after. The view stays on the graph: a
graph smaller than the pane sits in its middle.

The canvas is scaled, so a node's content zooms with it. Boxes and lines
land on whole pixels: once a zoom settles, the nodes are placed on whole
pixels again and every box and link measures again (Box:Apply). That
costs about 125 client calls per node (7600 for 60 nodes), once per
SetZoom, and once per run of Ctrl+wheel steps: the wheel waits until it
has rested 0.15 seconds. A pan step costs 3. The diagram clips its canvas and draws no border: put a Box on a
frame around it, as with a ScrollArea. Pans and zooms from code ease where
motion is on; wheel and drag steps are instant. Colours: theme.diagram.
]]
local Motion = FUI.Motion
local Pieces = FUI.Pieces
local Pixel = FUI.Pixel

local Diagram = FUI.Widget:Extend("Diagram")

local WIDTH, HEIGHT, PADDING, MIN_ZOOM, MAX_ZOOM, ZOOM_STEP, WHEEL = 400, 300, 24, 0.4, 1.5, 1.15, 40
-- How far the cursor moves before a press is a drag, in screen units.
local DRAG_THRESHOLD = 4
-- How long the wheel rests before nodes and links measure for its zoom.
local WHEEL_SETTLE = 0.15
-- The lines' frame sits over the node frames (their fills and shadows),
-- under the overlays their boxes' lines draw on (10 levels up).
local LINE_LEVELS = 2
-- A line's middle from its cell's top or left edge, in texels: texel 3 of
-- the art's 16, less the one texel cropped.
local LINE_AT = 2.5
-- A branch or turn by the directions its arms leave in.
local JUNCTIONS = {
	ne = "turn.ne", nw = "turn.nw", es = "turn.se", sw = "turn.sw",
	new = "branch.new", esw = "branch.esw", nes = "branch.nes", nsw = "branch.nsw", nesw = "branch.nesw",
}

-- Shows node.text, when the caller gives no renderNode.
local LABEL = {
	create = function(frame, diagram)
		frame.text = frame:CreateFontString(nil, "OVERLAY")
		frame.text:SetPoint("LEFT", 8, 0)
		frame.text:SetPoint("RIGHT", -8, 0)
		frame.text:SetWordWrap(false)
	end,
	bind = function(frame, node, diagram)
		frame.text:SetFont(diagram.context:Font("label"))
		frame.text:SetTextColor(diagram.context:ColorRGBA("text"))
		frame.text:SetText(node.text or "")
	end,
}

function Diagram:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame:SetSize(opts.width or WIDTH, opts.height or HEIGHT)
	frame:SetClipsChildren(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	self.fill = frame:CreateTexture(nil, "BACKGROUND")
	self.fill:SetAllPoints()
	self.fill:SetColorTexture(1, 1, 1, 1)
	local canvas = CreateFrame("Frame", nil, frame)
	self.canvas = canvas
	canvas:SetSize(1, 1)
	canvas:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	self.lines = CreateFrame("Frame", nil, canvas)
	self.lines:SetAllPoints(canvas)
	self.lines:SetFrameLevel(canvas:GetFrameLevel() + LINE_LEVELS)
	self.view = { x = 0, y = 0, zoom = opts.zoom or 1 }
	self.shown = { x = 0, y = 0, zoom = 1 }
	self.write = function(v) self:WriteView(v.x, v.y, v.zoom) end
	self.contentWidth, self.contentHeight = 0, 0
	self.selected = opts.selected
	self.render = LABEL
	self.frames, self.free, self.byId = {}, {}, {}
	-- Pools of link textures: lines (and their colours) on the lines frame,
	-- shadows on the canvas, and how many of each are in use.
	self.strokes, self.shades, self.usedStrokes, self.usedShades = {}, {}, 0, 0
	frame:SetScript("OnMouseWheel", function(_, delta) self:Wheel(delta) end)
	frame:SetScript("OnMouseDown", function(_, mouseButton) self:Press(mouseButton) end)
	frame:SetScript("OnMouseUp", function() self:StopPan() end)
	frame:HookScript("OnSizeChanged", function()
		if not self.released then self:Go(self.view.x, self.view.y, self.view.zoom, true) end
	end)
end

function Diagram:OnApply(theme)
	if self.graph then self:Restyle(true) end
end

function Diagram:ApplyState()
	local styles = self.context.theme.diagram
	self.fill:SetVertexColor(self.context:ColorRGBA(self.opts.fill or styles.fill))
	self:ColorLines()
	for _, frame in pairs(self.byId) do self:StyleNode(frame) end
end

function Diagram:Unit()
	return self.opts.unit or 1
end

function Diagram:Padding()
	return self.opts.padding or PADDING
end

function Diagram:ZoomBounds()
	return self.opts.minZoom or MIN_ZOOM, self.opts.maxZoom or MAX_ZOOM
end

--[[
Shows a graph: { nodes = { { id, x, y, width, height, ... } },
links = { { from, to, color } } }. renderNode: { create, bind } or a bind
function; nil keeps the last one (node.text at first). opts.fit (true):
fit the pane; opts.focus: a node id to centre.
]]
function Diagram:SetGraph(graph, renderNode, opts)
	opts = opts or {}
	self.graph = graph or { nodes = {}, links = {} }
	if renderNode then self.render = renderNode end
	self:Draw()
	if opts.fit ~= false then self:Fit(true) end
	if opts.focus ~= nil then self:CenterOn(opts.focus, true) end
	if opts.fit == false and opts.focus == nil then self:Go(self.view.x, self.view.y, self.view.zoom, true) end
end

function Diagram:GetGraph()
	return self.graph
end

-- Places the nodes and the canvas, binds the frames, draws the links.
function Diagram:Draw()
	local graph, unit, padding = self.graph, self:Unit(), self:Padding()
	local minX, minY, maxX, maxY
	for _, node in ipairs(graph.nodes or {}) do
		local x, y = node.x * unit, node.y * unit
		local right, bottom = x + node.width * unit, y + node.height * unit
		minX, minY = math.min(minX or x, x), math.min(minY or y, y)
		maxX, maxY = math.max(maxX or right, right), math.max(maxY or bottom, bottom)
	end
	minX, minY, maxX, maxY = minX or 0, minY or 0, maxX or 0, maxY or 0
	-- id -> { x, y, width, height } on the canvas, as laid out.
	self.layout = {}
	self.contentWidth = maxX - minX + 2 * padding
	self.contentHeight = maxY - minY + 2 * padding
	self.canvas:SetSize(math.max(1, self.contentWidth), math.max(1, self.contentHeight))
	for _, frame in pairs(self.byId) do self:FreeFrame(frame) end
	self.byId = {}
	for _, node in ipairs(graph.nodes or {}) do
		self.layout[node.id] = {
			x = node.x * unit - minX + padding, y = node.y * unit - minY + padding,
			width = node.width * unit, height = node.height * unit,
		}
		local frame = self:TakeFrame()
		frame.node = node
		self.byId[node.id] = frame
		-- Sized before bind, which may lay out by it; Restyle puts it on pixels.
		frame:SetSize(node.width * unit, node.height * unit)
		self:Bind(frame, node)
		frame:Show()
	end
	self:Restyle(true)
end

--[[
Puts nodes and links on whole pixels at the canvas's scale: places and
sizes the node frames, measures their boxes again and draws the links.
Without force, only when the canvas's pixel changed (a new zoom).
]]
function Diagram:Restyle(force)
	if not self.graph then return end
	local pixel = Pixel.Unit(self.canvas)
	if not force and pixel == self.pixel then return end
	self.pixel = pixel
	local function Snap(value) return math.floor(value / pixel + 0.5) * pixel end
	-- id -> { x, y, width, height }: the layout on whole pixels.
	self.places = {}
	for id, laid in pairs(self.layout or {}) do
		local x, y = Snap(laid.x), Snap(laid.y)
		local place = { x = x, y = y, width = Snap(laid.x + laid.width) - x, height = Snap(laid.y + laid.height) - y }
		self.places[id] = place
		local frame = self.byId[id]
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", place.x, -place.y)
		frame:SetSize(place.width, place.height)
		if frame.box then frame.box:Apply() end
		self:StyleNode(frame)
	end
	self:DrawLinks()
end

function Diagram:Bind(frame, node)
	local render = self.render
	local bind = type(render) == "function" and render or (render and render.bind)
	if bind then bind(frame, node, self) end
end

function Diagram:TakeFrame()
	local frame = table.remove(self.free)
	if frame then return frame end
	frame = CreateFrame("Button", nil, self.canvas)
	frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	if self.opts.box ~= false then
		local styles = self.context.theme.diagram.node
		frame.box = self.context:Box(frame, { fill = styles.normal.fill, shadow = styles.shadow, shine = true })
	end
	frame:SetScript("OnClick", function(_, mouseButton)
		if self.panned or not frame.node then return end
		if self.opts.onNodeClick then self.opts.onNodeClick(self, frame.node, frame, mouseButton) end
	end)
	frame:SetScript("OnEnter", function()
		frame.hover = true
		self:StyleNode(frame)
		if frame.node and self.opts.onNodeEnter then self.opts.onNodeEnter(self, frame.node, frame) end
	end)
	frame:SetScript("OnLeave", function()
		frame.hover = false
		self:StyleNode(frame)
		if frame.node and self.opts.onNodeLeave then self.opts.onNodeLeave(self, frame.node, frame) end
	end)
	-- A press on a node pans too, as on the background.
	frame:HookScript("OnMouseDown", function(_, mouseButton) self:Press(mouseButton) end)
	frame:HookScript("OnMouseUp", function() self:StopPan() end)
	local render = self.render
	if type(render) == "table" and render.create then render.create(frame, self) end
	self.frames[#self.frames + 1] = frame
	return frame
end

function Diagram:FreeFrame(frame)
	frame.node = nil
	frame.hover = false
	frame:Hide()
	if frame.tees then
		for _, tee in pairs(frame.tees) do tee:Hide() end
	end
	self.free[#self.free + 1] = frame
end

-- A node's look: selected (SetSelected's id, or node.selected), hover or normal.
function Diagram:StyleNode(frame)
	local node = frame.node
	if not (frame.box and node) then return end
	local styles = self.context.theme.diagram.node
	local style = ((node.selected or (self.selected ~= nil and node.id == self.selected)) and styles.selected)
		or (frame.hover and styles.hover) or styles.normal
	frame.box:SetColors(style.fill, style.border)
	frame.box:SetGlow(style.glow ~= nil, style.glow)
	self:ColorTees(frame)
end

-- A tee on a plain link is part of its box's line: its colour follows the
-- node's look. One on a coloured link keeps the link's.
function Diagram:ColorTees(frame)
	for _, tee in pairs(frame.tees or {}) do
		local token = tee.color
		if token == "box" then token = frame.box.borderToken end
		tee:SetVertexColor(self.context:ColorRGBA(token))
	end
end

-- Chooses a node (nil: none) without calling anything.
function Diagram:SetSelected(id)
	if id == self.selected then return end
	self.selected = id
	for _, frame in pairs(self.byId) do self:StyleNode(frame) end
end

function Diagram:GetSelected()
	return self.selected
end

-- The next line texture of the pool: a piece or strip of border art, and
-- its shadow. part: { left, right } texels of a piece's columns, drawn
-- without a shadow (Junction shades the whole piece).
function Diagram:Stroke(name, x, y, width, height, color, part)
	self.usedStrokes = self.usedStrokes + 1
	local stroke = self.strokes[self.usedStrokes]
	if not stroke then
		stroke = self.lines:CreateTexture(nil, "ARTWORK")
		self.strokes[self.usedStrokes] = stroke
	end
	if part then Pieces.SetRailPart(stroke, name, part[1], part[2]) else Pieces.SetRail(stroke, name) end
	stroke:ClearAllPoints()
	stroke:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", x, -y)
	stroke:SetSize(width, height)
	-- Coloured links draw over plain ones.
	stroke:SetDrawLayer("ARTWORK", color and 1 or 0)
	stroke.color, stroke.name = color, name
	stroke:Show()
	if not part then self:Shade(stroke, name) end
	return stroke
end

--[[
A turn or branch whose arms may take different colours: drawn in three
columns, the west arm (and the halo left of the line), the line's own
column with the north and south arms, and the east arm. west, column and
east are colour tokens or nil (plain).
]]
function Diagram:Junction(name, x, y, west, column, east)
	local texel, cell = self.texel, self.cell
	local at = LINE_AT - 0.5
	self:Stroke(name, x, y, at * texel, cell, west, { 0, at })
	local middle = self:Stroke(name, x + at * texel, y, texel, cell, column, { at, at + 1 })
	self:Stroke(name, x + (at + 1) * texel, y, cell - (at + 1) * texel, cell, east, { at + 1, 14 })
	-- The whole piece's shadow, placed from its middle column.
	self:Shade(middle, name, { left = -at * texel, right = -(14 - at - 1) * texel })
end

-- The shadow of a line texture (a stroke, or a tee on a node's box). trim:
-- as for Pieces.PlaceShadow, to reach past a part to its whole piece.
function Diagram:Shade(target, name, trim)
	local tier = self.context.theme.diagram.shadow
	if not tier then return end
	self.usedShades = self.usedShades + 1
	local shade = self.shades[self.usedShades]
	if not shade then
		shade = self.canvas:CreateTexture(nil, "BORDER")
		shade:SetVertexColor(0, 0, 0, 1)
		self.shades[self.usedShades] = shade
	end
	Pieces.SetShadow(shade, tier, name)
	Pieces.PlaceShadow(shade, target, self.texel, trim)
	shade:Show()
end

-- A tee where a link meets a node's box: "top" (into a child) or "bottom"
-- (out of a parent), on the box's overlay, above its line. column: the
-- line's cell's left edge on the canvas.
function Diagram:Tee(frame, side, column, color)
	if not frame.box then return end
	frame.tees = frame.tees or {}
	local tee = frame.tees[side]
	if not tee then
		tee = Pieces.Texture(frame, "overlay")
		frame.tees[side] = tee
	end
	local name = side == "top" and "tee.h3.n" or "tee.h12.s"
	local place = self.places[frame.node.id]
	Pieces.SetRail(tee, name)
	tee:ClearAllPoints()
	local point = side == "top" and "TOPLEFT" or "BOTTOMLEFT"
	tee:SetPoint(point, frame, point, column - place.x, 0)
	tee:SetSize(self.cell, self.cell)
	-- A tee on a coloured link takes its colour; else the box's line's.
	tee.color = color or "box"
	tee:Show()
	self:Shade(tee, name)
end

-- The links of one parent: its stem, the bar its children share, and a
-- drop into each child. A part takes the colour of the first coloured
-- link through it.
function Diagram:DrawFamily(parentId, links)
	local places, frame = self.places, self.byId[parentId]
	local parent = places[parentId]
	local texel, cell, pixel = self.texel, self.cell, self.pixel
	local function Column(x) return math.floor((x - LINE_AT * texel) / pixel + 0.5) * pixel end
	local px, bottom = Column(parent.x + parent.width / 2), parent.y + parent.height
	-- The bar's cell's top: halfway down to the highest child, kept between
	-- the parent and that child.
	local highest
	for _, link in ipairs(links) do
		local child = places[link.to]
		highest = math.min(highest or child.y, child.y)
	end
	local bar = math.floor((bottom + (highest - bottom) / 2 - LINE_AT * texel) / pixel + 0.5) * pixel
	bar = math.max(bottom, math.min(bar, highest - cell))
	-- Columns on the bar: the parent's (north) and its children's (south).
	local columns, order, columnOf, anyColor = {}, {}, {}, nil
	local function At(x)
		local column = columns[x]
		if not column then
			column = { x = x }
			columns[x] = column
			order[#order + 1] = column
		end
		return column
	end
	At(px).north = true
	for _, link in ipairs(links) do
		local child = places[link.to]
		local column = At(Column(child.x + child.width / 2))
		column.south = true
		columnOf[link] = column.x
		anyColor = anyColor or link.color
	end
	table.sort(order, function(a, b) return a.x < b.x end)
	local first, last = order[1].x, order[#order].x
	-- The colour of the bar's part from x to `to`: the first coloured link
	-- whose run from the parent covers it.
	local function ColorOver(x, to)
		for _, link in ipairs(links) do
			local low, high = math.min(px, columnOf[link]), math.max(px, columnOf[link])
			if link.color and low <= x and to <= high then return link.color end
		end
	end
	-- The colour of the drop at a column: its first coloured link's.
	local function ColorOf(x)
		for _, link in ipairs(links) do
			if link.color and columnOf[link] == x then return link.color end
		end
	end
	self:Tee(frame, "bottom", px, anyColor)
	if #order == 1 then
		-- Every child right below: one straight line down into each.
		for _, link in ipairs(links) do
			local child = places[link.to]
			self:Stroke("strip.v3", px, bottom, cell, child.y - bottom, link.color or anyColor)
			self:Tee(self.byId[link.to], "top", px, link.color)
		end
		return
	end
	self:Stroke("strip.v3", px, bottom, cell, bar - bottom, anyColor)
	for index, column in ipairs(order) do
		local arms = (column.north and "n" or "") .. (column.x < last and "e" or "")
			.. (column.south and "s" or "") .. (column.x > first and "w" or "")
		-- Each arm in its own colour: the bar's on either side, and the line
		-- down the column (the stem's above, or the drop's below).
		local previous, nextColumn = order[index - 1], order[index + 1]
		local down = column.south and ColorOf(column.x)
		self:Junction(JUNCTIONS[arms], column.x, bar, previous and ColorOver(previous.x, column.x),
			down or (column.north and anyColor) or nil, nextColumn and ColorOver(column.x, nextColumn.x))
		if nextColumn and nextColumn.x - column.x > cell then
			self:Stroke("strip.h3", column.x + cell, bar, nextColumn.x - column.x - cell, cell,
				ColorOver(column.x, nextColumn.x))
		end
	end
	for _, link in ipairs(links) do
		local child = places[link.to]
		self:Stroke("strip.v3", columnOf[link], bar + cell, cell, child.y - bar - cell, link.color)
		self:Tee(self.byId[link.to], "top", columnOf[link], link.color)
	end
end

function Diagram:DrawLinks()
	self.usedStrokes, self.usedShades = 0, 0
	for _, frame in pairs(self.byId) do
		for _, tee in pairs(frame.tees or {}) do tee:Hide() end
	end
	self.cell, self.texel = Pieces.Metrics(self.canvas, self.opts.lineSize or self.context.theme.border.size)
	-- Parent id -> its links to nodes that are there, in the graph's order.
	local families, parents = {}, {}
	for _, link in ipairs(self.graph.links or {}) do
		if self.places[link.from] and self.places[link.to] then
			local family = families[link.from]
			if not family then
				family = {}
				families[link.from] = family
				parents[#parents + 1] = link.from
			end
			family[#family + 1] = link
		end
	end
	for _, id in ipairs(parents) do self:DrawFamily(id, families[id]) end
	for index = self.usedStrokes + 1, #self.strokes do self.strokes[index]:Hide() end
	for index = self.usedShades + 1, #self.shades do self.shades[index]:Hide() end
	self:ColorLines()
end

function Diagram:ColorLines()
	local context, styles = self.context, self.context.theme.diagram
	for index = 1, self.usedStrokes or 0 do
		local stroke = self.strokes[index]
		stroke:SetVertexColor(context:ColorRGBA(stroke.color or styles.line))
	end
	for _, frame in pairs(self.byId) do self:ColorTees(frame) end
end

-- The view's size in canvas units at `zoom`.
function Diagram:ViewSize(zoom)
	return (self.frame:GetWidth() or 0) / zoom, (self.frame:GetHeight() or 0) / zoom
end

-- An offset kept on the graph: centred when the graph is smaller.
local function Clamp(offset, content, view)
	if content <= view then return (content - view) / 2 end
	return math.max(0, math.min(offset, content - view))
end

--[[
Moves the view: x and y are the canvas units at the pane's top-left corner,
zoom the canvas's scale. Kept within the zoom's bounds and on the graph.
]]
function Diagram:Go(x, y, zoom, instant)
	local low, high = self:ZoomBounds()
	zoom = math.max(low, math.min(high, zoom))
	local viewWidth, viewHeight = self:ViewSize(zoom)
	x = Clamp(x, self.contentWidth, viewWidth)
	y = Clamp(y, self.contentHeight, viewHeight)
	local changed = zoom ~= self.view.zoom
	self.view.x, self.view.y, self.view.zoom = x, y, zoom
	Motion.Values(self.context, self.canvas, "view", { x = x, y = y, zoom = zoom }, self.write, { instant = instant })
	if changed and self.opts.onZoom then self.opts.onZoom(self, zoom) end
end

-- Puts the view on screen; once a zoom reaches its target, nodes and
-- links measure again for the new scale. The canvas moves in whole pixels.
function Diagram:WriteView(x, y, zoom)
	local shown = self.shown
	if zoom ~= shown.zoom then
		shown.zoom = zoom
		self.canvas:SetScale(zoom)
		if self.wheeling then
			self:RestyleLater()
		elseif zoom == self.view.zoom then
			self:Restyle()
		end
	end
	if x ~= shown.x or y ~= shown.y then
		shown.x, shown.y = x, y
		local pixel = self.pixel or Pixel.Unit(self.canvas)
		self.canvas:SetPoint("TOPLEFT", self.frame, "TOPLEFT",
			-math.floor(x / pixel + 0.5) * pixel, math.floor(y / pixel + 0.5) * pixel)
	end
end

-- The view's top-left corner, in canvas units.
function Diagram:ScrollTo(x, y, instant)
	self:Go(x, y, self.view.zoom, instant)
end

function Diagram:GetScroll()
	return self.view.x, self.view.y
end

function Diagram:GetZoom()
	return self.view.zoom
end

--[[
Zooms to `zoom` around a point of the pane (focusX, focusY: units from its
top-left corner; its middle by default), which stays where it is.
]]
function Diagram:SetZoom(zoom, instant, focusX, focusY)
	local view = self.view
	local width, height = self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
	focusX, focusY = focusX or width / 2, focusY or height / 2
	local low, high = self:ZoomBounds()
	zoom = math.max(low, math.min(high, zoom))
	local pointX, pointY = view.x + focusX / view.zoom, view.y + focusY / view.zoom
	self:Go(pointX - focusX / zoom, pointY - focusY / zoom, zoom, instant)
end

-- Centres a node in the pane at the current zoom.
function Diagram:CenterOn(id, instant)
	local place = self.layout and self.layout[id]
	if not place then return false end
	local viewWidth, viewHeight = self:ViewSize(self.view.zoom)
	self:Go(place.x + place.width / 2 - viewWidth / 2, place.y + place.height / 2 - viewHeight / 2, self.view.zoom, instant)
	return true
end

-- The zoom that shows the whole graph, never past 1 nor below minZoom, and
-- the view on its middle.
function Diagram:Fit(instant)
	local width, height = self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
	local zoom = 1
	if self.contentWidth > 0 and self.contentHeight > 0 and width > 0 and height > 0 then
		zoom = math.min(1, width / self.contentWidth, height / self.contentHeight)
	end
	local low = self:ZoomBounds()
	zoom = math.max(low, zoom)
	local viewWidth = self:ViewSize(zoom)
	self:Go((self.contentWidth - viewWidth) / 2, 0, zoom, instant)
end

-- The cursor, in units from the pane's top-left corner; nil while the
-- pane isn't laid out.
function Diagram:CursorInPane()
	local frame = self.frame
	local left, top = frame:GetLeft(), frame:GetTop()
	if not (left and top) then return nil end
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale()
	return x / scale - left, top - y / scale
end

local function KeyDown(name)
	local down = _G[name]
	return down ~= nil and down() == true
end

--[[
Measures nodes and links once the wheel has rested WHEEL_SETTLE seconds:
a run of Ctrl+wheel steps costs one Restyle, not one per step. Until
then the boxes and lines show scaled, off whole pixels.
]]
function Diagram:RestyleLater()
	local waited = 0
	self.lines:SetScript("OnUpdate", function(_, elapsed)
		waited = waited + (elapsed or 0)
		if waited < WHEEL_SETTLE then return end
		self.lines:SetScript("OnUpdate", nil)
		self:Restyle()
	end)
end

function Diagram:Wheel(delta)
	local view = self.view
	if KeyDown("IsControlKeyDown") then
		local x, y = self:CursorInPane()
		self.wheeling = true
		self:SetZoom(view.zoom * (delta > 0 and ZOOM_STEP or 1 / ZOOM_STEP), true, x, y)
		self.wheeling = false
	elseif KeyDown("IsShiftKeyDown") then
		self:Go(view.x - delta * WHEEL / view.zoom, view.y, view.zoom, true)
	else
		self:Go(view.x, view.y - delta * WHEEL / view.zoom, view.zoom, true)
	end
end

-- A left press starts a pan; it counts as a drag once the cursor moved.
function Diagram:Press(mouseButton)
	if mouseButton ~= "LeftButton" or self.state.disabled then return end
	local startX, startY = GetCursorPosition()
	local fromX, fromY = self.view.x, self.view.y
	self.panned = false
	self.frame:SetScript("OnUpdate", function()
		local x, y = GetCursorPosition()
		local scale = self.frame:GetEffectiveScale()
		local dx, dy = (x - startX) / scale, (y - startY) / scale
		if not self.panned and math.abs(dx) < DRAG_THRESHOLD and math.abs(dy) < DRAG_THRESHOLD then return end
		self.panned = true
		local zoom = self.view.zoom
		self:Go(fromX - dx / zoom, fromY + dy / zoom, zoom, true)
	end)
end

-- Ends a pan (a mouse up anywhere after a press on the pane or a node).
function Diagram:StopPan()
	self.frame:SetScript("OnUpdate", nil)
end

function Diagram:GetNodeFrame(id)
	return self.byId[id]
end

-- Binds every node again, when the caller's data changed.
function Diagram:Rebind()
	for _, frame in pairs(self.byId) do
		self:Bind(frame, frame.node)
		self:StyleNode(frame)
	end
	self:ColorLines()
end

function Diagram:OnRelease()
	self:StopPan()
	self.lines:SetScript("OnUpdate", nil)
	for _, frame in ipairs(self.frames) do
		if frame.box then frame.box:Release() end
	end
	local opts = self.opts
	opts.onNodeClick, opts.onNodeEnter, opts.onNodeLeave, opts.onZoom = nil, nil, nil, nil
end

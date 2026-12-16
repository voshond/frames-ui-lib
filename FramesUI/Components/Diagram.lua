local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A canvas of boxes joined by elbow lines, that pans and zooms: a quest
chain, a talent tree, a recipe's parts.

	local diagram = UI:Diagram(parent, {
		width = 400, height = 300,
		minZoom = 0.4, maxZoom = 1.5,          -- the zoom's bounds (1 is the layout's own size)
		padding = 24,                          -- room around the nodes, in canvas units
		onNodeClick = function(diagram, node, frame, mouseButton) end,
		onNodeEnter = function(diagram, node, frame) end,
		onNodeLeave = function(diagram, node, frame) end,
		onZoom = function(diagram, zoom) end,
	})
	diagram:SetGraph({
		nodes = { { id = 1, x = 0, y = 0, width = 120, height = 32, quest = q1 }, ... },
		links = { { from = 1, to = 2 }, { from = 1, to = 3, color = "accent" } },
	}, {
		create = function(frame, diagram) end,      -- once per pooled node frame
		bind = function(frame, node, diagram) end,  -- shows a node on its frame
	}, { focus = 2 })                               -- fit the pane, then centre node 2
	diagram:SetZoom(1); diagram:GetZoom(); diagram:CenterOn(2); diagram:Fit()
	diagram:ScrollTo(x, y); diagram:GetScroll(); diagram:GetNodeFrame(2); diagram:Rebind()

The caller lays the nodes out: x, y, width and height are canvas units
(y grows downwards), times opts.unit (1) when the layout is in cells. A
node frame is a Button the diagram makes, sizes and places; renderNode's
create adds to it once, and bind (or renderNode itself, when it is a
function) shows a node on it. Frames are pooled and reused by every
SetGraph. Extra fields on a node are the caller's.

Links are drawn as elbows from a parent's bottom middle to each child's
top middle: down to halfway between the parent and its highest child,
across, and down into the child. Every child of a parent turns at the same
height, so siblings share one bar. A link's color (a token) draws over
plain links. Lines are textures on the canvas (theme.diagram.line,
theme.diagram.width), under the nodes.

The mouse wheel scrolls up and down, Shift+wheel left and right, and
Ctrl+wheel zooms around the cursor. Dragging the background or a node pans;
a click that moved the view is no click. SetGraph fits the whole graph into
the pane (fit = false keeps the zoom), never past zoom 1 nor below
minZoom, and focus centres a node after. The view stays on the graph: a
graph smaller than the pane sits in its middle.

The canvas is scaled, so a node's content zooms with it; boxes drawn with
whole pixels at zoom 1 can fall between pixels at other zooms. The
diagram clips its canvas and draws no border: put a Box on a frame around
it, as with a ScrollArea. Pans and zooms from code ease where motion is
on; wheel and drag steps are instant. Colours: theme.diagram.
]]
local Motion = FUI.Motion

local Diagram = FUI.Widget:Extend("Diagram")

local WIDTH, HEIGHT, PADDING, MIN_ZOOM, MAX_ZOOM, ZOOM_STEP, WHEEL = 400, 300, 24, 0.4, 1.5, 1.15, 40
-- How far the cursor moves before a press is a drag, in screen units.
local DRAG_THRESHOLD = 4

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
	self.view = { x = 0, y = 0, zoom = opts.zoom or 1 }
	self.shown = { x = 0, y = 0, zoom = 1 }
	self.write = function(v) self:WriteView(v.x, v.y, v.zoom) end
	self.contentWidth, self.contentHeight = 0, 0
	self.frames, self.free, self.byId, self.segments = {}, {}, {}, {}
	self.used = 0
	frame:SetScript("OnMouseWheel", function(_, delta) self:Wheel(delta) end)
	frame:SetScript("OnMouseDown", function(_, mouseButton) self:Press(mouseButton) end)
	frame:SetScript("OnMouseUp", function() self:StopPan() end)
	frame:HookScript("OnSizeChanged", function()
		if not self.released then self:Go(self.view.x, self.view.y, self.view.zoom, true) end
	end)
end

function Diagram:OnApply(theme)
	if self.graph then self:Draw() end
end

function Diagram:ApplyState()
	local styles = self.context.theme.diagram
	self.fill:SetVertexColor(self.context:ColorRGBA(self.opts.fill or styles.fill))
	self:ColorLines()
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
function; nil keeps the last one. opts.fit (true): fit the pane;
opts.focus: a node id to centre.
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
	-- id -> { x, y, width, height } on the canvas.
	self.places = {}
	self.contentWidth = maxX - minX + 2 * padding
	self.contentHeight = maxY - minY + 2 * padding
	self.canvas:SetSize(math.max(1, self.contentWidth), math.max(1, self.contentHeight))
	for _, frame in pairs(self.byId) do self:FreeFrame(frame) end
	self.byId = {}
	for _, node in ipairs(graph.nodes or {}) do
		local place = {
			x = node.x * unit - minX + padding, y = node.y * unit - minY + padding,
			width = node.width * unit, height = node.height * unit,
		}
		self.places[node.id] = place
		local frame = self:TakeFrame()
		frame.node = node
		self.byId[node.id] = frame
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", place.x, -place.y)
		frame:SetSize(place.width, place.height)
		self:Bind(frame, node)
		frame:Show()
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
	frame:SetScript("OnClick", function(_, mouseButton)
		if self.panned or not frame.node then return end
		if self.opts.onNodeClick then self.opts.onNodeClick(self, frame.node, frame, mouseButton) end
	end)
	frame:SetScript("OnEnter", function()
		if frame.node and self.opts.onNodeEnter then self.opts.onNodeEnter(self, frame.node, frame) end
	end)
	frame:SetScript("OnLeave", function()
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
	frame:Hide()
	self.free[#self.free + 1] = frame
end

-- A line texture of the pool, by index.
function Diagram:Segment(index)
	local segment = self.segments[index]
	if not segment then
		segment = self.canvas:CreateTexture(nil, "ARTWORK")
		segment:SetColorTexture(1, 1, 1, 1)
		self.segments[index] = segment
	end
	return segment
end

-- A straight line from (x1, y1) to (x2, y2) on one axis, `width` thick;
-- its ends reach half a width past the points, so turns meet square.
function Diagram:Line(x1, y1, x2, y2, width, color)
	self.used = self.used + 1
	local segment = self:Segment(self.used)
	local half = width / 2
	segment:ClearAllPoints()
	segment:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", math.min(x1, x2) - half, -(math.min(y1, y2) - half))
	segment:SetSize(math.abs(x2 - x1) + width, math.abs(y2 - y1) + width)
	segment:SetDrawLayer("ARTWORK", color and 1 or 0)
	segment.color = color
	segment:Show()
end

function Diagram:DrawLinks()
	self.used = 0
	local places, width = self.places, self.context.theme.diagram.width
	-- A parent's children all turn at the same height: halfway down to the
	-- highest one (at least a line's width below the parent).
	local turns = {}
	for _, link in ipairs(self.graph.links or {}) do
		local parent, child = places[link.from], places[link.to]
		if parent and child then
			local bottom = parent.y + parent.height
			local turn = bottom + math.max(width, (child.y - bottom) / 2)
			turns[link.from] = math.min(turns[link.from] or turn, turn)
		end
	end
	for _, link in ipairs(self.graph.links or {}) do
		local parent, child = places[link.from], places[link.to]
		if parent and child then
			local px, bottom = parent.x + parent.width / 2, parent.y + parent.height
			local cx, top = child.x + child.width / 2, child.y
			local turn = turns[link.from]
			self:Line(px, bottom, px, turn, width, link.color)
			if cx ~= px then self:Line(px, turn, cx, turn, width, link.color) end
			self:Line(cx, turn, cx, top, width, link.color)
		end
	end
	for index = self.used + 1, #self.segments do self.segments[index]:Hide() end
	self:ColorLines()
end

function Diagram:ColorLines()
	local line = self.context.theme.diagram.line
	for index = 1, self.used or 0 do
		local segment = self.segments[index]
		segment:SetVertexColor(self.context:ColorRGBA(segment.color or line))
	end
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

function Diagram:WriteView(x, y, zoom)
	local shown = self.shown
	if zoom ~= shown.zoom then
		shown.zoom = zoom
		self.canvas:SetScale(zoom)
	end
	if x ~= shown.x or y ~= shown.y then
		shown.x, shown.y = x, y
		self.canvas:SetPoint("TOPLEFT", self.frame, "TOPLEFT", -x, y)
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
	local place = self.places and self.places[id]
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

function Diagram:Wheel(delta)
	local view = self.view
	if KeyDown("IsControlKeyDown") then
		local x, y = self:CursorInPane()
		self:SetZoom(view.zoom * (delta > 0 and ZOOM_STEP or 1 / ZOOM_STEP), true, x, y)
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
	for _, frame in pairs(self.byId) do self:Bind(frame, frame.node) end
end

function Diagram:OnRelease()
	self:StopPan()
	local opts = self.opts
	opts.onNodeClick, opts.onNodeEnter, opts.onNodeLeave, opts.onZoom = nil, nil, nil, nil
end

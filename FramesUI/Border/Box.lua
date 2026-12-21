local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A box border on a frame: four corners, four edges, a fill and a shadow,
laid out like BackdropTemplate's nine-slice (corners size x size at the
frame's corners, edges between them). With chamfered corners it draws the
tooltip border's line and halo, on whole pixels.

	local box = UI:Box(frame, {
		corners = "chamfer",          -- or "sharp", or { tl =, tr =, bl =, br = }
		open = { bottom = true },     -- edges left out
		edgeStart = { right = 64 },   -- where an edge starts, when not one cell in
		fill = "panel",               -- colour token, or false
		border = "border",            -- line colour token
		shadow = "outer",             -- "inner", "outer" or false
		shine = true,                 -- the tooltip border's brighter top edge
		halo = "outer",               -- "both" (default) or "outer": no dark ring over the fill
		inset = true,                 -- a soft inner shadow under the line (buttons, fields)
		bevel = true,                 -- a fill lighter at the top
		instant = true,               -- colours, glow and light jump, never animate (unit frames)
		overlay = false,              -- lines on the host itself, no overlay frame (leaf hosts),
		                              -- or a frame of the caller's (see below)
		thin = true,                  -- shorter than two cells: no side edges (a ProgressBar's track)
		narrow = true,                -- narrower than two cells: no top and bottom edges (a Toggle's knob)
		lines = false,                -- no line textures: a glow, fill or shadow alone (see below)
		metrics = { size = s, texel = t, width = w, height = h }, -- known pixel metrics (see SetMetrics)
	})
	box:SetColors("surfaceHover", "borderHover")   -- animated
	box:SetGlow(true, "accent")                     -- a glow that follows the corners
	box:SetGlowColor(r, g, b, a)                    -- raw colours, also secret ones (see below)
	box:SetBorderColorRGBA(r, g, b, a)
	box:SetFillColorRGBA(r, g, b, a)
	box:SetHoverHalo(true)                         -- with hoverHalo = { style = "wide", intensity = 0.4 }
	box:SetLight(true, "accent")                    -- light running inside the lines

Corner styles:
- "chamfer" (Blizzard's) and "sharp".
- "join" and "joinChamfer": an inverted corner, sharp or with the
  chamfer's cut. Under an open bottom (or with no open side) a bottom
  corner's wall turns outwards into a rail, as a tab's walls do into the
  header rail; joinShine draws its rail side like a shiny rail. Under an
  open left (tl, bl) or right (tr, br) edge the box is a side tab, and the
  corner's edge turns along the wall it stands on: up from a top corner,
  down from a bottom one.
- "through": the closed edge beside the corner runs straight on through
  the cell to the frame's edge, as for a tab against the screen's edge.
  The corner needs exactly one open edge beside it.
- false: nothing; the edges still stop one cell in.

A side tab overlaps the box it joins by one cell: its open column is that
box's wall column, where its join pieces turn into the wall. Its tl corner
"through" carries the top line on across that column. The box gives its
wall to the tab: its own corner there is false, and edgeStart starts its
wall below the tab.

	-- A drawer with a tab on its right wall, top aligned, TAB tall.
	local drawer = UI:Box(panel, { corners = { tr = false }, edgeStart = { right = TAB }, shadow = "outer" })
	tab:SetPoint("TOPLEFT", panel, "TOPRIGHT", -drawer:GetMetrics(), 0)
	tabBox:SetShape({ corners = { tl = "through", bl = "joinChamfer" }, open = { left = true } })
	-- The tab alone, against the screen's left edge.
	tabBox:SetShape({ corners = { tl = "through", bl = "through" }, open = { left = true } })

Give the tab the box's shadow tier and halo, and a frame level under the
box's: the box's fill then covers the tab's shadow inside, and the lines
of both draw above both fills on their overlays. Its fill reaches the
box's fill (joined) or the frame's edge (through).

shine: cards and buttons; halo "outer": boxes with a bright fill (buttons,
checkboxes), where the line's inner halo would darken the fill's edge.
fillInset sets how far the fill sits inside the frame, in texels (3).
thin = true is for a box between about 17 and 27 texels tall, less than
two cells: its top and bottom corners overlap, and their own wall lines
join the top and bottom edges, so the left and right edges (which would
have a negative length) are left out. Under 17 texels a corner's wall
would reach past the other edge. With halo = "outer" and no inset, the
overlapping cells draw the same line and only the outer halo doubles.
narrow = true is the same across: for a box between 17 and 27 texels wide
the left and right corners overlap and the top and bottom edges are left
out. Both together make a small square from its four corners alone.
box:SetShape({ corners =, open =, edgeStart = }) restyles the box in place.
SetColors, SetGlow, SetGlowColor (a plain colour), SetLight and SetShown
do nothing when nothing changes, so a unit frame can call them on every
event.

A box makes only what it draws: no shadow, glow, inner shadow, light or
notch textures, and none of their tables, until one is asked for. lines =
false leaves out the line textures too: the glow (and a fill or shadow)
anchors to the host where the lines would be, so a glow-only holder (a
unit frame's threat glow) draws 8 textures, not 16. Its light, which
measures the line textures, is an error.

The lines, glow and inner shadow draw on the host's overlay frame
(Pieces.Overlay), above the host's content; the fill and outer shadow
under it. overlay = false draws them on the host's OVERLAY draw layer
instead, with no frame of their own: for a host with no child frames (an
aura icon), one frame less per box. overlay = frame draws them on a frame
the caller made and levelled: the box then makes and re-levels no frame
(many boxes, as on unit frames, share one).
]]
local Pieces = FUI.Pieces
local Motion = FUI.Motion

local Box = FUI.Class:Extend("Box")
FUI.Widgets.Box = Box

-- edges: the two edges a corner sits between. join: the bottom corners'
-- turn into a rail under an open bottom. side: the turn along the wall a
-- side tab stands on, under its open left or right edge.
local CORNERS = {
	tl = { point = "TOPLEFT", top = true, edges = { "top", "left" }, side = { left = "join.right" } },
	tr = { point = "TOPRIGHT", top = true, edges = { "top", "right" }, side = { right = "join.left" } },
	bl = { point = "BOTTOMLEFT", edges = { "bottom", "left" }, join = "join.left", side = { left = "join.se" } },
	br = { point = "BOTTOMRIGHT", edges = { "bottom", "right" }, join = "join.right", side = { right = "join.sw" } },
}
--[[
A chamfered side join's cut adds a notch to the inside that neither the
tab's fill nor the joined box's reaches: 2 x 2 texels from the turn's node
towards the cut, at these texels of the corner's cell.
]]
local NOTCHES = { tl = { 11, 1 }, tr = { 1, 1 }, bl = { 11, 11 }, br = { 1, 11 } }
local TEXELS = 14
-- The corners at an edge's start (top or left end) and its end.
local EDGE_CORNERS = {
	top = { "tl", "tr" }, bottom = { "bl", "br" }, left = { "tl", "bl" }, right = { "tr", "br" },
}

local nextId = 0

-- The outline's pieces in drawing order: their keys, and the corner or edge.
local OUTLINE = {
	{ key = "corner.tl", corner = "tl" }, { key = "corner.tr", corner = "tr" },
	{ key = "corner.bl", corner = "bl" }, { key = "corner.br", corner = "br" },
	{ key = "edge.top", edge = "top" }, { key = "edge.bottom", edge = "bottom" },
	{ key = "edge.left", edge = "left" }, { key = "edge.right", edge = "right" },
}

--[[
The tables every box keeps its pieces and state in. The others (shadows,
the outline and its parts, glows, insets, lights, notches, raw colours,
Motion channels) it makes the first time a feature needs them.
]]
local TABLES = { "corners", "edges", "signature" }
-- Made-later tables that come in pairs: each needs the other.
local PARTNERS = { outline = "parts", shadows = "shadowShown", lights = "lightPlaced" }
local NONE = {}

function Box:New(context, host, opts)
	nextId = nextId + 1
	local box = setmetatable({ context = context, host = host, opts = opts or {}, id = nextId }, self)
	local metrics = box.opts.metrics
	if metrics then box.metrics = { size = metrics.size, texel = metrics.texel, width = metrics.width, height = metrics.height } end
	box.glowReach = box.opts.glowReach
	box.fillToken = box.opts.fill == nil and "panel" or box.opts.fill
	box.borderToken = box.opts.border or "border"
	box:Upgrade()
	if box.opts.hoverHalo then
		box.hoverPieces = {}
		if Pieces.OwnsOverlay(box.opts.overlay) then Pieces.Overlay(host):EnableMouse(false) end
		host:HookScript("OnHide", function() box:SetHoverHalo(false) end)
	end
	context:Register(box)
	box:Apply()
	return box
end

-- The colour writers, each made the first time its part takes a colour.
local WRITERS = {
	writeBorder = function(box)
		return function(r, g, b, a)
			for _, texture in pairs(box.corners) do texture:SetVertexColor(r, g, b, a) end
			for _, texture in pairs(box.edges) do texture:SetVertexColor(r, g, b, a) end
		end
	end,
	writeFill = function(box)
		return function(r, g, b, a)
			if box.fill then box.fill:SetVertexColor(r, g, b, a) end
			for _, notch in pairs(box.notches or NONE) do notch:SetVertexColor(r, g, b, a) end
		end
	end,
	writeLight = function(box)
		return function(r, g, b, a)
			for _, light in pairs(box.lights) do light:SetVertexColor(r, g, b, a) end
		end
	end,
}

local function Writer(box, name)
	local write = box[name]
	if not write then
		write = WRITERS[name](box)
		box[name] = write
	end
	return write
end

--[[
Makes the tables the box lacks, and its colour writers again: the tables
for a new box, the newer ones for a box an older copy built (Finish.lua),
whose writers then read this copy's fields. The next Apply redraws it whole.
]]
function Box:Upgrade()
	for _, key in ipairs(TABLES) do
		if not self[key] then self[key] = {} end
	end
	-- An older box has some made-later tables, maybe without their partner.
	for key, partner in pairs(PARTNERS) do
		if self[key] and not self[partner] then self[partner] = {} end
	end
	for name, make in pairs(WRITERS) do
		if self[name] then self[name] = make(self) end
	end
end

-- A part's Motion channel (on the host, which boxes can share), named the
-- first time the box animates.
local function Channel(box, part)
	local channels = box.channels
	if not channels then
		local id = box.id
		channels = { border = "border" .. id, fill = "fill" .. id, light = "light" .. id }
		box.channels = channels
	end
	return channels[part]
end

-- Colours a part: straight away on an instant box that never animated (its
-- channels were never defined), through Motion otherwise.
local function Paint(box, part, color, writer)
	local instant = box.opts.instant
	if instant and not box.channels then
		Writer(box, writer)(color[1], color[2], color[3], color[4] or 1)
		return
	end
	Motion.Color(box.context, box.host, Channel(box, part), color, Writer(box, writer), instant)
end

local function CornerStyle(opts, corner)
	local corners = opts.corners
	if corners == nil then return "chamfer" end
	if type(corners) == "table" then
		local style = corners[corner]
		if style == nil then return "chamfer" end
		return style
	end
	return corners
end

local function IsOpen(opts, edge)
	return opts.open ~= nil and opts.open[edge] == true
end

-- Whether an edge draws: not open, and not a thin box's wall or a narrow
-- box's top or bottom (its corners' own lines are that side).
local function EdgeShown(opts, edge)
	if IsOpen(opts, edge) then return false end
	if edge == "left" or edge == "right" then return not opts.thin end
	return not opts.narrow
end

local function IsJoin(style)
	return style == "join" or style == "joinChamfer"
end

-- Whether a corner draws a piece of its own ("through" and false leave the
-- cell to an edge, or empty).
local function Drawn(style)
	return style ~= false and style ~= "through"
end

local NONE_OPEN = {}

-- The piece a join corner turns with, and whether it turns along a side.
local function JoinPiece(opts, corner)
	local spec = CORNERS[corner]
	local open = opts.open or NONE_OPEN
	if spec.join and (open.bottom or not (open.left or open.right)) then return spec.join, false end
	for edge, piece in pairs(spec.side) do
		if open[edge] then return piece, true end
	end
	error("FramesUI: corner " .. corner .. " joins a rail under an open bottom or a wall under an open side", 4)
end

-- A "through" corner needs one open edge beside it; the other runs through.
local function CheckThrough(opts, corner)
	local edges = CORNERS[corner].edges
	if IsOpen(opts, edges[1]) == IsOpen(opts, edges[2]) then
		error("FramesUI: a through corner needs exactly one open edge beside it, not at " .. corner, 4)
	end
end

local function Texture(box, key, layer)
	local texture = box[key]
	if not texture then
		texture = Pieces.Texture(box.host, layer, box.opts.overlay)
		box[key] = texture
	end
	return texture
end

local function Owned(box, list, key, layer)
	local texture = list[key]
	if not texture then
		texture = Pieces.Texture(box.host, layer, box.opts.overlay)
		list[key] = texture
	end
	return texture
end

-- The drawn size and one texel, in the host's units (see Pieces.Metrics).
-- opts.size is a nominal size like the theme's border.size.
function Box:GetMetrics()
	local metrics = self.metrics
	if metrics then return metrics.size, metrics.texel end
	return Pieces.Metrics(self.host, self.opts.size or self.context.theme.border.size)
end

--[[
Known pixel metrics: the drawn size and one texel as Pieces.Metrics gives
them for this host (UI:BorderSize(host, nominal, scale)), and optionally
the host's width and height (the light's feet need them). With them Apply
reads no scale and no size, so a host whose scale or size is secret can
restyle. Pass new ones when the host's scale or size changes. A new scale
redraws the box at once. A new width or height alone makes no client call:
the pieces anchor to the host and follow it, and only the feet of light and
glow reach steps redraw (see Box:Sized). They are the caller's: the box
never works them out.
]]
function Box:SetMetrics(size, texel, width, height)
	local metrics = self.metrics or {}
	metrics.size, metrics.texel, metrics.width, metrics.height = size, texel, width, height
	self.metrics = metrics
	if not self.released then self:Apply() end
end

-- How far the fill sits inside the frame's edges (texel: from GetMetrics).
function Box:GetInset(texel)
	if not texel then texel = select(2, self:GetMetrics()) end
	return (self.opts.fillInset or self.context.theme.border.inset) * texel
end

-- The art variant of a piece: shiny on the top, solid with an outer halo.
function Box:Variant(top)
	local suffix = ""
	if top and self.opts.shine then suffix = ".shine" end
	if self.opts.halo == "outer" then suffix = suffix .. ".solid" end
	return suffix
end

--[[
A corner's line piece and its shadow name (both nil: it draws nothing),
and whether it is a chamfered side join, which notches the fill.
]]
function Box:CornerPieces(corner)
	local opts = self.opts
	local style = CornerStyle(opts, corner)
	local spec = CORNERS[corner]
	if style == "chamfer" or style == "sharp" then
		local name = (style == "chamfer" and "chamfer." or "corner.") .. corner
		return name .. self:Variant(spec.top), name, false
	elseif IsJoin(style) then
		local piece, side = JoinPiece(opts, corner)
		local name = piece .. (style == "joinChamfer" and ".chamfer" or "")
		-- A side tab's top corner is its top edge; a rail join shines on request.
		local shine = side and spec.top and opts.shine or not side and opts.joinShine
		return name .. (shine and ".shine" or ""), name, side and style == "joinChamfer"
	elseif style == "through" then
		CheckThrough(opts, corner)
	elseif style ~= false then
		error("FramesUI: unknown corner style " .. tostring(style), 4)
	end
	return nil, nil, false
end

-- Draws a corner's line piece; returns its shadow name (nil: none).
function Box:ApplyCorner(corner, size)
	local piece, name, notched = self:CornerPieces(corner)
	if notched and not self.notched then self.notched = {} end
	if self.notched then self.notched[corner] = notched end
	if self.opts.lines == false then return name end
	local spec = CORNERS[corner]
	local texture = Owned(self, self.corners, corner, "line")
	if piece then Pieces.SetRail(texture, piece) end
	texture:ClearAllPoints()
	texture:SetPoint(spec.point, self.host, spec.point)
	texture:SetSize(size, size)
	texture:SetShown(piece ~= nil)
	return name
end

-- start and finish: how far the edge stays from the frame's corners.
local EDGE_POINTS = {
	top = function(size, start, finish) return "TOPLEFT", start, 0, "TOPRIGHT", -finish, -size end,
	bottom = function(size, start, finish) return "BOTTOMLEFT", start, size, "BOTTOMRIGHT", -finish, 0 end,
	left = function(size, start, finish) return "TOPLEFT", 0, -start, "BOTTOMLEFT", size, finish end,
	right = function(size, start, finish) return "TOPRIGHT", -size, -start, "BOTTOMRIGHT", 0, finish end,
}

-- An edge leaves a corner's cell to it, runs on through a "through" corner,
-- and starts at edgeStart when set.
function Box:EdgeSpan(edge, size)
	local first, last = EDGE_CORNERS[edge][1], EDGE_CORNERS[edge][2]
	local start = CornerStyle(self.opts, first) == "through" and 0 or size
	local finish = CornerStyle(self.opts, last) == "through" and 0 or size
	local edgeStart = self.opts.edgeStart and self.opts.edgeStart[edge]
	return edgeStart or start, finish
end

-- Draws an edge's line; returns its shadow name (nil: none).
function Box:ApplyEdge(edge, size)
	local shown = EdgeShown(self.opts, edge)
	if self.opts.lines ~= false then
		local texture = Owned(self, self.edges, edge, "line")
		local fromPoint, fromX, fromY, toPoint, toX, toY = EDGE_POINTS[edge](size, self:EdgeSpan(edge, size))
		texture:ClearAllPoints()
		texture:SetPoint("TOPLEFT", self.host, fromPoint, fromX, fromY)
		texture:SetPoint("BOTTOMRIGHT", self.host, toPoint, toX, toY)
		Pieces.SetStrip(texture, edge, self:Variant(edge == "top"))
		texture:SetShown(shown)
	end
	return shown and Pieces.StripShadow(edge) or nil
end

-- Where a corner's cell sits on the host: its point, and the offsets of the
-- cell's top left and bottom right corners from it.
local function CellRect(corner, size)
	local spec = CORNERS[corner]
	local x = (corner == "tr" or corner == "br") and -size or 0
	local y = spec.top and 0 or size
	return spec.point, x, y, spec.point, x + size, y - size
end

--[[
The outline: one part per drawn piece ({ target =, name =, texel = }), which
the shadow, glow, inner shadow, light and hover halo follow. Made the first
time one of them needs it, then kept up by every Apply.
]]
function Box:NeedsOutline()
	local opts = self.opts
	return self.outline ~= nil or opts.shadow or opts.inset or self.glowShown or self.lightShown
		or opts.hoverHalo and not opts.hoverHalo.beamEdge
end

-- One part of the outline; name nil leaves the piece out.
function Box:SetPart(entry, name, size, texel)
	local key = entry.key
	if not name then
		self.outline[key] = nil
		return
	end
	local part = self.parts[key]
	if not part then
		part = {}
		self.parts[key] = part
	end
	part.name, part.texel = name, texel
	if self.opts.lines == false then
		part.target = self.host
		if entry.corner then
			part.from, part.fx, part.fy, part.to, part.tx, part.ty = CellRect(entry.corner, size)
		else
			part.from, part.fx, part.fy, part.to, part.tx, part.ty = EDGE_POINTS[entry.edge](size, self:EdgeSpan(entry.edge, size))
		end
	else
		part.target = entry.corner and self.corners[entry.corner] or self.edges[entry.edge]
	end
	self.outline[key] = part
end

-- The outline, made from the current shape when a feature first needs it
-- after an Apply (pure Lua, no client call).
function Box:Outline()
	if self.outline then return self.outline end
	self.outline, self.parts = {}, {}
	if self.size then
		for _, entry in ipairs(OUTLINE) do
			local name
			if entry.corner then
				name = select(2, self:CornerPieces(entry.corner))
			elseif EdgeShown(self.opts, entry.edge) then
				name = Pieces.StripShadow(entry.edge)
			end
			self:SetPart(entry, name, self.size, self.texel)
		end
	end
	return self.outline
end

-- Each outline part's shadow; only on a box with a shadow tier, or one that had it.
function Box:ApplyShadows()
	local tier = self.opts.shadow
	if not tier and not self.shadows then return end
	if not self.shadows then self.shadows, self.shadowShown = {}, {} end
	for _, entry in ipairs(OUTLINE) do
		local key = entry.key
		local part = tier and self.outline[key]
		local shadow = self.shadows[key]
		self.shadowShown[key] = part and true or false
		if part then
			shadow = shadow or Owned(self, self.shadows, key, "shadow")
			Pieces.SetShadow(shadow, tier, part.name)
			Pieces.PlacePart(shadow, part)
			shadow:SetVertexColor(0, 0, 0, 1)
			shadow:SetShown(self.shown ~= false)
		elseif shadow then
			shadow:Hide()
		end
	end
end

--[[
Where the fill sits: its inset from the host's left, top, right and bottom
edges. Under an open edge the fill runs to the line of the rail it joins
(or, for a side tab, to the fill of the box it joins), and to the frame's
edge where the corners run through and nothing is joined.
]]
local function FillInset(opts, edge, size, inset)
	if not IsOpen(opts, edge) then return inset end
	local first = CornerStyle(opts, EDGE_CORNERS[edge][1])
	local last = CornerStyle(opts, EDGE_CORNERS[edge][2])
	if not IsJoin(first) and not IsJoin(last) and (first == "through" or last == "through") then return 0 end
	return size - inset
end

function Box:FillInsets(size, texel)
	local opts, inset = self.opts, self:GetInset(texel)
	return FillInset(opts, "left", size, inset), FillInset(opts, "top", size, inset),
		FillInset(opts, "right", size, inset), FillInset(opts, "bottom", size, inset)
end

local function PlaceAt(texture, host, left, top, right, bottom)
	texture:ClearAllPoints()
	texture:SetPoint("TOPLEFT", host, "TOPLEFT", left, -top)
	texture:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -right, bottom)
end

--[[
Puts a texture of the caller's (a wash) exactly where the fill is, also on
a box without a fill, and keeps it there when the box restyles: placing it
again does nothing.
]]
function Box:PlaceInside(texture)
	self.inside = self.inside or {}
	if self.inside[texture] then return end
	self.inside[texture] = true
	PlaceAt(texture, self.host, self:FillInsets(self.size, self.texel))
end

-- fill = false makes no fill texture; a fill token set later makes it.
function Box:ApplyFill(size, texel)
	if self.fillToken ~= false or self.fill then
		local fill = Texture(self, "fill", "fill")
		PlaceAt(fill, self.host, self:FillInsets(size, texel))
		if self.opts.bevel then
			Pieces.SetFill(fill)
		else
			fill:SetColorTexture(1, 1, 1, 1)
		end
		fill:SetShown(self.fillToken ~= false and self.shown ~= false)
	end
	if self.inside then
		local left, top, right, bottom = self:FillInsets(size, texel)
		for texture in pairs(self.inside) do PlaceAt(texture, self.host, left, top, right, bottom) end
	end
	self:ApplyNotches(size, texel)
end

-- The fill in the notches of chamfered side joins (see NOTCHES), from the
-- corner's cell on the host.
function Box:ApplyNotches(size, texel)
	local notched = self.notched
	if not notched then return end
	for corner, at in pairs(NOTCHES) do
		local notch = self.notches and self.notches[corner]
		if notched[corner] then
			if not self.notches then self.notches = {} end
			notch = notch or Owned(self, self.notches, corner, "fill")
			local point, x, y = CellRect(corner, size)
			notch:ClearAllPoints()
			notch:SetPoint("TOPLEFT", self.host, point, x + at[1] * texel, y - at[2] * texel)
			notch:SetSize(2 * texel, 2 * texel)
			notch:SetColorTexture(1, 1, 1, 1)
		end
		if notch then notch:SetShown(notched[corner] and self.fillToken ~= false and self.shown ~= false) end
	end
end

--[[
A new shape: corners, open and edgeStart as in the options. One left out
goes back to its default. Restyles at once; safe to call again, also in
combat on a frame that is not protected.
]]
function Box:SetShape(shape)
	self.opts.corners, self.opts.open, self.opts.edgeStart = shape.corners, shape.open, shape.edgeStart
	self:Apply()
end

--[[
Whether the drawing depends on the host's width and height: only the feet
of light and glow reach steps do. Everything else anchors to the host and
follows its size with no client call.
]]
function Box:Sized()
	return self.feet == true or (self.glowReach or 1) > 1
end

-- Whether anything Apply draws from changed since the last one (see
-- Pieces.Changed). Feet of light that measure the host always redraw.
function Box:Changed(size, texel)
	local opts, metrics = self.opts, self.metrics
	local open, edgeStart = opts.open, opts.edgeStart
	local sized = metrics and self:Sized()
	return Pieces.Changed(self.signature, size, texel, self.context.theme, self.fillToken,
		sized and metrics.width, sized and metrics.height, opts.lines,
		opts.shadow, opts.shine, opts.halo, opts.inset, opts.bevel, opts.thin, opts.narrow, opts.fillInset, opts.joinShine,
		opts.hoverHalo, opts.size,
		CornerStyle(opts, "tl"), CornerStyle(opts, "tr"), CornerStyle(opts, "bl"), CornerStyle(opts, "br"),
		IsOpen(opts, "top"), IsOpen(opts, "bottom"), IsOpen(opts, "left"), IsOpen(opts, "right"),
		edgeStart and edgeStart.top, edgeStart and edgeStart.bottom, edgeStart and edgeStart.left,
		edgeStart and edgeStart.right) or self.measuresHost == true
end

-- Measures once: everything below uses self.size, or the texel it is given.
-- An Apply with nothing changed returns at once.
function Box:Apply()
	if self.released then return end
	local size, texel = self:GetMetrics()
	if not self:Changed(size, texel) then return end
	self.size, self.texel = size, texel
	local outline = self:NeedsOutline() and self:Outline()
	for _, entry in ipairs(OUTLINE) do
		local name
		if entry.corner then name = self:ApplyCorner(entry.corner, size) else name = self:ApplyEdge(entry.edge, size) end
		if outline then self:SetPart(entry, name, size, texel) end
	end
	self:ApplyShadows()
	if Pieces.OwnsOverlay(self.opts.overlay) then Pieces.Overlay(self.host) end
	self:ApplyFill(size, texel)
	self:ApplyInset()
	if self.hoverPieces then self:ApplyHoverHalo() end
	self:ApplyColors()
	-- The outline may have changed: the glow follows it again.
	self.glowPlaced = false
	self:ApplyGlow()
	self:ApplyLight()
	if self.shown == false then self:ShowPieces(false) end
end

local function PlaceBeam(box, key, edge, opts)
	local beam = Owned(box, box.hoverPieces, key, "light")
	Pieces.SetBeam(beam, edge)
	beam:ClearAllPoints()
	beam:SetAllPoints(box.fill)
	local r, g, b, a = box.context:ColorRGBA(opts.color or "selected")
	beam:SetVertexColor(r, g, b, opts.intensity or a)
end

-- Build during layout. Unit frames can then toggle the textures without
-- measuring or changing the protected host during combat.
function Box:ApplyHoverHalo()
	local opts = self.opts.hoverHalo
	if opts.beamEdge then
		if opts.beamEdge == "topBottom" then
			PlaceBeam(self, "beam", "top", opts)
			PlaceBeam(self, "bottomBeam", "bottom", opts)
		else
			PlaceBeam(self, "beam", opts.beamEdge, opts)
		end
		self:SetHoverHalo(self.hoverShown)
		return
	end
	local tier = opts.style == "wide" and "light" or "inset"
	local r, g, b = self.context:ColorRGBA(opts.color or "hover")
	for key, part in pairs(self.outline) do
		local texture = Owned(self, self.hoverPieces, key, "light")
		Pieces.SetShadow(texture, tier, part.name)
		Pieces.PlacePart(texture, part)
		texture:SetVertexColor(r, g, b, opts.intensity or 0.4)
	end
	self:SetHoverHalo(self.hoverShown)
end

function Box:SetHoverHalo(shown)
	if not self.hoverPieces then return end
	self.hoverShown = shown == true and self.shown ~= false and not self.released
	local edge = self.opts.hoverHalo.beamEdge
	for key, texture in pairs(self.hoverPieces) do
		local active
		if edge then
			active = key == "beam" or (edge == "topBottom" and key == "bottomBeam")
		else
			active = self.outline[key] ~= nil
		end
		texture:SetShown(self.hoverShown and active)
	end
end

-- The inner shadow: each piece's halo in the inset tier, inside only.
function Box:ApplyInset()
	if not self.opts.inset and not self.insets then return end
	if not self.insets then self.insets = {} end
	for key, part in pairs(self.outline) do
		if self.opts.inset then
			local inset = Owned(self, self.insets, key, "inset")
			Pieces.SetShadow(inset, "inset", part.name)
			Pieces.PlacePart(inset, part)
			inset:SetVertexColor(0, 0, 0, 1)
			inset:SetShown(self.shown ~= false)
		end
	end
	for key, inset in pairs(self.insets) do
		if not self.opts.inset or not self.outline[key] then inset:Hide() end
	end
end

--[[
Glow reach steps: the outer glow drawn reach times larger (a whole number,
1 to Pieces.MAX_GLOW_REACH, 1 by default), so it reaches 11 x reach - 3
texels past the frame on whole texels; its corners round off more with it. UI:GlowReach turns a
glow size setting (4 to 32 units) into a step. Needs a closed box of
chamfered or sharp corners; the inner glow stays 1x. With metrics the box
caps the step so the grown corners of a side never meet; without, pass
UI:GlowReach the frame's shorter side.
]]
function Box:SetGlowReach(reach)
	reach = reach or 1
	assert(reach >= 1 and reach <= Pieces.MAX_GLOW_REACH and reach % 1 == 0,
		"FramesUI: a glow reach is a whole number from 1 to " .. Pieces.MAX_GLOW_REACH)
	if reach == (self.glowReach or 1) then return end
	self.glowReach = reach
	self.glowPlaced = false
	if self.innerGlow then self.innerGlow.glowPlaced = false end
	if not self.released then self:ApplyGlow() end
end

-- The step drawn: glowReach, capped so the grown corners of a side stay
-- apart when the caller's metrics give the size (the host is never read).
function Box:GlowReachStep()
	local reach, metrics = self.glowReach or 1, self.metrics
	if reach > 1 and metrics and metrics.width and metrics.height and self.texel then
		reach = math.min(reach, Pieces.GlowReachCap(math.min(metrics.width, metrics.height) / self.texel))
	end
	return reach
end

-- The texels a grown glow grows around: where the glow starts, at the line's
-- inner side, texel 3 at the top and left and 11 at the bottom and right.
local GLOW_CENTRES = { tl = { 3, 3 }, tr = { 11, 3 }, bl = { 3, 11 }, br = { 11, 11 } }
local EDGE_CENTRES = { top = 3, bottom = 11, left = 3, right = 11 }

--[[
Where a piece's glow grows (see Pieces.PlaceGlow): its centre texels across
and down (nil: not grown along a strip), and on an edge the trim at each
end, where the grown corner glows reach past their cells.
]]
function Box:GlowPlacement(key, reach, texel, trim)
	local opts = self.opts
	if opts.open or opts.edgeStart then error("FramesUI: glow reach steps need a closed box", 3) end
	trim.top, trim.bottom, trim.left, trim.right = nil, nil, nil, nil
	local corner = key:match("^corner%.(%a+)$")
	if corner then
		local style = CornerStyle(opts, corner)
		if style ~= "chamfer" and style ~= "sharp" then
			error("FramesUI: glow reach steps need chamfered or sharp corners", 3)
		end
		local centre = GLOW_CENTRES[corner]
		return centre[1], centre[2]
	end
	local edge = key:match("^edge%.(%a+)$")
	local vertical = edge == "left" or edge == "right"
	local axis = vertical and 2 or 1
	local first, last = GLOW_CENTRES[EDGE_CORNERS[edge][1]][axis], GLOW_CENTRES[EDGE_CORNERS[edge][2]][axis]
	local start, finish = (TEXELS - first) * (reach - 1) * texel, last * (reach - 1) * texel
	if vertical then
		trim.top, trim.bottom = start, finish
		return EDGE_CENTRES[edge], nil
	end
	trim.left, trim.right = start, finish
	return nil, EDGE_CENTRES[edge]
end

Box.SetGlow = Pieces.SetGlow
Box.SetGlowColor = Pieces.SetGlowColor
Box.PlaceGlow = Pieces.PlaceGlow

-- The glow's channel, writer and outline, made the first time it shows.
local function InitGlow(box)
	if not box.writeGlow then Pieces.InitGlow(box, "glow" .. box.id) end
	box:Outline()
end

function Box:ApplyGlow()
	if not self.glowShown and not self.glows then return end
	InitGlow(self)
	Pieces.ApplyGlow(self)
end

-- The inner layer shares the outline, so it is made first.
function Box:SetGlowMix(...)
	if self.released then return end
	InitGlow(self)
	Pieces.SetGlowMix(self, ...)
end

local tint = {}

--[[
Light running inside the lines, as inside Blizzard's chosen tabs: each
piece's light tier (a core at the line's inner side with a long, faint
tail, Shadows.tga), tinted with a colour token and added over the line's
inner side. It follows chamfers and sharp corners. It leaves join corners
out: where a wall meets one (a tab's wall turning into the rail), the wall's
light narrows to a wedge (Rails.tga). It does the same where
the line runs through a corner into another box's line.
]]
function Box:SetLight(shown, token)
	shown = shown == true
	if shown == (self.lightShown == true) and (not token or token == self.lightToken) then return end
	self.lightShown = shown
	if token then self.lightToken = token end
	if self.released then return end
	if self.opts.lines == false then error("FramesUI: light runs inside the lines: not on a box with lines = false", 2) end
	-- Lights placed once stay placed (Apply moves them); a toggle only tints.
	if self.lights then self:TintLight() else self:ApplyLight() end
end

-- Whether the piece under an outline key carries light: not a join corner,
-- nor a corner the line runs through into another box's (the light fades
-- before both on a foot).
function Box:Lit(key)
	local corner = key:match("^corner%.(%a+)$")
	if not corner then return true end
	local style = CornerStyle(self.opts, corner)
	return not (IsJoin(style) or style == "through")
end

-- An edge's ends: the corner at each and the foot's name for that end.
local EDGE_ENDS = {
	top = { { "tl", "w" }, { "tr", "e" } }, bottom = { { "bl", "w" }, { "br", "e" } },
	left = { { "tl", "n" }, { "bl", "s" } }, right = { { "tr", "n" }, { "br", "s" } },
}
-- Where a foot sits on its edge: the corner of the edge it shares.
local FOOT_POINTS = { n = "TOPLEFT", s = "BOTTOMLEFT", w = "TOPLEFT", e = "TOPRIGHT" }
local FOOT_TRIM = { n = "top", s = "bottom", w = "left", e = "right" }

-- How far a foot's edge piece runs on past where a join's would start: a
-- whole cell beside a "through" corner, nothing beside a join.
local function Skip(box, corner, size)
	return CornerStyle(box.opts, corner) == "through" and size or 0
end

--[[
Reserve up to 20 texels per foot. On short edges share the available
span between the feet and omit the straight light when they fill it.
A foot at a "through" corner starts where a chamfered join's would: the
edge piece runs on through the corner's cell into the box it joins, and
the light fades before that box's line.
]]
local function PlaceFeet(box, edge, part, size, placed)
	local ends = EDGE_ENDS[edge]
	local count, skipped = 0, 0
	for _, ending in ipairs(ends) do
		if not box:Lit("corner." .. ending[1]) then
			count = count + 1
			skipped = skipped + Skip(box, ending[1], size)
		end
	end
	if count == 0 then return nil, true end
	box.feet = true

	local vertical = edge == "left" or edge == "right"
	local start, finish = box:EdgeSpan(edge, size)
	-- The host's length along the edge: the caller's metrics, if they have it.
	local metrics, extent = box.metrics, nil
	box.measuresHost = box.measuresHost or not (metrics and (vertical and metrics.height or metrics.width))
	if vertical then
		extent = metrics and metrics.height or box.host:GetHeight()
	else
		extent = metrics and metrics.width or box.host:GetWidth()
	end
	local span = extent - start - finish - skipped
	if span <= 0 then return nil, false end
	local length = math.min(20 * part.texel, span / count)
	if not box.trims then box.trims = {} end
	local trim = box.trims[edge]
	if not trim then
		trim = {}
		box.trims[edge] = trim
	end
	trim.top, trim.bottom, trim.left, trim.right = nil, nil, nil, nil
	for _, ending in ipairs(ends) do
		local corner, side = ending[1], ending[2]
		if not box:Lit("corner." .. corner) then
			local skip = Skip(box, corner, size)
			trim[FOOT_TRIM[side]] = skip + length
			local key = "foot." .. edge .. "." .. side
			local light = Owned(box, box.lights, key, "light")
			Pieces.SetRail(light, "light." .. key)
			-- A chamfered join has two more texels before the line turns.
			local style = CornerStyle(box.opts, corner)
			local tip = (style == "joinChamfer" or style == "through") and 2 * part.texel or 0
			local out = tip - skip
			local x = side == "w" and -out or side == "e" and out or 0
			local y = side == "s" and -out or side == "n" and out or 0
			local point = FOOT_POINTS[side]
			light:ClearAllPoints()
			light:SetPoint(point, part.target, point, x, y)
			light:SetSize(vertical and size or length + tip, vertical and length + tip or size)
			placed[key] = true
		end
	end
	return trim, span > count * length
end

function Box:ApplyLight()
	if not self.lightShown and not self.lights then return end
	if not self.lights then self.lights, self.lightPlaced = {}, {} end
	local size = self.size
	local placed = self.lightPlaced
	for key in pairs(placed) do placed[key] = nil end
	self.measuresHost, self.feet = false, false
	for key, part in pairs(self:Outline()) do
		if self:Lit(key) then
			local edge = key:match("^edge%.(%a+)$")
			local trim, draw = nil, true
			if edge then trim, draw = PlaceFeet(self, edge, part, size, placed) end
			if draw then
				local light = Owned(self, self.lights, key, "light")
				Pieces.SetShadow(light, "light", part.name)
				Pieces.PlacePart(light, part, trim)
				placed[key] = true
			end
		end
	end
	for key, light in pairs(self.lights) do
		if placed[key] then light:SetBlendMode("ADD") end
		light:SetShown(self.shown ~= false and placed[key] == true)
	end
	self:TintLight()
end

function Box:TintLight()
	local color = self.context:Color(self.lightToken or "accent")
	tint[1], tint[2], tint[3] = color[1], color[2], color[3]
	tint[4] = self.lightShown and (color[4] or 1) or 0
	Paint(self, "light", tint, "writeLight")
end

function Box:ApplyColors()
	local context, raw = self.context, self.raw or NONE
	if self.opts.lines == false then
		-- No lines to colour.
	elseif raw.border then
		local color = raw.border
		Writer(self, "writeBorder")(color[1], color[2], color[3], color[4])
	else
		Paint(self, "border", context:Color(self.borderToken), "writeBorder")
	end
	if raw.fill then
		local color = raw.fill
		Writer(self, "writeFill")(color[1], color[2], color[3], color[4])
	elseif self.fillToken then
		Paint(self, "fill", context:Color(self.fillToken), "writeFill")
	end
end

-- New fill and line colours (tokens or colour tables), animated where motion
-- is on. fill false keeps the current fill token. Ends a raw colour.
function Box:SetColors(fill, border)
	local raw = self.raw or NONE
	if (not fill or (fill == self.fillToken and not raw.fill))
		and (not border or (border == self.borderToken and not raw.border)) then return end
	if fill then
		self.fillToken = fill
		if self.raw then self.raw.fill = nil end
	end
	if border then
		self.borderToken = border
		if self.raw then self.raw.border = nil end
	end
	if self.released then return end
	if fill and not self.fill then self:ApplyFill(self.size, self.texel) end
	self:ApplyColors()
end

--[[
Raw colours: r, g, b, a straight onto the lines' or the fill's vertex
colours, as the client hands them out (secret in combat): no token,
comparison, clamp or Motion. They stay over theme changes until SetColors
sets a token for that part. Use them on an instant box: a running colour
tween would write over them.
]]
local function SetRaw(box, part, writer, r, g, b, a)
	if not box.raw then box.raw, box.rawColors = {}, {} end
	local color = box.rawColors[part]
	if not color then
		color = {}
		box.rawColors[part] = color
	end
	color[1], color[2], color[3], color[4] = r, g, b, a
	box.raw[part] = color
	Writer(box, writer)(r, g, b, a)
end

function Box:SetBorderColorRGBA(r, g, b, a)
	SetRaw(self, "border", "writeBorder", r, g, b, a)
end

function Box:SetFillColorRGBA(r, g, b, a)
	SetRaw(self, "fill", "writeFill", r, g, b, a)
end

function Box:SetShown(shown)
	if (shown ~= false) == (self.shown ~= false) then return end
	self:ShowPieces(shown)
end

-- Shows or hides every piece the box draws.
function Box:ShowPieces(shown)
	self.shown = shown
	if not shown then self:SetHoverHalo(false) end
	for key, texture in pairs(self.corners) do texture:SetShown(shown and Drawn(CornerStyle(self.opts, key))) end
	for key, texture in pairs(self.edges) do texture:SetShown(shown and EdgeShown(self.opts, key)) end
	for key, texture in pairs(self.shadows or NONE) do texture:SetShown(shown and self.shadowShown[key]) end
	for key, texture in pairs(self.glows or NONE) do texture:SetShown(shown and self.outline[key] ~= nil) end
	if self.innerGlow then
		self.innerGlow.shown = shown
		for key, texture in pairs(self.innerGlow.glows) do texture:SetShown(shown and self.outline[key] ~= nil) end
	end
	for key, texture in pairs(self.lights or NONE) do
		texture:SetShown(shown and self.lightPlaced[key] == true)
	end
	for key, texture in pairs(self.insets or NONE) do
		texture:SetShown(shown and self.opts.inset and self.outline[key] ~= nil or false)
	end
	if self.fill then self.fill:SetShown(shown and self.fillToken ~= false) end
	for key, notch in pairs(self.notches or NONE) do notch:SetShown(shown and self.notched[key] and self.fillToken ~= false) end
end

function Box:Release()
	if self.released then return end
	self:SetShown(false)
	self.released = true
	self.context:Unregister(self)
end

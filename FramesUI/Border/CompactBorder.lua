local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
The compact border on a caller's frame: an Icon.Compact's four chamfered
corners (and its edges above two cells), for a frame the library must not
size or measure, such as a native aura button. It makes no frame, never
calls SetSize on a frame, and never measures: the caller gives the size
and borderSize (UI:BorderSize, measured out of combat).

	local border = UI:CompactBorder(button.ufCover, {
		anchor = button,                 -- the region the pieces line up with (default: the holder)
		size = 24,                       -- or width = 24, height = 18
		borderSize = cell,               -- required: the border never measures
		color = "border",                -- the lines' first colour: a token or { r, g, b, a }
		tint = false,                    -- after setup the library never touches the pieces
		glow = "accent",                 -- optional glow pieces, blended ADD: a token, a colour or true
		fill = "panel",                  -- optional fill inside the inset
	})
	local lines, glows, fill = border:GetTextures()  -- e.g. for the engine's dispel tint
	border:Resize(32, 32)            -- a new size on the same pieces (and borderSize, after a scale change)

The holder holds the pieces: give it the frame that must draw them, such
as a cover above a cooldown swipe. Lines draw on its OVERLAY layer (or
opts.layer), glow on ARTWORK, the fill on BACKGROUND. Up to two cells the
four corners meet without overlapping; a side longer than two cells adds
its two edges.

tint = false hands the pieces to the caller (the engine's PreserveAsset
tint, say): the border sets their art, points and first colour once, and
afterwards never calls SetVertexColor, Show or Hide on them; ApplyColor,
SetColor, SetColorRGBA, SetGlowColor and SetShown then raise an error.
Toggle the holder instead. Otherwise those restyle it; it follows no theme
change on its own: its owner calls ApplyColor.
]]
local CompactBorder = FUI.Class:Extend("CompactBorder")
FUI.Widgets.CompactBorder = CompactBorder

local TEXELS = 14
-- Each corner: its piece, its point, and whether its quarter starts from
-- the cell's right and bottom texels.
local CORNERS = {
	{ "chamfer.tl", "TOPLEFT" },
	{ "chamfer.tr", "TOPRIGHT", true },
	{ "chamfer.bl", "BOTTOMLEFT", false, true },
	{ "chamfer.br", "BOTTOMRIGHT", true, true },
}
-- The edges, as a Box's: their strip, whether they run across, and their
-- points with offsets in cells.
local EDGES = {
	{ "top", true, "TOPLEFT", 1, 0, "TOPRIGHT", -1, -1 },
	{ "bottom", true, "BOTTOMLEFT", 1, 1, "BOTTOMRIGHT", -1, 0 },
	{ "left", false, "TOPLEFT", 0, -1, "BOTTOMLEFT", 1, 1 },
	{ "right", false, "TOPRIGHT", -1, -1, "BOTTOMRIGHT", 0, 1 },
}

-- A corner's glow: its quarter of the glow cell, with the glow's reach
-- outwards. Inwards the line goes on, so it stops where the quarter does:
-- an edge's glow or the next corner's carries on, as with a Box's clipped
-- shadow cells.
local function PlaceCornerGlow(piece, corner, anchor, left, top, texelsX, texelsY, texel)
	local reach = FUI.Atlas.pad
	local right, bottom = corner[3], corner[4]
	FUI.Pieces.SetShadowPart(piece, "glow", corner[1],
		right and left or -reach, right and TEXELS + reach or texelsX,
		bottom and top or -reach, bottom and TEXELS + reach or texelsY)
	piece:ClearAllPoints()
	piece:SetPoint(corner[2], anchor, corner[2], (right and reach or -reach) * texel, (bottom and -reach or reach) * texel)
	piece:SetSize((texelsX + reach) * texel, (texelsY + reach) * texel)
end

-- An edge the size has no room for draws nothing: both its points on one
-- spot, with no Hide, so a tint = false border can fold it too.
local function Fold(texture, anchor)
	texture:ClearAllPoints()
	texture:SetPoint("TOPLEFT", anchor, "TOPLEFT")
	texture:SetPoint("BOTTOMRIGHT", anchor, "TOPLEFT")
end

function CompactBorder:New(context, holder, opts)
	opts = opts or {}
	local cell = opts.borderSize
	assert(type(cell) == "number", "FramesUI: a compact border needs borderSize (UI:BorderSize, measured by the caller)")
	local width, height = opts.width or opts.size, opts.height or opts.size
	assert(type(width) == "number" and type(height) == "number", "FramesUI: a compact border needs size, or width and height")
	local border = setmetatable({
		context = context, holder = holder, opts = opts, tint = opts.tint ~= false,
		lines = {}, corners = {}, token = opts.color or "border", anchor = opts.anchor or holder,
		lineColor = {},
	}, self)
	if opts.glow then
		border.glows, border.glowColor = {}, {}
		border.glowOpacity = context.theme.glow.opacity
	end
	border.lineColor[1], border.lineColor[2], border.lineColor[3], border.lineColor[4] = context:ColorRGBA(border.token)
	if border.glows then
		local color = border.glowColor
		color[1], color[2], color[3] = context:ColorRGBA(opts.glow == true and "accent" or opts.glow)
	end
	border:Resize(width, height, cell)
	if opts.fill then
		local fill = holder:CreateTexture(nil, "BACKGROUND")
		fill:SetColorTexture(1, 1, 1, 1)
		fill:SetVertexColor(context:ColorRGBA(opts.fill))
		border.fill = fill
		border:PlaceFill()
	end
	return border
end

-- A new piece, coloured as the border's others are.
local function Line(border, layer)
	local texture = border.holder:CreateTexture(nil, layer)
	local color = border.lineColor
	texture:SetVertexColor(color[1], color[2], color[3], color[4])
	if border.shown == false then texture:Hide() end
	border.lines[#border.lines + 1] = texture
	return texture
end

local function Glow(border, index)
	local piece = border.holder:CreateTexture(nil, "ARTWORK")
	local color = border.glowColor
	piece:SetBlendMode("ADD")
	piece:SetVertexColor(color[1], color[2], color[3], border.glowOpacity)
	if border.shown == false then piece:Hide() end
	border.glows[index] = piece
	return piece
end

--[[
A new size, and a new borderSize when the scale changed (the same one when
left out), on the pieces the border has: the corners crop to their quarter
again, and the edges fold to nothing up to two cells. An edge is made the
first time a side grows past two cells and is kept: a tint = false border's
caller takes its pieces from GetTextures again after a resize. The same
size again makes no client call.
]]
function CompactBorder:Resize(width, height, borderSize)
	local cell = borderSize or self.cell
	if width == self.width and height == self.height and cell == self.cell then return end
	self.width, self.height, self.cell = width, height, cell
	local anchor, layer, texel = self.anchor, self.opts.layer or "OVERLAY", cell / TEXELS
	-- A corner's part of the frame along each axis, and its texels of the cell.
	local partX, partY = math.min(width / 2, cell), math.min(height / 2, cell)
	local texelsX, texelsY = partX / texel, partY / texel
	for index, corner in ipairs(CORNERS) do
		local texture = self.corners[index]
		if not texture then
			texture = Line(self, layer)
			self.corners[index] = texture
			if self.glows then Glow(self, index) end
		end
		local left = corner[3] and TEXELS - texelsX or 0
		local top = corner[4] and TEXELS - texelsY or 0
		FUI.Pieces.SetRailPart(texture, corner[1], left, left + texelsX, top, top + texelsY)
		texture:SetPoint(corner[2], anchor, corner[2])
		texture:SetSize(partX, partY)
		if self.glows then
			PlaceCornerGlow(self.glows[index], corner, anchor, left, top, texelsX, texelsY, texel)
		end
	end
	for index, edge in ipairs(EDGES) do
		local fits = (edge[2] and width or height) > 2 * cell
		local texture = self.edges and self.edges[index]
		local made = fits and not texture
		if made then
			self.edges = self.edges or {}
			texture = Line(self, layer)
			FUI.Pieces.SetStrip(texture, edge[1])
			self.edges[index] = texture
			if self.glows then
				FUI.Pieces.SetShadow(Glow(self, #self.glows + 1), "glow", FUI.Pieces.StripShadow(edge[1]))
				self.edgeGlows = self.edgeGlows or {}
				self.edgeGlows[index] = self.glows[#self.glows]
			end
		end
		local glow = self.edgeGlows and self.edgeGlows[index]
		if fits then
			if not made then texture:ClearAllPoints() end
			texture:SetPoint("TOPLEFT", anchor, edge[3], edge[4] * cell, edge[5] * cell)
			texture:SetPoint("BOTTOMRIGHT", anchor, edge[6], edge[7] * cell, edge[8] * cell)
			if glow then FUI.Pieces.PlaceShadow(glow, texture, texel) end
		elseif texture then
			Fold(texture, anchor)
			if glow then Fold(glow, anchor) end
		end
	end
	if self.fill then self:PlaceFill() end
end

function CompactBorder:PlaceFill()
	local inset = self.context.theme.border.inset * self.cell / TEXELS
	local fill, anchor = self.fill, self.anchor
	fill:ClearAllPoints()
	fill:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
	fill:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
end

-- The line pieces (corners, then edges), the glow pieces or nil, and the
-- fill or nil: the border's own tables, to read, not to change.
function CompactBorder:GetTextures()
	return self.lines, self.glows, self.fill
end

-- Kept (also a secret colour, never compared) for the edges a resize makes.
function CompactBorder:WriteColor(r, g, b, a)
	local color = self.lineColor
	color[1], color[2], color[3], color[4] = r, g, b, a
	for _, line in ipairs(self.lines) do line:SetVertexColor(r, g, b, a) end
end

local function CheckTint(border, method)
	if not border.tint then error("FramesUI: " .. method .. " on a tint = false compact border: toggle or tint its holder", 3) end
end

-- Writes the lines' colour token (this one, or the current one) again.
function CompactBorder:ApplyColor(token)
	CheckTint(self, "ApplyColor")
	if token then self.token = token end
	self:WriteColor(self.context:ColorRGBA(self.token or "border"))
end

function CompactBorder:SetColor(token)
	CheckTint(self, "SetColor")
	if not token or token == self.token then return end
	self:ApplyColor(token)
end

-- A raw colour, also a secret one: no token or comparison.
function CompactBorder:SetColorRGBA(r, g, b, a)
	CheckTint(self, "SetColorRGBA")
	self.token = nil
	self:WriteColor(r, g, b, a)
end

-- One alpha per texture (see Pieces' glow notes): the opacity goes in as
-- the vertex alpha instead of a, which may be secret.
function CompactBorder:WriteGlow(r, g, b)
	local color = self.glowColor
	color[1], color[2], color[3] = r, g, b
	for _, piece in ipairs(self.glows) do piece:SetVertexColor(r, g, b, self.glowOpacity) end
end

function CompactBorder:SetGlowColor(r, g, b)
	CheckTint(self, "SetGlowColor")
	if not self.glows then return end
	self:WriteGlow(r, g, b)
end

function CompactBorder:SetShown(shown)
	CheckTint(self, "SetShown")
	shown = shown ~= false
	if shown == (self.shown ~= false) then return end
	self.shown = shown
	for _, line in ipairs(self.lines) do line:SetShown(shown) end
	if self.glows then
		for _, piece in ipairs(self.glows) do piece:SetShown(shown) end
	end
	if self.fill then self.fill:SetShown(shown) end
end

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
local function CornerGlow(border, corner, anchor, left, top, texelsX, texelsY, texel)
	local reach = FUI.Atlas.pad
	local right, bottom = corner[3], corner[4]
	local piece = border.holder:CreateTexture(nil, "ARTWORK")
	FUI.Pieces.SetShadowPart(piece, "glow", corner[1],
		right and left or -reach, right and TEXELS + reach or texelsX,
		bottom and top or -reach, bottom and TEXELS + reach or texelsY)
	piece:SetPoint(corner[2], anchor, corner[2], (right and reach or -reach) * texel, (bottom and -reach or reach) * texel)
	piece:SetSize((texelsX + reach) * texel, (texelsY + reach) * texel)
	return piece
end

function CompactBorder:New(context, holder, opts)
	opts = opts or {}
	local cell = opts.borderSize
	assert(type(cell) == "number", "FramesUI: a compact border needs borderSize (UI:BorderSize, measured by the caller)")
	local width, height = opts.width or opts.size, opts.height or opts.size
	assert(type(width) == "number" and type(height) == "number", "FramesUI: a compact border needs size, or width and height")
	local border = setmetatable({
		context = context, holder = holder, opts = opts, tint = opts.tint ~= false,
		lines = {}, corners = {}, token = opts.color or "border",
	}, self)
	local anchor = opts.anchor or holder
	local layer = opts.layer or "OVERLAY"
	local texel = cell / TEXELS
	if opts.glow then border.glows = {} end
	-- A corner's part of the frame along each axis, and its texels of the cell.
	local partX, partY = math.min(width / 2, cell), math.min(height / 2, cell)
	local texelsX, texelsY = partX / texel, partY / texel
	for index, corner in ipairs(CORNERS) do
		local texture = holder:CreateTexture(nil, layer)
		local left = corner[3] and TEXELS - texelsX or 0
		local top = corner[4] and TEXELS - texelsY or 0
		FUI.Pieces.SetRailPart(texture, corner[1], left, left + texelsX, top, top + texelsY)
		texture:SetPoint(corner[2], anchor, corner[2])
		texture:SetSize(partX, partY)
		border.corners[index] = texture
		border.lines[index] = texture
		if border.glows then
			border.glows[index] = CornerGlow(border, corner, anchor, left, top, texelsX, texelsY, texel)
		end
	end
	for _, edge in ipairs(EDGES) do
		if (edge[2] and width or height) > 2 * cell then
			local texture = holder:CreateTexture(nil, layer)
			FUI.Pieces.SetStrip(texture, edge[1])
			texture:SetPoint("TOPLEFT", anchor, edge[3], edge[4] * cell, edge[5] * cell)
			texture:SetPoint("BOTTOMRIGHT", anchor, edge[6], edge[7] * cell, edge[8] * cell)
			border.edges = border.edges or {}
			border.edges[#border.edges + 1] = texture
			border.lines[#border.lines + 1] = texture
			if border.glows then
				local piece = holder:CreateTexture(nil, "ARTWORK")
				FUI.Pieces.SetShadow(piece, "glow", FUI.Pieces.StripShadow(edge[1]))
				FUI.Pieces.PlaceShadow(piece, texture, texel)
				border.glows[#border.glows + 1] = piece
			end
		end
	end
	if border.glows then
		border.glowOpacity = context.theme.glow.opacity
		local r, g, b, a = context:ColorRGBA(opts.glow == true and "accent" or opts.glow)
		for _, piece in ipairs(border.glows) do piece:SetBlendMode("ADD") end
		border:WriteGlow(r, g, b, a)
	end
	if opts.fill then
		local inset = context.theme.border.inset * texel
		local fill = holder:CreateTexture(nil, "BACKGROUND")
		fill:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
		fill:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
		fill:SetColorTexture(1, 1, 1, 1)
		fill:SetVertexColor(context:ColorRGBA(opts.fill))
		border.fill = fill
	end
	border:WriteColor(context:ColorRGBA(border.token))
	return border
end

-- The line pieces (corners, then edges), the glow pieces or nil, and the
-- fill or nil: the border's own tables, to read, not to change.
function CompactBorder:GetTextures()
	return self.lines, self.glows, self.fill
end

function CompactBorder:WriteColor(r, g, b, a)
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

-- One alpha per texture (see Pieces' glow notes): the opacity replaces a,
-- which may be secret.
function CompactBorder:WriteGlow(r, g, b, a)
	for _, piece in ipairs(self.glows) do
		piece:SetVertexColor(r, g, b, a)
		piece:SetAlpha(self.glowOpacity)
	end
end

function CompactBorder:SetGlowColor(r, g, b, a)
	CheckTint(self, "SetGlowColor")
	if not self.glows then return end
	self:WriteGlow(r, g, b, a)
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

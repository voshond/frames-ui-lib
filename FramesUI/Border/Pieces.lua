local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Texture pieces of the border, all from Art/Rails.tga and Art/Shadows.tga,
and the glyphs of Art/Icons.tga (see scripts/generate-art.lua). A piece is one 14 texel cell drawn
size x size at its anchor, its line 2.5 texels inside its outer edge, as in
Blizzard's tooltip border.

The border is drawn on whole pixels: each texel covers a whole number of
physical pixels (Pieces.Metrics), so lines never fall between two pixels.
]]
local Pieces = {}
FUI.Pieces = Pieces

local TEXELS = 14

-- Straight strips: their atlas line, and whether they run horizontally.
local STRIPS = {
	top = { name = "strip.h3", horizontal = true },
	bottom = { name = "strip.h12", horizontal = true },
	left = { name = "strip.v3" },
	right = { name = "strip.v12" },
	-- Rails: the line at texel 3, like top and left edges.
	h = { name = "strip.h3", horizontal = true },
	v = { name = "strip.v3" },
}
Pieces.STRIPS = STRIPS

--[[
Layers. The box's outer shadow, fill and hover wash stay on the host, under
its content. Everything on `top` goes on the host's overlay frame, above
its content, as unit-frames lifts its borders: a bar or an icon inside a
box never covers the line or shows a shadow over it.
]]
Pieces.LAYERS = {
	shadow = { "BACKGROUND", -8 },
	fill = { "BACKGROUND", -7 },
	wash = { "BACKGROUND", -5 },
	inset = { "BORDER", -3, top = true },
	railShadow = { "BORDER", -2, top = true },
	line = { "BORDER", 0, top = true },
	-- Over the line, so a chamfer's darker inner step and the line's halo
	-- don't cut dark spots into it. It starts past the line's own texels,
	-- so the line stays crisp.
	light = { "BORDER", 1, top = true },
	glow = { "BORDER", 1, top = true },
	overlay = { "BORDER", 2, top = true },
}

-- How far above its host the overlay frame sits, at least.
local OVERLAY_LEVELS = 10
Pieces.OVERLAY_LEVELS = OVERLAY_LEVELS
local overlays = setmetatable({}, { __mode = "k" })

-- The client's highest frame level.
local MAX_LEVEL = 10000
-- frame -> the highest level reported inside it (RaiseAbove).
local reached = setmetatable({}, { __mode = "k" })

--[[
Keeps a host's lines above everything inside it, however deep its frame
levels go (a ScrollArea's rows, a pinned header, the overlays of boxes
inside), without ever walking a frame's children: what is inside reports
upwards. RaiseAbove(frame, reach) tells every frame up `frame`'s parent
chain that something inside reaches `frame`'s level plus `reach`; each
overlay on the way moves above it if it isn't already. It costs the depth of
the tree, not the number of frames in it.

Overlays report themselves when made; widgets report once built, with
Widget.REACH for the frames they lift inside themselves; content that
changes its level later reports again (NavList's pinned header).
]]
function Pieces.RaiseAbove(frame, reach)
	if not (frame and frame.GetFrameLevel and frame.GetParent) then return end
	local level = (frame:GetFrameLevel() or 0) + (reach or 0)
	local own = overlays[frame]
	if own then level = math.max(level, own:GetFrameLevel()) end
	local parent = frame:GetParent()
	while parent do
		if (reached[parent] or -1) < level then reached[parent] = level end
		local overlay = overlays[parent]
		if overlay and overlay ~= frame then
			if overlay:GetFrameLevel() <= level then overlay:SetFrameLevel(math.min(MAX_LEVEL, level + 1)) end
			level = math.max(level, overlay:GetFrameLevel())
		end
		parent = parent:GetParent()
	end
end

-- The frame a host's border lines draw on, above the host's content: at
-- least OVERLAY_LEVELS over the host, and above what was reported inside it
-- before the overlay was made.
function Pieces.Overlay(host)
	local overlay = overlays[host]
	local level = host:GetFrameLevel() + OVERLAY_LEVELS
	if not overlay then
		overlay = CreateFrame("Frame", nil, host)
		overlay:SetAllPoints(host)
		overlays[host] = overlay
		if reached[host] and reached[host] >= level then level = reached[host] + 1 end
		overlay:SetFrameLevel(math.min(MAX_LEVEL, level))
		-- The boxes around this one stay above it.
		Pieces.RaiseAbove(overlay)
	elseif overlay:GetFrameLevel() < level then
		overlay:SetFrameLevel(math.min(MAX_LEVEL, level))
	end
	return overlay
end

--[[
overlay (a box's or rail's opts.overlay) says where layers marked `top` go:

- nil or true: the host's overlay frame (Pieces.Overlay), made and levelled
  here.
- false: the host itself, in its OVERLAY draw layer (same sublevels). One
  frame less, for a host whose content is only its own textures under
  OVERLAY (an aura icon): child frames of the host would draw over the lines.
- a frame: the caller's own overlay, made and levelled by the caller above
  the host's content. The library then makes and re-levels no frame: one
  frame less per box, and no level work on apply (unit frames).
]]
function Pieces.Texture(host, layer, overlay)
	local spec = Pieces.LAYERS[layer]
	local parent, drawLayer = host, spec[1]
	if spec.top then
		if overlay == false then
			drawLayer = "OVERLAY"
		elseif Pieces.OwnsOverlay(overlay) then
			parent = Pieces.Overlay(host)
		else
			parent = overlay
		end
	end
	-- The sublevel with it: one client call less than SetDrawLayer after.
	local texture = parent:CreateTexture(nil, drawLayer, nil, spec[2])
	return texture
end

-- Whether the library makes and levels the overlay frame for this option.
function Pieces.OwnsOverlay(overlay)
	return overlay == nil or overlay == true
end

-- Moves a texture made with Pieces.Texture to another layer.
function Pieces.SetLayer(texture, layer)
	local spec = Pieces.LAYERS[layer]
	texture:SetDrawLayer(spec[1], spec[2])
end

-- A button's bevelled background (Art/Fill.tga): tint it with SetVertexColor.
-- top and bottom crop it (0..1), for a part shorter than the whole fill.
function Pieces.SetFill(texture, top, bottom)
	local fill = FUI.Atlas.fill
	local middle = fill.width / 2
	texture:SetTexture(FUI:Media(fill.file))
	texture:SetTexCoord((middle - 1) / fill.width, (middle + 1) / fill.width, top or 0, bottom or 1)
end

--[[
A bar's fill: the client texture at `file` (theme.progress.texture), or
a flat white without one. Tint it with SetVertexColor.
]]
function Pieces.SetGrain(texture, file)
	if file then
		texture:SetTexture(file)
		texture:SetTexCoord(0, 1, 0, 1)
	else
		texture:SetColorTexture(1, 1, 1, 1)
	end
end

-- One physical pixel in the region's units.
local function PixelUnit(region, scale)
	return FUI.Pixel.Unit(region, scale)
end

--[[
The drawn size of a border on `region` for a nominal size in UI units: the
nearest whole number of physical pixels per texel (at least one), times
the cell's 14 texels. Returns the size and one texel, in the region's units.
scale: the region's effective scale, if the caller knows it.
]]
function Pieces.Metrics(region, nominal, scale)
	local unit = PixelUnit(region, scale)
	local pixels = math.max(1, math.floor(nominal / TEXELS / unit + 0.5))
	local texel = pixels * unit
	return TEXELS * texel, texel
end

--[[
Whether the values differ from the ones stored in signature, which then
holds them. Allocates nothing: Box and Rail skip an Apply whose metrics,
shape, options and theme are all unchanged. signature.n = nil forces the
next one to count as changed.
]]
local NIL = {}

function Pieces.Changed(signature, ...)
	local count = select("#", ...)
	local changed = signature.n ~= count
	for index = 1, count do
		-- No holes: a value that turns non-nil later never grows the table.
		local value = select(index, ...)
		if value == nil then value = NIL end
		if signature[index] ~= value then
			signature[index] = value
			changed = true
		end
	end
	signature.n = count
	return changed
end

local function AtlasCoords(file, cell, crop, span)
	local column, row = cell[1], cell[2]
	local left = (column * span + crop) / file.width
	local right = ((column + 1) * span - crop) / file.width
	local top = (row * span + crop) / file.height
	local bottom = ((row + 1) * span - crop) / file.height
	return left, right, top, bottom
end

--[[
Texture -> the atlas cell it shows. Each cell is a table of its own, so a
texture set to the same piece again keeps its art: Box:Apply sets every
piece on every restyle. Only SetRail and SetShadow draw the textures they
are given.
]]
local drawn = setmetatable({}, { __mode = "k" })

--[[
A line piece ("chamfer.tl", "corner.tl", "tee.h3.s", ...). Sampled nearest:
each texel is whole pixels, so filtering only blurs. With linear filtering a
tee's stem blended into the hole it leaves over its base line, and the base
line's dark halo showed through at the junction.
]]
function Pieces.SetRail(texture, name)
	local rails = FUI.Atlas.rails
	local cell = rails.pieces[name]
	if not cell then error("FramesUI: no border piece " .. tostring(name), 2) end
	if drawn[texture] == cell then return end
	drawn[texture] = cell
	texture:SetTexture(FUI:Media(rails.file), "CLAMP", "CLAMP", "NEAREST")
	texture:SetTexCoord(AtlasCoords(rails, cell, FUI.Atlas.crop, FUI.Atlas.cell))
end

--[[
Columns `left` to `right` (texels of the 14 a piece draws) of a line
piece: one part of a junction whose arms take different colours. Rows
`top` to `bottom` crop it the same way (all 14 by default): a compact
Icon's corner shows only its quarter of the icon.
]]
function Pieces.SetRailPart(texture, name, left, right, top, bottom)
	local rails, Atlas = FUI.Atlas.rails, FUI.Atlas
	local cell = rails.pieces[name]
	if not cell then error("FramesUI: no border piece " .. tostring(name), 2) end
	drawn[texture] = nil
	texture:SetTexture(FUI:Media(rails.file), "CLAMP", "CLAMP", "NEAREST")
	local x, y = cell[1] * Atlas.cell + Atlas.crop, cell[2] * Atlas.cell + Atlas.crop
	texture:SetTexCoord((x + left) / rails.width, (x + right) / rails.width,
		(y + (top or 0)) / rails.height, (y + (bottom or TEXELS)) / rails.height)
end

-- A straight line of `kind` ("top", "bottom", "left", "right", "h", "v").
-- Its cell is the same along its whole length, so it stretches.
-- suffix picks a variant (".shine", ".solid", ".shine.solid").
function Pieces.SetStrip(texture, kind, suffix)
	Pieces.SetRail(texture, STRIPS[kind].name .. (suffix or ""))
end

-- Shadow texture -> the bounds of its quad in its piece's cell, in texels.
local shadowBounds = setmetatable({}, { __mode = "k" })
-- Shadow cell -> its bounds, worked out once and shared (read only).
local cellBounds = setmetatable({}, { __mode = "k" })

--[[
The shadow (or glow) of a piece or strip in a tier ("inner", "outer",
"glow"). The art is the piece's cell grown by the shadow padding; where the
line continues into the next piece the quad stops at the cell's edge, and
the next piece's shadow carries on. The art itself runs on past that edge,
so filtering never dims the seam.
]]
function Pieces.SetShadow(texture, tier, name)
	local Atlas = FUI.Atlas
	local shadows = Atlas.shadows
	local cells = shadows.tiers[tier]
	if not cells then error("FramesUI: no shadow tier " .. tostring(tier), 2) end
	local cell = cells[name]
	if not cell then error("FramesUI: no shadow for " .. tostring(name), 2) end
	if drawn[texture] == cell then return end
	local pad = Atlas.pad
	local bounds = cellBounds[cell]
	if not bounds then
		local clip, near, far = cell[3], Atlas.crop, Atlas.cell - Atlas.crop
		bounds = {
			left = clip:find("W") and near or near - pad,
			right = clip:find("E") and far or far + pad,
			top = clip:find("N") and near or near - pad,
			bottom = clip:find("S") and far or far + pad,
		}
		cellBounds[cell] = bounds
	end
	shadowBounds[texture] = bounds
	drawn[texture] = cell
	local span = Atlas.cell + 2 * pad
	local x, y = cell[1] * span + pad, cell[2] * span + pad
	texture:SetTexture(FUI:Media(shadows.file))
	texture:SetTexCoord((x + bounds.left) / shadows.width, (x + bounds.right) / shadows.width,
		(y + bounds.top) / shadows.height, (y + bounds.bottom) / shadows.height)
end

--[[
Texels `left` to `right` and `top` to `bottom` of a piece's shadow (or
glow), counted from the piece's cell as SetRailPart counts them: below 0 or
above 14 reaches into the shadow's padding. A compact border's corner glow
shows only its quarter, with its outer padding.
]]
function Pieces.SetShadowPart(texture, tier, name, left, right, top, bottom)
	local Atlas = FUI.Atlas
	local shadows = Atlas.shadows
	local cells = shadows.tiers[tier]
	if not cells then error("FramesUI: no shadow tier " .. tostring(tier), 2) end
	local cell = cells[name]
	if not cell then error("FramesUI: no shadow for " .. tostring(name), 2) end
	drawn[texture] = nil
	local pad = Atlas.pad
	local span = Atlas.cell + 2 * pad
	local x, y = cell[1] * span + pad + Atlas.crop, cell[2] * span + pad + Atlas.crop
	texture:SetTexture(FUI:Media(shadows.file))
	texture:SetTexCoord((x + left) / shadows.width, (x + right) / shadows.width,
		(y + top) / shadows.height, (y + bottom) / shadows.height)
end

-- The shadow of a strip kind.
function Pieces.StripShadow(kind)
	return STRIPS[kind].name
end

-- A bound at texel u of a piece, grown `reach` times around texel p (none:
-- not grown on that axis).
local function Grow(u, p, reach)
	if not p then return u end
	return p + reach * (u - p)
end

--[[
Anchors a shadow set with SetShadow around the piece or strip it belongs to.
trim: units to leave out at its ends ({ top =, bottom =, left =, right = }),
for a strip whose last cell another piece covers. reach: a whole number the
shadow is drawn that many times larger, around texel px across and py down
(the glow's reach steps, see Pieces.PlaceGlow); each texel of art is then
reach texels on screen, on whole texels when px and py are whole.
rect: where the piece is when no texture of its own marks it (a Box with
lines = false): its top left corner at target's rect.from point plus
rect.fx, rect.fy, and its bottom right at rect.to plus rect.tx, rect.ty.
]]
local NO_TRIM = {}

function Pieces.PlaceShadow(shadow, target, texel, trim, reach, px, py, rect)
	local Atlas = FUI.Atlas
	local bounds = shadowBounds[shadow]
	local near = Atlas.crop
	trim = trim or NO_TRIM
	reach = reach or 1
	local from, fx, fy, to, tx, ty = "TOPLEFT", 0, 0, "BOTTOMRIGHT", 0, 0
	if rect then from, fx, fy, to, tx, ty = rect.from, rect.fx, rect.fy, rect.to, rect.tx, rect.ty end
	local left, right = Grow(bounds.left - near, px, reach), Grow(bounds.right - near, px, reach)
	local top, bottom = Grow(bounds.top - near, py, reach), Grow(bounds.bottom - near, py, reach)
	shadow:ClearAllPoints()
	shadow:SetPoint("TOPLEFT", target, from, fx + left * texel + (trim.left or 0), fy - top * texel - (trim.top or 0))
	shadow:SetPoint("BOTTOMRIGHT", target, to,
		tx + (right - TEXELS) * texel - (trim.right or 0), ty + (TEXELS - bottom) * texel + (trim.bottom or 0))
end

-- PlaceShadow around an outline part ({ target =, name =, texel = }, and
-- a rect's fields when it has no texture of its own).
function Pieces.PlacePart(shadow, part, trim, reach, px, py)
	Pieces.PlaceShadow(shadow, part.target, part.texel, trim, reach, px, py, part.from and part)
end

-- A glyph of Art/Icons.tga ("check", "chevron", "close", "search", "grip",
-- "resize", "bullet"); white,
-- tint it with SetVertexColor.
function Pieces.SetIcon(texture, name)
	local icons = FUI.Atlas.icons
	local index = icons.glyphs[name]
	if not index then error("FramesUI: no icon " .. tostring(name), 2) end
	texture:SetTexture(FUI:Media(icons.file))
	texture:SetTexCoord(index * icons.cell / icons.width, (index + 1) * icons.cell / icons.width, 0, 1)
end

-- Stretch one half across the header so the fade runs the full width.
-- Keep the vertical coordinates intact so the peak stays on the rail.
-- Headers light from the left unless they ask for "center" or "right".
local HEADER_U = { center = { 0, 1 }, left = { 0.5, 1 }, right = { 1, 0.5 } }

function Pieces.SetHeaderBloomSide(texture, side)
	local u = HEADER_U[side or "left"]
	if not u then error("FramesUI: no header halo side " .. tostring(side), 2) end
	texture:SetTexCoord(u[1], u[2], 0, 1)
end

--[[
Light rising from an edge (Bloom and Beam, baked rising from the bottom),
turned with texture coordinates so it rises from `from`: "bottom"
(default), "top", "left" or "right". White, so tint it with
SetVertexColor; added, so it brightens what is under it. Coordinates are
the client's eight: top-left, bottom-left, top-right, bottom-right.
]]
local LIGHT_COORDS = {
	bottom = { 0, 0, 0, 1, 1, 0, 1, 1 },
	top = { 0, 1, 0, 0, 1, 1, 1, 0 },
	left = { 0, 1, 1, 1, 0, 0, 1, 0 },
	right = { 1, 0, 0, 0, 1, 1, 0, 1 },
}

local function SetLight(texture, from, art)
	local coords = LIGHT_COORDS[from or "bottom"]
	if not coords then error("FramesUI: no light edge " .. tostring(from), 2) end
	texture:SetTexture(FUI:Media(art.file))
	texture:SetBlendMode("ADD")
	texture:SetTexCoord(unpack(coords))
end

function Pieces.SetBloom(texture, from)
	SetLight(texture, from, FUI.Atlas.bloom)
end

function Pieces.SetBeam(texture, from, style)
	local art = style == "strong" and FUI.Atlas.beamStrong or FUI.Atlas.beam
	if style and style ~= "strong" then error("FramesUI: no beam style " .. tostring(style), 2) end
	SetLight(texture, from, art)
end

-- A baked symbol of Art/Symbols.tga (scripts/bake-symbols.lua) by its
-- manifest name, in a finish: "gold" (default) or "plain" (white, for
-- SetVertexColor). The cell is baked at four times its native 20 pixels,
-- so it is filtered like Blizzard's map tiles, which also show smaller.
function Pieces.SetSymbol(texture, name, finish)
	local symbols = FUI.Atlas.symbols
	local cells = symbols.finishes[finish or "gold"]
	if not cells then error("FramesUI: no symbol finish " .. tostring(finish), 2) end
	local cell = cells[name]
	if not cell then error("FramesUI: no symbol " .. tostring(name), 2) end
	local size = symbols.cell
	texture:SetTexture(FUI:Media(symbols.file), nil, nil, "TRILINEAR")
	texture:SetTexCoord(cell[1] * size / symbols.width, (cell[1] + 1) * size / symbols.width,
		cell[2] * size / symbols.height, (cell[2] + 1) * size / symbols.height)
end

--[[
A scroll bar's thumb, three-sliced from the "scroll_thumb" symbol (plain
finish) like Blizzard's minimal scroll bar: the round top end, a band of
the middle that stretches, the bottom end. Rows and columns are texels of
its 80 texel cell as baked, shadow included; the ends are 14 texels of 29
wide (Pieces.THUMB_END: an end's height per unit of the thumb's width).
]]
local THUMB = { left = 27, right = 56, top = { 6, 20 }, middle = { 39, 41 }, bottom = { 64, 78 } }
Pieces.THUMB_END = (THUMB.top[2] - THUMB.top[1]) / (THUMB.right - THUMB.left)

function Pieces.SetThumb(top, middle, bottom)
	local symbols = FUI.Atlas.symbols
	local cell = symbols.finishes.plain.scroll_thumb
	local x, y = cell[1] * symbols.cell, cell[2] * symbols.cell
	local function Slice(texture, rows)
		texture:SetTexture(FUI:Media(symbols.file), nil, nil, "TRILINEAR")
		texture:SetTexCoord((x + THUMB.left) / symbols.width, (x + THUMB.right) / symbols.width,
			(y + rows[1]) / symbols.height, (y + rows[2]) / symbols.height)
	end
	Slice(top, THUMB.top)
	Slice(middle, THUMB.middle)
	Slice(bottom, THUMB.bottom)
end

--[[
The whole scroll_thumb pill (plain finish), unsliced: a SplitPanel rail's
grip. lying = true turns it to lie along a horizontal rail. Its width is
Pieces.PILL_ASPECT of its length.
]]
Pieces.PILL_ASPECT = (THUMB.right - THUMB.left) / (THUMB.bottom[2] - THUMB.top[1])

function Pieces.SetPill(texture, lying)
	local symbols = FUI.Atlas.symbols
	local cell = symbols.finishes.plain.scroll_thumb
	local x, y = cell[1] * symbols.cell, cell[2] * symbols.cell
	local left, right = (x + THUMB.left) / symbols.width, (x + THUMB.right) / symbols.width
	local top, bottom = (y + THUMB.top[1]) / symbols.height, (y + THUMB.bottom[2]) / symbols.height
	texture:SetTexture(FUI:Media(symbols.file), nil, nil, "TRILINEAR")
	if lying then
		-- The pill's bottom on the left, its left side on top.
		texture:SetTexCoord(left, bottom, right, bottom, left, top, right, top)
	else
		texture:SetTexCoord(left, right, top, bottom)
	end
end

function Pieces.IsHorizontal(kind)
	return STRIPS[kind].horizontal == true
end

--[[
Box and Rail share one additive texture per outline piece. Prepare it
before combat with SetGlow(true, token, side) and instant = true; in combat
SetGlowColor takes a raw (secret) colour.

The client keeps one alpha per texture: SetVertexColor's alpha and SetAlpha
write the same value and the last call wins, they do not multiply (lab,
1.60.1.71542). A token colour carries the opacity in its vertex alpha
(colour alpha x opacity, which Motion fades). A raw alpha may be secret,
which refuses arithmetic: the opacity goes in as the vertex alpha instead,
one call per piece.
]]
local GLOW = { outer = "glow", inner = "glowInner", both = "glowBoth" }
local tint = {}

local function GlowOpacity(self)
	return self.glowOpacity or self.context.theme.glow.opacity
end

local function WriteRawGlow(self, r, g, b)
	if not self.glows then return end
	local opacity = GlowOpacity(self)
	for _, glow in pairs(self.glows) do glow:SetVertexColor(r, g, b, opacity) end
end

function Pieces.InitGlow(owner, channel)
	owner.glowChannel = channel
	owner.writeGlow = function(r, g, b, a)
		for _, glow in pairs(owner.glows) do glow:SetVertexColor(r, g, b, a) end
	end
end

--[[
r, g, b straight onto the glow's vertex colours, as the client hands them
out (a threat colour from a colour curve, secret in combat): no token,
comparison, clamp or Motion. The glow keeps its shape and opacity, so place
it first (SetGlow, out of combat): the opacity replaces a (see above). A
later SetGlow with a token ends it.

The colour it already has again makes no client call. A secret colour can't
be compared, so it is always written.
]]
local function Plain(r, g, b, a)
	local IsSecret = issecretvalue
	return not IsSecret or not (IsSecret(r) or IsSecret(g) or IsSecret(b) or IsSecret(a))
end

function Pieces.SetGlowColor(self, r, g, b, a)
	local raw = self.glowRaw
	if not raw then
		raw = {}
		self.glowRaw = raw
	end
	local plain = Plain(r, g, b, a)
	if plain and self.glowIsRaw and self.glowRawPlain
		and raw[1] == r and raw[2] == g and raw[3] == b and raw[4] == a then return end
	raw[1], raw[2], raw[3], raw[4] = r, g, b, a
	self.glowIsRaw, self.glowRawPlain = true, plain
	WriteRawGlow(self, r, g, b)
	local inner = self.innerGlow
	if inner then
		inner.glowRaw, inner.glowIsRaw = raw, true
		WriteRawGlow(inner, r, g, b)
	end
end

-- Omit side and opacity for the original outer glow at theme opacity.
function Pieces.SetGlow(self, shown, token, side, opacity, mixed)
	if self.released then return end
	if self.innerGlow and not mixed then
		Pieces.SetGlow(self.innerGlow, false, nil, "inner", 0)
	end
	local tier = assert(GLOW[side or "outer"], "FramesUI: invalid glow side")
	if opacity then opacity = math.max(0, math.min(1, opacity)) end
	shown = shown == true
	token = token or self.glowToken
	if shown == (self.glowShown == true) and token == self.glowToken and not self.glowIsRaw
		and tier == (self.glowTier or "glow") and opacity == self.glowOpacity then return end
	-- All glow tiers use identical bounds. A side change only swaps UVs.
	if self.glowPlaced and tier ~= self.glowTier then
		-- Reach steps grow only the outer tier: a side change then moves it too.
		if ((self.owner or self).glowReach or 1) > 1 then
			self.glowPlaced = false
		else
			for key, part in pairs(self.outline) do
				Pieces.SetShadow(self.glows[key], tier, part.name)
			end
		end
	end
	self.glowShown, self.glowToken, self.glowIsRaw = shown, token, false
	self.glowTier, self.glowOpacity = tier, opacity
	self:ApplyGlow()
end

-- Independent inner and outer strengths use separate additive textures.
function Pieces.SetGlowMix(self, shown, token, inner, outer)
	if self.released then return end
	assert(type(inner) == "number" and type(outer) == "number", "FramesUI: glow strengths must be numbers")
	Pieces.SetGlow(self, shown, token, "outer", outer, true)
	if not self.innerGlow then
		local layer = {
			host = self.host, context = self.context, opts = self.opts,
			outline = self.outline, glows = {}, ApplyGlow = Pieces.ApplyGlow, owner = self,
		}
		Pieces.InitGlow(layer, self.glowChannel .. "Inner")
		self.innerGlow = layer
	end
	local layer = self.innerGlow
	layer.shown, layer.hidden = self.shown, self.hidden
	Pieces.SetGlow(layer, shown, token or self.glowToken, "inner", inner)
end

-- The trim of a grown glow piece, reused (PlaceShadow reads it at once).
local glowTrim = {}

-- The art of each reach step: the glow tier, then glow2 to glow5
-- (scripts/generate-art.lua), for a box's corners and edges.
local GLOW_STEPS = { "glow", "glow2", "glow3", "glow4", "glow5" }
Pieces.MAX_GLOW_REACH = #GLOW_STEPS

-- The largest reach step whose grown corners stay apart on a side `texels`
-- long: they cover 6 + 22 x reach texels of it.
function Pieces.GlowReachCap(texels)
	return math.max(1, math.min(#GLOW_STEPS, math.floor((texels - 6) / 22)))
end

--[[
Glow reach steps: owner.glowReach (a whole number, 1 by default) draws the
outer glow that many times larger around the texel where it starts, inside
the line, so its reach grows in whole texels; each step has its own art, so
a chamfer's cut stays on the line. The owner's GlowPlacement(key, reach, texel,
trim) gives each piece's centre texels and fills the trim its edge needs
where the grown corners cover it (Box:GlowPlacement); GlowReachStep, if it
has one, caps the step. Inner glows stay 1x.
]]
function Pieces.PlaceGlow(self)
	local owner = self.owner or self
	local tier = self.glowTier or "glow"
	local reach = tier == "glow" and (owner.GlowReachStep and owner:GlowReachStep() or owner.glowReach) or 1
	if reach > 1 then tier = GLOW_STEPS[reach] end
	local glows = self.glows or {}
	self.glows = glows
	for key, part in pairs(self.outline) do
		local glow = glows[key]
		if not glow then
			glow = Pieces.Texture(self.host, "glow", self.opts.overlay)
			glows[key] = glow
		end
		Pieces.SetShadow(glow, tier, part.name)
		if reach > 1 then
			local px, py = owner:GlowPlacement(key, reach, part.texel, glowTrim)
			Pieces.PlacePart(glow, part, glowTrim, reach, px, py)
		else
			Pieces.PlacePart(glow, part)
		end
		glow:SetBlendMode("ADD")
		glow:SetShown(self.shown ~= false and not self.hidden)
	end
	for key, glow in pairs(self.glows) do
		if not self.outline[key] then glow:Hide() end
	end
	self.glowPlaced = true
end

function Pieces.ApplyGlow(self)
	if not self.glowShown and not (self.glows and next(self.glows)) then return end
	local place = not self.glowPlaced
	if place then Pieces.PlaceGlow(self) end
	if self.glowIsRaw then
		local raw = self.glowRaw
		WriteRawGlow(self, raw[1], raw[2], raw[3])
	else
		local color = self.context:Color(self.glowToken or "accent")
		tint[1], tint[2], tint[3] = color[1], color[2], color[3]
		tint[4] = self.glowShown and (color[4] or 1) * GlowOpacity(self) or 0
		FUI.Motion.Color(self.context, self.host, self.glowChannel, tint, self.writeGlow, self.opts.instant)
	end
	if self.innerGlow then
		local layer = self.innerGlow
		layer.shown, layer.hidden = self.shown, self.hidden
		if place then layer.glowPlaced = false end
		Pieces.ApplyGlow(layer)
	end
end

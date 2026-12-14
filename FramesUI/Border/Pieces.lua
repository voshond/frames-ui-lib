local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Texture pieces of the border, all from Art/Rails.tga and Art/Shadows.tga
(see scripts/generate-art.lua). A piece is one 14 texel cell drawn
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

-- Line art drawn above shadows and fills, overlays above lines; the hover
-- wash sits on the fill.
Pieces.LAYERS = {
	shadow = { "BACKGROUND", -8 },
	glow = { "BORDER", 1 },
	fill = { "BACKGROUND", -7 },
	wash = { "BACKGROUND", -6 },
	railShadow = { "BORDER", -2 },
	line = { "BORDER", 0 },
	overlay = { "BORDER", 2 },
}

function Pieces.Texture(parent, layer)
	local spec = Pieces.LAYERS[layer]
	local texture = parent:CreateTexture(nil, spec[1])
	texture:SetDrawLayer(spec[1], spec[2])
	return texture
end

-- One physical pixel in the region's units.
local function PixelUnit(region)
	return FUI.Pixel.Unit(region)
end

--[[
The drawn size of a border on `region` for a nominal size in UI units: the
nearest whole number of physical pixels per texel (at least one), times
the cell's 14 texels. Returns the size and one texel, in the region's units.
]]
function Pieces.Metrics(region, nominal)
	local unit = PixelUnit(region)
	local pixels = math.max(1, math.floor(nominal / TEXELS / unit + 0.5))
	local texel = pixels * unit
	return TEXELS * texel, texel
end

local function AtlasCoords(file, cell, crop, span)
	local column, row = cell[1], cell[2]
	local left = (column * span + crop) / file.width
	local right = ((column + 1) * span - crop) / file.width
	local top = (row * span + crop) / file.height
	local bottom = ((row + 1) * span - crop) / file.height
	return left, right, top, bottom
end

-- A line piece ("chamfer.tl", "corner.tl", "tee.h3.s", ...).
function Pieces.SetRail(texture, name)
	local rails = FUI.Atlas.rails
	local cell = rails.pieces[name]
	if not cell then error("FramesUI: no border piece " .. tostring(name), 2) end
	texture:SetTexture(FUI:Media(rails.file))
	texture:SetTexCoord(AtlasCoords(rails, cell, FUI.Atlas.crop, FUI.Atlas.cell))
end

-- A straight line of `kind` ("top", "bottom", "left", "right", "h", "v").
-- Its cell is the same along its whole length, so it stretches.
-- suffix picks a variant (".shine", ".solid", ".shine.solid").
function Pieces.SetStrip(texture, kind, suffix)
	Pieces.SetRail(texture, STRIPS[kind].name .. (suffix or ""))
end

-- The shadow of a piece or strip in a tier ("inner", "outer").
function Pieces.SetShadow(texture, tier, name)
	local Atlas = FUI.Atlas
	local shadows = Atlas.shadows
	local cells = shadows.tiers[tier]
	if not cells then error("FramesUI: no shadow tier " .. tostring(tier), 2) end
	local cell = cells[name]
	if not cell then error("FramesUI: no shadow for " .. tostring(name), 2) end
	local span = Atlas.cell + 2 * Atlas.pad
	texture:SetTexture(FUI:Media(shadows.file))
	texture:SetTexCoord(AtlasCoords(shadows, cell, Atlas.crop, span))
end

-- The shadow of a strip kind.
function Pieces.StripShadow(kind)
	return STRIPS[kind].name
end

-- Anchors a shadow around the piece or strip it belongs to: grown by the
-- shadow padding on every side (pieces) or across only (strips, `across`
-- "h" or "v").
function Pieces.PlaceShadow(shadow, target, texel, across)
	local pad = FUI.Atlas.pad * texel
	shadow:ClearAllPoints()
	if across == "h" then
		shadow:SetPoint("TOPLEFT", target, "TOPLEFT", 0, pad)
		shadow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, -pad)
	elseif across == "v" then
		shadow:SetPoint("TOPLEFT", target, "TOPLEFT", -pad, 0)
		shadow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", pad, 0)
	else
		shadow:SetPoint("TOPLEFT", target, "TOPLEFT", -pad, pad)
		shadow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", pad, -pad)
	end
end

function Pieces.IsHorizontal(kind)
	return STRIPS[kind].horizontal == true
end

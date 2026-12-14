local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Texture pieces of the border. Two sources share one cell format (see
scripts/generate-art.lua):

- Blizzard's Interface\Tooltips\UI-Tooltip-Border for the chamfered corners
  and every straight line. Pieces use Backdrop's texture coordinates and
  its edge tiling, so a FramesUI box is the tooltip backdrop pixel for
  pixel.
- Art/Rails.tga and Art/Shadows.tga for the pieces Blizzard lacks.

A piece is size x size at its anchor. Lines sit 2.5/14 of size inside the
piece's outer edge, as in Blizzard's cells.
]]
local Pieces = {}
FUI.Pieces = Pieces

local BLIZZARD = "Interface\\Tooltips\\UI-Tooltip-Border"
-- Backdrop.lua's coordStart: the crop of a 16-texel cell to 14.
local COORD_START = 0.0625
local FILE_WIDTH = 128

-- Blizzard's cells, left to right, and which way each strip's art runs.
local CELLS = { left = 0, right = 1, top = 2, bottom = 3, tl = 4, tr = 5, bl = 6, br = 7 }
-- Straight strips: the Blizzard cell, and whether it lies across (stored
-- vertical, drawn horizontal: top, bottom and inner horizontal rails).
local STRIPS = {
	left = { cell = "left" },
	right = { cell = "right" },
	top = { cell = "top", across = true },
	bottom = { cell = "bottom", across = true },
	-- Rails inside a box use the left edge's art: line at texel 3, side grey.
	h = { cell = "left", across = true },
	v = { cell = "left" },
}
-- Shadow strip of each straight strip (its line's texel in the cell).
local STRIP_SHADOWS = { left = "strip.v3", right = "strip.v12", top = "strip.h3", bottom = "strip.h12", h = "strip.h3", v = "strip.v3" }
Pieces.STRIP_SHADOWS = STRIP_SHADOWS

-- Line art drawn above shadows and fills, overlays above lines.
Pieces.LAYERS = {
	shadow = { "BACKGROUND", -8 },
	fill = { "BACKGROUND", -7 },
	railShadow = { "BORDER", -2 },
	line = { "BORDER", 0 },
	overlay = { "BORDER", 2 },
}

-- Every tiled strip, for hosts (the proof renderer) that lay out without
-- the client and must tile strips themselves.
Pieces.strips = setmetatable({}, { __mode = "k" })

function Pieces.Texture(parent, layer)
	local spec = Pieces.LAYERS[layer]
	local texture = parent:CreateTexture(nil, spec[1])
	texture:SetDrawLayer(spec[1], spec[2])
	return texture
end

-- Distance from a piece's outer edge to its line's centre.
function Pieces.LineOffset(size)
	return size * 2.5 / 14
end

-- The scale from texels to UI units at a border size.
function Pieces.TexelSize(size)
	return size / 14
end

local function BlizzardU(cell, texel)
	return (CELLS[cell] * 16 + texel) / FILE_WIDTH
end

-- A chamfered corner from Blizzard's file ("tl", "tr", "bl", "br").
function Pieces.SetChamfer(texture, corner)
	texture:SetTexture(BLIZZARD, "REPEAT", "REPEAT")
	texture:SetTexCoord(BlizzardU(corner, 1), BlizzardU(corner, 15), COORD_START, 1 - COORD_START)
end

-- Backdrop's edge repeat count for a strip `length` long between two pieces
-- of `size` (BackdropTemplateMixin:SetupTextureCoordinates).
function Pieces.Repeat(length, size, scale)
	return math.max(0, ((length + 2 * size) / size) * scale - 2 - COORD_START)
end

-- Texture coordinates of a straight strip of `kind` for a repeat count.
function Pieces.StripCoords(kind, repeats)
	local strip = STRIPS[kind]
	local u0, u1 = BlizzardU(strip.cell, 1), BlizzardU(strip.cell, 15)
	if strip.across then
		return u0, repeats, u1, repeats, u0, COORD_START, u1, COORD_START
	end
	return u0, COORD_START, u0, repeats, u1, COORD_START, u1, repeats
end

--[[
A straight line of `kind` ("left", "right", "top", "bottom", "h", "v").
Its texture coordinates follow its length; Pieces.Tile sets them (the
owner calls it when the size changes).
]]
function Pieces.SetStrip(texture, kind, size)
	texture:SetTexture(BLIZZARD, "REPEAT", "REPEAT")
	Pieces.strips[texture] = { kind = kind, size = size }
	Pieces.Tile(texture)
end

-- Sets a strip's tiling from its length; with no length yet, the art for one
-- tile shows until the next call.
function Pieces.Tile(texture, length, scale)
	local strip = Pieces.strips[texture]
	if not strip then return end
	local horizontal = STRIPS[strip.kind].across
	if not length then
		length = horizontal and texture:GetWidth() or texture:GetHeight()
	end
	scale = scale or texture:GetEffectiveScale()
	local repeats = 1
	if length and length > 0 then repeats = Pieces.Repeat(length, strip.size, scale) end
	texture:SetTexCoord(Pieces.StripCoords(strip.kind, repeats))
end

local function AtlasCoords(file, cell, crop, span)
	local column, row = cell[1], cell[2]
	local left = (column * span + crop) / file.width
	local right = ((column + 1) * span - crop) / file.width
	local top = (row * span + crop) / file.height
	local bottom = ((row + 1) * span - crop) / file.height
	return left, right, top, bottom
end

-- A generated line piece ("corner.tl", "tee.h3.s", ...).
function Pieces.SetRail(texture, name)
	local rails = FUI.Atlas.rails
	local cell = rails.pieces[name]
	if not cell then error("FramesUI: no border piece " .. tostring(name), 2) end
	texture:SetTexture(FUI:Media(rails.file))
	texture:SetTexCoord(AtlasCoords(rails, cell, FUI.Atlas.crop, FUI.Atlas.cell))
end

-- The shadow of a piece or strip in a tier ("inner", "outer"). Strips sample
-- the middle of their cell along their length, where it is uniform.
function Pieces.SetShadow(texture, tier, name)
	local Atlas = FUI.Atlas
	local shadows = Atlas.shadows
	local cells = shadows.tiers[tier]
	if not cells then error("FramesUI: no shadow tier " .. tostring(tier), 2) end
	local cell = cells[name]
	if not cell then error("FramesUI: no shadow for " .. tostring(name), 2) end
	local span = Atlas.cell + 2 * Atlas.pad
	local left, right, top, bottom = AtlasCoords(shadows, cell, Atlas.crop, span)
	local middleU = (cell[1] * span + span / 2) / shadows.width
	local middleV = (cell[2] * span + span / 2) / shadows.height
	local texel = 1 / shadows.width
	if name:match("^strip%.h") then
		left, right = middleU - texel, middleU + texel
	elseif name:match("^strip%.v") then
		top, bottom = middleV - 1 / shadows.height, middleV + 1 / shadows.height
	end
	texture:SetTexture(FUI:Media(shadows.file))
	texture:SetTexCoord(left, right, top, bottom)
end

-- Anchors a shadow around the piece or strip it belongs to: grown by the
-- shadow padding on every side (pieces) or across only (strips).
function Pieces.PlaceShadow(shadow, target, size, across)
	local pad = FUI.Atlas.pad * Pieces.TexelSize(size)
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

-- Whether a strip kind runs horizontally.
function Pieces.IsHorizontal(kind)
	return STRIPS[kind].across == true
end

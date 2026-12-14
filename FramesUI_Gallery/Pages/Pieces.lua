local _, ns = ...

-- Every generated border piece, enlarged, with and without its shadow,
-- and Blizzard's chamfered corners beside the sharp ones.
local FUI = LibStub("FramesUI-1.0")

local ZOOM = 4
local TILE, GAP, COLUMNS = 76, 14, 9

local function SortedPieces()
	local names = {}
	for name in pairs(FUI.Atlas.rails.pieces) do
		-- Shiny and solid variants look like their base piece at this size.
		if not name:match("%.shine") and not name:match("%.solid") then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end

-- A tile with a piece drawn ZOOM times its size; returns the zoomed holder
-- and the tile.
local function Tile(UI, parent, x, y, caption)
	local tile = CreateFrame("Frame", nil, parent)
	tile:SetSize(TILE, TILE)
	tile:SetPoint("TOPLEFT", x, -y)
	local background = tile:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(UI:ColorRGBA("surface"))
	local holder = CreateFrame("Frame", nil, tile)
	holder:SetScale(ZOOM)
	holder:SetSize(TILE / ZOOM, TILE / ZOOM)
	holder:SetPoint("CENTER")
	local label = UI:Text(parent, { text = caption, style = "small", justify = "CENTER", width = TILE + GAP })
	label:SetPoint("TOP", tile, "BOTTOM", 0, -3)
	return holder, tile
end

-- Strip kinds of the lines overlays go on: inner rails, bottom and right walls.
local BASES = { h3 = "h", h12 = "bottom", v3 = "v", v12 = "right" }

-- The continuous line an overlay goes on, across the whole tile.
local function BaseLine(UI, holder, base, offset, size, shadow)
	local Pieces = FUI.Pieces
	local line = Pieces.Texture(holder, "line")
	local span = TILE / ZOOM
	if base:sub(1, 1) == "h" then
		line:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -offset)
		line:SetPoint("BOTTOMRIGHT", holder, "TOPLEFT", span, -offset - size)
	else
		line:SetPoint("TOPLEFT", holder, "TOPLEFT", offset, 0)
		line:SetPoint("BOTTOMRIGHT", holder, "TOPLEFT", offset + size, -span)
	end
	Pieces.SetStrip(line, BASES[base])
	line:SetVertexColor(UI:ColorRGBA("border"))
	if shadow then
		local _, texel = UI:BorderSize(holder)
		local under = Pieces.Texture(holder, "railShadow")
		Pieces.SetShadow(under, shadow, Pieces.StripShadow(BASES[base]))
		Pieces.PlaceShadow(under, line, texel)
		under:SetVertexColor(0, 0, 0, 1)
	end
end

local function PieceAt(UI, holder, name, shadow)
	local size = UI:BorderSize(holder)
	local offset = (TILE / ZOOM - size) / 2
	local base = name:match("^tee%.(%a%d+)%.") or name:match("^cross%.(%a%d+)$")
	if base then BaseLine(UI, holder, base, offset, size, shadow) end
	return UI:Piece(holder, { name = name, at = { holder, "TOPLEFT", offset, -offset }, shadow = shadow })
end

local function Build(UI, page)
	local heading = UI:Heading(page, { text = "Border pieces", level = 1 })
	heading:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Paragraph(page, {
		width = 820,
		text = "Each piece is one Blizzard tooltip border cell (14 texels drawn at the border size), shown 4 times "
			.. "larger. Tees and crosses are overlays: they go on top of a continuous line and turn it into a "
			.. "junction. The bottom row adds the inner shadow tier.",
	})
	intro:SetPoint("TOPLEFT", heading:GetFrame(), "BOTTOMLEFT", 0, -6)

	local grid = CreateFrame("Frame", nil, page)
	grid:SetPoint("TOPLEFT", 0, -64)
	grid:SetPoint("BOTTOMRIGHT")
	local tiles = { "chamfer.tl", "chamfer.tr", "chamfer.bl", "chamfer.br" }
	for _, name in ipairs(SortedPieces()) do tiles[#tiles + 1] = name end
	local step = TILE + GAP
	for index, name in ipairs(tiles) do
		local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
		local holder = Tile(UI, grid, column * step, row * (step + 8), name)
		PieceAt(UI, holder, name)
	end

	local shadowTop = (math.floor((#tiles - 1) / COLUMNS) + 1) * (step + 8) + 4
	local shadowHeading = UI:Heading(grid, { text = "Inner shadow tier", level = 3 })
	shadowHeading:SetPoint("TOPLEFT", 0, -shadowTop)
	local shadowed = { "corner.tl", "join.left", "end.e", "fade.e", "tee.h3.s", "tee.v3.e", "cross.h3", "tee.h12.n", "end.n" }
	for index, name in ipairs(shadowed) do
		local holder = Tile(UI, grid, (index - 1) * step, shadowTop + 20, name)
		PieceAt(UI, holder, name, "inner")
	end
end

ns.Gallery:AddPage("pieces", "Pieces", Build)

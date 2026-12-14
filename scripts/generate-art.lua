local usage = "luajit scripts/generate-art.lua [output dir]"
local OUT = arg[1] or "FramesUI/Art"
if OUT == "--help" then print(usage); return end

--[[
Draws every border piece in the cell format of Blizzard's tooltip border
(Interface\Tooltips\UI-Tooltip-Border), with its line profile, so the
library looks like the tooltip border without using its art.

Blizzard's file holds eight 16x16 cells, and Backdrop draws texels 1 to 15 of
each (a 14 texel crop). A line is one texel wide, at texel 3 of its cell from
the outer edge (12 from the other side), with a black halo of alpha 136 then
51 on both sides. Unlike Blizzard's cells, every line here has one grey:
Blizzard's bake brighter corners and bands of 156 and 173 into the edges,
which show as steps and stripes once pieces meet.

Pixel alpha comes from the distance to the nearest line segment, so halos
merge at corners, junctions and ends without hand drawing.

- Rails.tga: line pieces. RGB is the line's grey, alpha covers line and
  halo; SetVertexColor tints the line, and the halo stays black.
- Shadows.tga: the soft halo of each piece around its line, in three tiers:
  inner and outer shadows (tinted black) and a glow (tinted with a colour,
  added). A shadow cell is the line cell grown by PAD texels on every side.
  RGB is white, alpha the halo.

Tee and cross pieces are overlays. They go on top of a continuous line
(a box wall or a rail) and turn it into a junction: drawn over the line, they
give exactly the junction's pixels, because the halo is black and the line is
opaque. So a rail that meets a wall never cuts the wall into parts.
]]

local CELL, PAD = 16, 12
local SHADOW_CELL = CELL + 2 * PAD
-- The line's grey: about the middle of Blizzard's side edges (156 to 173).
local GREY = 165
-- The shiny top of the tooltip border: its top edge and top corners are
-- drawn in 247 (and the chamfer's inner step in 170) where the rest is 165.
local SHINE = 247
-- Alpha by distance from the line's centre, in texels.
local HALO = { [0] = 255, 136, 51, 0 }
local TIERS = {
	{ name = "inner", peak = 0.45, reach = 5 },
	{ name = "outer", peak = 0.6, reach = 8 },
	-- Only outside a box: a glow showing through a translucent fill would
	-- draw a second band inside the border.
	{ name = "glow", peak = 0.9, reach = 12, outside = true },
}

local DIRECTIONS = {
	N = { 0, -1 }, E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 },
}

--[[
Line pieces. node: the texel the lines meet at (3 or 12 on each axis, the
position of a line in a cell). arms: the directions lines leave the node
in. polyline: the line's points instead, for chamfers and straight strips.
clip: for shadows of polylines, the directions the line continues in. base: for overlays, the continuous line the piece goes
on ("h" or "v" and its texel). fade: the direction the rail continues in;
the line fades out towards the other side.
]]
local function Mirror(points, flipX, flipY)
	local mirrored = {}
	for index, point in ipairs(points) do
		mirrored[index] = { flipX and CELL - point[1] or point[1], flipY and CELL - point[2] or point[2] }
	end
	return mirrored
end
-- Blizzard's chamfer: the line steps diagonally across texels (3, 5), (4, 4)
-- and (5, 3). The texels on its inner side, (4, 5) and (5, 4), are line too,
-- in a darker grey (170 beside 247 in Blizzard's cell), so the diagonal reads
-- as a solid step; its outer side is halo only.
local CHAMFER = { { 3.5, CELL + 2 }, { 3.5, 5.5 }, { 5.5, 3.5 }, { CELL + 2, 3.5 } }
local CHAMFER_INNER = { { 4.5, 5.5 }, { 5.5, 4.5 } }
local CHAMFER_INNER_GREY = GREY * 170 / 247

local PIECES = {
	-- Box corners: chamfered like the tooltip border, or sharp.
	-- outside: the sides of the box's line away from the box (see Outside).
	{ name = "chamfer.tl", polyline = CHAMFER, inner = CHAMFER_INNER, clip = { E = true, S = true },
		outside = { N = 3, W = 3, cut = { 1, 1 } } },
	{ name = "chamfer.tr", polyline = Mirror(CHAMFER, true, false), inner = Mirror(CHAMFER_INNER, true, false),
		clip = { W = true, S = true }, outside = { N = 3, E = 12, cut = { -1, 1 } } },
	{ name = "chamfer.bl", polyline = Mirror(CHAMFER, false, true), inner = Mirror(CHAMFER_INNER, false, true),
		clip = { E = true, N = true }, outside = { S = 12, W = 3, cut = { 1, -1 } } },
	{ name = "chamfer.br", polyline = Mirror(CHAMFER, true, true), inner = Mirror(CHAMFER_INNER, true, true),
		clip = { W = true, N = true }, outside = { S = 12, E = 12, cut = { -1, -1 } } },
	{ name = "corner.tl", node = { 3, 3 }, arms = { E = true, S = true }, outside = { N = 3, W = 3 } },
	{ name = "corner.tr", node = { 12, 3 }, arms = { W = true, S = true }, outside = { N = 3, E = 12 } },
	{ name = "corner.bl", node = { 3, 12 }, arms = { N = true, E = true }, outside = { S = 12, W = 3 } },
	{ name = "corner.br", node = { 12, 12 }, arms = { N = true, W = true }, outside = { S = 12, E = 12 } },
	-- Inverted corners: a box wall turns into a rail outside it (a tab's
	-- walls into the header rail).
	{ name = "join.left", node = { 3, 3 }, arms = { W = true, N = true } },
	{ name = "join.right", node = { 12, 3 }, arms = { E = true, N = true } },
	-- Rail ends, named by the direction the rail continues in.
	{ name = "end.e", node = { 3, 3 }, arms = { E = true } },
	{ name = "end.w", node = { 12, 3 }, arms = { W = true } },
	{ name = "end.s", node = { 3, 3 }, arms = { S = true } },
	{ name = "end.n", node = { 3, 12 }, arms = { N = true } },
	{ name = "fade.e", node = { 3, 3 }, arms = { E = true, W = true }, fade = "E" },
	{ name = "fade.w", node = { 3, 3 }, arms = { E = true, W = true }, fade = "W" },
	{ name = "fade.s", node = { 3, 3 }, arms = { N = true, S = true }, fade = "S" },
	{ name = "fade.n", node = { 3, 3 }, arms = { N = true, S = true }, fade = "N" },
	-- Overlays: tee.<base>.<stem>, cross.<base>.
	{ name = "tee.h3.s", base = { "h", 3 }, node = { 3, 3 }, arms = { S = true } },
	{ name = "tee.h3.n", base = { "h", 3 }, node = { 3, 3 }, arms = { N = true } },
	{ name = "cross.h3", base = { "h", 3 }, node = { 3, 3 }, arms = { N = true, S = true } },
	{ name = "tee.h12.n", base = { "h", 12 }, node = { 3, 12 }, arms = { N = true } },
	{ name = "tee.v3.e", base = { "v", 3 }, node = { 3, 3 }, arms = { E = true } },
	{ name = "tee.v3.w", base = { "v", 3 }, node = { 3, 3 }, arms = { W = true } },
	{ name = "cross.v3", base = { "v", 3 }, node = { 3, 3 }, arms = { E = true, W = true } },
	{ name = "tee.v12.w", base = { "v", 12 }, node = { 12, 3 }, arms = { W = true } },
	-- Straight lines: box edges (texel 3 for top and left, 12 for bottom and
	-- right) and rails. Uniform along their length, so they stretch.
	{ name = "strip.h3", strip = true, polyline = { { -PAD - 2, 3.5 }, { CELL + PAD + 2, 3.5 } }, outside = { N = 3 } },
	{ name = "strip.h12", strip = true, polyline = { { -PAD - 2, 12.5 }, { CELL + PAD + 2, 12.5 } }, outside = { S = 12 } },
	{ name = "strip.v3", strip = true, polyline = { { 3.5, -PAD - 2 }, { 3.5, CELL + PAD + 2 } }, outside = { W = 3 } },
	{ name = "strip.v12", strip = true, polyline = { { 12.5, -PAD - 2 }, { 12.5, CELL + PAD + 2 } }, outside = { E = 12 } },
}


--[[
Variants of the box pieces, line art only (their shadows are the base
piece's): ".shine" for the top corners and top edge, ".solid" for every
corner and edge, and ".shine.solid" for both.
]]
local SHINY = { ["chamfer.tl"] = true, ["chamfer.tr"] = true, ["corner.tl"] = true, ["corner.tr"] = true,
	["strip.h3"] = true }
local function Variant(piece, suffix, changes)
	local variant = { name = piece.name .. suffix, variant = true }
	for key, value in pairs(piece) do
		if key ~= "name" then variant[key] = value end
	end
	for key, value in pairs(changes) do variant[key] = value end
	return variant
end
local bases = {}
for _, piece in ipairs(PIECES) do bases[#bases + 1] = piece end
for _, piece in ipairs(bases) do
	local box = piece.name:match("^chamfer%.") or piece.name:match("^corner%.") or piece.name:match("^strip%.")
	if SHINY[piece.name] then PIECES[#PIECES + 1] = Variant(piece, ".shine", { shine = true }) end
	if box then PIECES[#PIECES + 1] = Variant(piece, ".solid", { solid = true }) end
	if SHINY[piece.name] then PIECES[#PIECES + 1] = Variant(piece, ".shine.solid", { shine = true, solid = true }) end
end

local function Clamp(value) return math.max(0, math.min(1, value)) end

local function Halo(distance)
	if distance >= #HALO then return 0 end
	local index = math.floor(distance)
	local t = distance - index
	return (HALO[index] * (1 - t) + HALO[index + 1] * t) / 255
end

local function Distance(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local t = Clamp(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy))
	local x, y = ax + t * dx - px, ay + t * dy - py
	return math.sqrt(x * x + y * y)
end

-- A segment from the node's centre out of the cell (and past a shadow
-- cell's border) in one direction.
local function Arm(node, direction)
	local cx, cy = node[1] + 0.5, node[2] + 0.5
	local d = DIRECTIONS[direction]
	local far = CELL + PAD + 2
	return { cx, cy, cx + d[1] * far, cy + d[2] * far }
end

local function BaseSegment(base)
	local at, far = base[2] + 0.5, PAD + 2
	if base[1] == "h" then return { -far, at, CELL + far, at } end
	return { at, -far, at, CELL + far }
end

-- How strongly a fading piece draws at a texel's centre: full on the side
-- the rail continues to, gone at the crop on the other side.
local function Fade(direction, x, y)
	local along = (direction == "E" or direction == "W") and x or y
	local t = Clamp((along - 1) / (CELL - 2))
	if direction == "W" or direction == "N" then t = 1 - t end
	return t * t * (3 - 2 * t)
end

--[[
Whether a texel centre lies outside the box a piece belongs to: beyond one
of its lines (N = 3: above the line at texel 3; S = 12: below texel 12),
or beyond a chamfer's cut. cut gives the corner's inward directions. The
line's own texels count as outside, so the glow starts at the line.
]]
local function Outside(outside, x, y)
	if outside.N and y < outside.N + 1 then return true end
	if outside.S and y > outside.S then return true end
	if outside.W and x < outside.W + 1 then return true end
	if outside.E and x > outside.E then return true end
	local cut = outside.cut
	if cut then
		local cx = cut[1] > 0 and x or CELL - x
		local cy = cut[2] > 0 and y or CELL - y
		return cx + cy < 9.5
	end
	return false
end

-- One texel of line art: alpha and premultiplied grey from the nearest
-- segment. segments: { ax, ay, bx, by, tone }. A texel is line only when the
-- segment crosses it; beside a diagonal it is halo, not a grey smear.
local function LineTexel(segments, x, y)
	local alpha, color = 0, 0
	for _, s in ipairs(segments) do
		local distance = Distance(x, y, s[1], s[2], s[3], s[4])
		local a = Halo(distance)
		local c = distance < 0.5 and s[5] / 255 or 0
		-- Where two lines meet, the brighter one wins (a shiny top's corner).
		if a > alpha or (a == alpha and c > color) then
			alpha, color = a, c
		end
	end
	return alpha, color
end

-- Line art of a piece, CELL x CELL texels of { alpha, premultiplied grey }.
local function Polyline(points, grey, into)
	local segments = into or {}
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		segments[#segments + 1] = { a[1], a[2], b[1], b[2], grey or GREY }
	end
	return segments
end

local function DrawLine(piece)
	local segments = piece.polyline and Polyline(piece.polyline) or {}
	if piece.shine then
		-- Every line but the vertical walls is shiny: the top edge and the
		-- chamfer's diagonal.
		for _, s in ipairs(segments) do
			if s[1] ~= s[3] then s[5] = SHINE end
		end
	end
	if piece.inner then Polyline(piece.inner, piece.shine and SHINE * 170 / 247 or CHAMFER_INNER_GREY, segments) end
	for direction in pairs(piece.arms or {}) do
		local arm = Arm(piece.node, direction)
		arm[5] = (piece.shine and (direction == "E" or direction == "W")) and SHINE or GREY
		segments[#segments + 1] = arm
	end
	table.sort(segments, function(a, b) return a[3] + a[4] * 1000 < b[3] + b[4] * 1000 end)
	local base
	if piece.base then
		base = BaseSegment(piece.base)
		base[5] = GREY
		table.insert(segments, 1, base)
	end
	local texels = {}
	for y = 0, CELL - 1 do
		for x = 0, CELL - 1 do
			local cx, cy = x + 0.5, y + 0.5
			local alpha, color = LineTexel(segments, cx, cy)
			if piece.fade then
				local fade = Fade(piece.fade, cx, cy)
				alpha, color = alpha * fade, color * fade
			end
			if base then
				-- Drawn over the base line it must give `alpha` and `color`:
				-- over * a + under * (1 - a). The base line's own texels are
				-- opaque, so they stay as they are.
				local under = LineTexel({ base }, cx, cy)
				if under >= 1 or alpha <= under then
					alpha, color = 0, 0
				else
					alpha = (alpha - under) / (1 - under)
				end
			end
			if piece.solid and color == 0 and not Outside(piece.outside, cx, cy) then
				-- Solid pieces keep their halo outside only: over a bright
				-- fill (a button) the inner halo reads as a dark, muddy ring.
				alpha = 0
			end
			texels[y * CELL + x + 1] = { alpha, color }
		end
	end
	return texels
end

-- Whether a shadow texel at (x, y), in line cell coordinates, belongs to
-- this piece: past the crop in a direction a line continues in, the next
-- strip's shadow takes over.
local function Owned(clip, x, y)
	if clip.E and x >= CELL - 1 then return false end
	if clip.W and x < 1 then return false end
	if clip.S and y >= CELL - 1 then return false end
	if clip.N and y < 1 then return false end
	return true
end

-- Which side of an overlay's base line a texel lies on, as the direction
-- of the stem that may shade it.
local function Side(base, x, y)
	local at = base[2] + 0.5
	if base[1] == "h" then
		if y < at - 0.5 then return "N" elseif y > at + 0.5 then return "S" end
	else
		if x < at - 0.5 then return "W" elseif x > at + 0.5 then return "E" end
	end
	return nil
end

-- Shadow of a piece in one tier, SHADOW_CELL x SHADOW_CELL alphas.
local function DrawShadow(shape, tier)
	local segments, clip = {}, shape.clip or {}
	if shape.polyline then
		segments = Polyline(shape.polyline)
	else
		clip = {}
		for direction in pairs(shape.arms) do
			local arm = Arm(shape.node, direction)
			arm.direction = direction
			segments[#segments + 1] = arm
			clip[direction] = true
		end
		if shape.fade then
			-- The tip fades out by itself; only the continuing side is clipped.
			clip = { [shape.fade] = true }
		end
	end
	local texels = {}
	for sy = 0, SHADOW_CELL - 1 do
		for sx = 0, SHADOW_CELL - 1 do
			local x, y = sx - PAD + 0.5, sy - PAD + 0.5
			local alpha = 0
			local inside = tier.outside and shape.outside and not Outside(shape.outside, x, y)
			if not inside and (shape.strip or Owned(clip, x - 0.5, y - 0.5)) then
				local side = shape.base and Side(shape.base, x, y)
				for _, s in ipairs(segments) do
					if not shape.base or s.direction == side then
						local t = Clamp(1 - Distance(x, y, s[1], s[2], s[3], s[4]) / tier.reach)
						alpha = math.max(alpha, tier.peak * t * t)
					end
				end
				if shape.fade then alpha = alpha * Fade(shape.fade, x, y) end
			end
			texels[sy * SHADOW_CELL + sx + 1] = alpha
		end
	end
	return texels
end

local function UInt16(value)
	return string.char(value % 256, math.floor(value / 256) % 256)
end

local function Byte(value)
	return math.floor(Clamp(value) * 255 + 0.5)
end

-- An uncompressed 32-bit top-left TGA. pixel(x, y) returns grey and alpha.
local function WriteTga(path, width, height, pixel)
	local bytes = {
		string.char(0, 0, 2), string.rep("\0", 5), UInt16(0), UInt16(0), UInt16(width), UInt16(height),
		string.char(32, 0x28),
	}
	for y = 0, height - 1 do
		for x = 0, width - 1 do
			local grey, alpha = pixel(x, y)
			bytes[#bytes + 1] = string.char(grey, grey, grey, alpha)
		end
	end
	local file = assert(io.open(path, "wb"))
	file:write(table.concat(bytes))
	file:close()
end

local function PowerOfTwo(value)
	local size = 1
	while size < value do size = size * 2 end
	return size
end

local COLUMNS = 8

-- Rails.tga
local rails, railCells = {}, {}
for index, piece in ipairs(PIECES) do
	local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
	railCells[index] = { column = column, row = row, texels = DrawLine(piece) }
	rails[piece.name] = railCells[index]
end
local railWidth = COLUMNS * CELL
local railHeight = PowerOfTwo(math.ceil(#PIECES / COLUMNS) * CELL)
local railAt = {}
for _, cell in ipairs(railCells) do
	railAt[cell.row * COLUMNS + cell.column] = cell
end
WriteTga(OUT .. "/Rails.tga", railWidth, railHeight, function(x, y)
	local cell = railAt[math.floor(y / CELL) * COLUMNS + math.floor(x / CELL)]
	if not cell then return 0, 0 end
	local texel = cell.texels[(y % CELL) * CELL + x % CELL + 1]
	local alpha = Byte(texel[1])
	if alpha == 0 then return 0, 0 end
	return Byte(texel[2] / texel[1]), alpha
end)

-- Shadows.tga: every piece, once per tier.
local shapes = {}
for _, piece in ipairs(PIECES) do
	if not piece.variant then shapes[#shapes + 1] = piece end
end
local shadowAt, shadows = {}, {}
local index = 0
for _, tier in ipairs(TIERS) do
	shadows[tier.name] = {}
	for _, shape in ipairs(shapes) do
		local column, row = index % COLUMNS, math.floor(index / COLUMNS)
		local cell = { column = column, row = row, texels = DrawShadow(shape, tier) }
		shadowAt[row * COLUMNS + column] = cell
		shadows[tier.name][shape.name] = cell
		index = index + 1
	end
end
local shadowWidth = PowerOfTwo(COLUMNS * SHADOW_CELL)
local shadowHeight = PowerOfTwo(math.ceil(index / COLUMNS) * SHADOW_CELL)
WriteTga(OUT .. "/Shadows.tga", shadowWidth, shadowHeight, function(x, y)
	local cell = shadowAt[math.floor(y / SHADOW_CELL) * COLUMNS + math.floor(x / SHADOW_CELL)]
	if not cell then return 0, 0 end
	local alpha = Byte(cell.texels[(y % SHADOW_CELL) * SHADOW_CELL + x % SHADOW_CELL + 1])
	return alpha > 0 and 255 or 0, alpha
end)

-- Atlas.lua: where every piece is.
local lines = {
	"-- Generated by scripts/generate-art.lua. Do not edit.",
	"local FUI = LibStub(\"FramesUI-1.0\")",
	"if not FUI.__building then return end",
	"",
	"FUI.Atlas = {",
	string.format("\tcell = %d, crop = 1, pad = %d,", CELL, PAD),
	string.format("\trails = { file = \"Rails\", width = %d, height = %d, pieces = {", railWidth, railHeight),
}
for _, piece in ipairs(PIECES) do
	local cell = rails[piece.name]
	lines[#lines + 1] = string.format("\t\t[%q] = { %d, %d },", piece.name, cell.column, cell.row)
end
lines[#lines + 1] = "\t} },"
lines[#lines + 1] = string.format("\tshadows = { file = \"Shadows\", width = %d, height = %d, tiers = {", shadowWidth, shadowHeight)
for _, tier in ipairs(TIERS) do
	lines[#lines + 1] = string.format("\t\t%s = {", tier.name)
	for _, shape in ipairs(shapes) do
		local cell = shadows[tier.name][shape.name]
		lines[#lines + 1] = string.format("\t\t\t[%q] = { %d, %d },", shape.name, cell.column, cell.row)
	end
	lines[#lines + 1] = "\t\t},"
end
lines[#lines + 1] = "\t} },"
lines[#lines + 1] = "}"
local file = assert(io.open(OUT .. "/Atlas.lua", "wb"))
file:write(table.concat(lines, "\n"), "\n")
file:close()

print(string.format("%s: Rails.tga %dx%d (%d pieces), Shadows.tga %dx%d (%d per tier), Atlas.lua",
	OUT, railWidth, railHeight, #PIECES, shadowWidth, shadowHeight, #shapes))

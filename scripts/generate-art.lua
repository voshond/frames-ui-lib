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
- Shadows.tga: the soft halo of each piece around its line, in its tiers:
  inner and outer shadows (tinted black), a glow (tinted with a colour,
  added), the inset bevel, and the light (inside only, added). A shadow cell is the line cell grown by PAD texels on every side.
  RGB is white, alpha the halo.

Tee and cross pieces are overlays. They go on top of a continuous line
(a box wall or a rail) and turn it into a junction: drawn over the line, they
give exactly the junction's pixels, because the halo is black and the line is
opaque. So a rail that meets a wall never cuts the wall into parts.
]]

local CELL, PAD = 16, 8
-- Lines run on past a cell and its shadow cell, so art never ends at a border.
local FAR = CELL + PAD + 4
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
	{ name = "glow", peak = 0.7, reach = 7, glow = true, outside = true },
	-- Only inside a box: a soft bevel under the line, over the fill.
	{ name = "inset", peak = 0.5, reach = 4, inside = true },
	-- A narrow core and a diffuse band. Keep both inside the cell so
	-- adjoining corners and strips never cast light onto each other.
	{ name = "light", peak = 0.52, spread = 6, core = 0.54, coreReach = 1.25, reach = 11.5, inside = true },
	{ name = "glowInner", peak = 0.7, reach = 7, glow = true, glowInner = true },
	{ name = "glowBoth", peak = 0.7, reach = 7, glow = true },
}
--[[
Glow reach steps (Box:SetGlowReach): glow2 to glowN are the glow drawn
`step` times larger around the line's outer edge, for a box's corners and
edge strips. The runtime grows each cell `step` times around the texel
where the glow starts (4 at the top and left, 12 at the bottom and right),
so here the lines move `step` times closer to it: the glow's falloff then
grows with the step, and a chamfer's cut stays where the line is.
]]
local GLOW_STEPS = 5
local STEP_SHAPES = {
	["chamfer.tl"] = true, ["chamfer.tr"] = true, ["chamfer.bl"] = true, ["chamfer.br"] = true,
	["corner.tl"] = true, ["corner.tr"] = true, ["corner.bl"] = true, ["corner.br"] = true,
	["strip.h3"] = true, ["strip.h12"] = true, ["strip.v3"] = true, ["strip.v12"] = true,
}
for step = 2, GLOW_STEPS do
	TIERS[#TIERS + 1] = { name = "glow" .. step, peak = 0.7, reach = 7, glow = true, outside = true, step = step, only = STEP_SHAPES }
end

local DIRECTIONS = {
	N = { 0, -1 }, E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 },
}

--[[
Line pieces. node: the texel the lines meet at (3 or 12 on each axis, the
position of a line in a cell). arms: the directions lines leave the node
in. polyline: the line's points instead, for chamfers and straight strips.
clip: the directions the line continues in. A piece's shadow is drawn up to
the cell's edge there, where the next piece's shadow takes over; the art
itself runs on, so nothing fades at the seam. base: for overlays, the
continuous line the piece goes on ("h" or "v" and its texel). fade: the
direction the rail continues in; the line fades out towards the other side.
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
local CHAMFER = { { 3.5, FAR }, { 3.5, 5.5 }, { 5.5, 3.5 }, { FAR, 3.5 } }
local CHAMFER_INNER = { { 4.5, 5.5 }, { 5.5, 4.5 } }
-- The same cut where a wall turns outwards into a rail.
local JOIN = { { -FAR, 3.5 }, { 1.5, 3.5 }, { 3.5, 1.5 }, { 3.5, -FAR } }
local JOIN_INNER = { { 1.5, 2.5 }, { 2.5, 1.5 } }
-- How far a join's cut lies from the corner it fences off (see Outside).
local JOIN_CUT = 5.5
-- A rail turning from up into right (or left), cut the same way on the side
-- of the square it fences off (a close button's corner).
local TURN = { { 3.5, -FAR }, { 3.5, 1.5 }, { 5.5, 3.5 }, { FAR, 3.5 } }
local TURN_INNER = { { 4.5, 1.5 }, { 5.5, 2.5 } }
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
	-- walls into the header rail). A side tab's top corners use them too:
	-- its top line turns up into the wall it stands on (join.right into a
	-- right wall, join.left into a left one).
	{ name = "join.left", node = { 3, 3 }, arms = { W = true, N = true }, outside = { N = 3, W = 3, all = true } },
	{ name = "join.right", node = { 12, 3 }, arms = { E = true, N = true }, outside = { N = 3, E = 12, all = true } },
	{ name = "join.left.chamfer", polyline = JOIN, inner = JOIN_INNER, clip = { W = true, N = true },
		outside = { N = 3, W = 3, all = true, cut = { 1, 1, JOIN_CUT } } },
	-- A side tab's bottom line turning down into the wall it stands on:
	-- from the east into a right wall (join.se), from the west into a left
	-- wall (join.sw).
	{ name = "join.se", node = { 12, 12 }, arms = { E = true, S = true }, outside = { S = 12, E = 12, all = true } },
	{ name = "join.sw", node = { 3, 12 }, arms = { W = true, S = true }, outside = { S = 12, W = 3, all = true } },
	{ name = "join.se.chamfer", polyline = Mirror(JOIN, true, true), inner = Mirror(JOIN_INNER, true, true),
		clip = { E = true, S = true }, outside = { S = 12, E = 12, all = true, cut = { -1, -1, JOIN_CUT } } },
	{ name = "join.sw.chamfer", polyline = Mirror(JOIN, false, true), inner = Mirror(JOIN_INNER, false, true),
		clip = { W = true, S = true }, outside = { S = 12, W = 3, all = true, cut = { 1, -1, JOIN_CUT } } },
	-- Turns of an inner rail: up into right or left, sharp or chamfered.
	{ name = "turn.ne", node = { 3, 3 }, arms = { N = true, E = true } },
	{ name = "turn.nw", node = { 3, 3 }, arms = { N = true, W = true } },
	{ name = "turn.ne.chamfer", polyline = TURN, inner = TURN_INNER, clip = { N = true, E = true } },
	{ name = "turn.nw.chamfer", polyline = { { 3.5, -FAR }, { 3.5, 1.5 }, { 1.5, 3.5 }, { -FAR, 3.5 } },
		inner = { { 2.5, 1.5 }, { 1.5, 2.5 } }, clip = { N = true, W = true } },
	{ name = "join.right.chamfer", polyline = Mirror(JOIN, true, false), inner = Mirror(JOIN_INNER, true, false),
		clip = { E = true, N = true }, outside = { N = 3, E = 12, all = true, cut = { -1, 1, JOIN_CUT } } },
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
	-- A line leaving a box's bottom wall downwards (a Diagram's link).
	{ name = "tee.h12.s", base = { "h", 12 }, node = { 3, 12 }, arms = { S = true } },
	--[[
	Free-standing lines (a Diagram's links): the rest of the turns, and
	branches, named by the directions their arms leave in. Not overlays: each
	draws its whole junction, and the strips between them stop at their cells,
	so every texel of line and shadow comes from one piece and the shadow
	is as wide on both sides of every line.
	]]
	{ name = "turn.se", node = { 3, 3 }, arms = { S = true, E = true } },
	{ name = "turn.sw", node = { 3, 3 }, arms = { S = true, W = true } },
	{ name = "branch.new", node = { 3, 3 }, arms = { N = true, E = true, W = true } },
	{ name = "branch.esw", node = { 3, 3 }, arms = { E = true, S = true, W = true } },
	{ name = "branch.nes", node = { 3, 3 }, arms = { N = true, E = true, S = true } },
	{ name = "branch.nsw", node = { 3, 3 }, arms = { N = true, S = true, W = true } },
	{ name = "branch.nesw", node = { 3, 3 }, arms = { N = true, E = true, S = true, W = true } },
	-- Straight lines: box edges (texel 3 for top and left, 12 for bottom and
	-- right) and rails. Uniform along their length, so they stretch.
	{ name = "strip.h3", polyline = { { -FAR, 3.5 }, { FAR, 3.5 } }, clip = { E = true, W = true }, outside = { N = 3 } },
	{ name = "strip.h12", polyline = { { -FAR, 12.5 }, { FAR, 12.5 } }, clip = { E = true, W = true }, outside = { S = 12 } },
	{ name = "strip.v3", polyline = { { 3.5, -FAR }, { 3.5, FAR } }, clip = { N = true, S = true }, outside = { W = 3 } },
	{ name = "strip.v12", polyline = { { 12.5, -FAR }, { 12.5, FAR } }, clip = { N = true, S = true }, outside = { E = 12 } },
}


--[[
Variants, line art only (their shadows are the base piece's): ".shine" for
pieces with a horizontal line on top (a box's top corners and edge, and
horizontal rails with their ends), ".solid" for every box corner and edge,
and ".shine.solid" for both.
]]
local SHINY = {}
for _, name in ipairs({
	"chamfer.tl", "chamfer.tr", "corner.tl", "corner.tr", "strip.h3",
	"join.left", "join.right", "join.left.chamfer", "join.right.chamfer",
	"end.e", "end.w", "fade.e", "fade.w", "tee.v3.e", "tee.v3.w", "tee.v12.w", "cross.v3",
}) do SHINY[name] = true end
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
	if SHINY[piece.name] and box then
		PIECES[#PIECES + 1] = Variant(piece, ".shine.solid", { shine = true, solid = true })
	end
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
	return { cx, cy, cx + d[1] * 2 * FAR, cy + d[2] * 2 * FAR }
end

local function BaseSegment(base)
	local at = base[2] + 0.5
	if base[1] == "h" then return { -FAR, at, FAR, at } end
	return { at, -FAR, at, FAR }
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
or beyond a chamfer's cut. cut gives the corner's inward directions, and
how far from that corner the cut lies (9.5 by default). The line's own
texels count as outside, so the glow starts at the line.
all: an inverted corner (a join). Its outside is the quarter beyond every
line at once, and with a cut only the part the cut fences off.
]]
local function Outside(outside, x, y)
	local beyond = {
		N = outside.N and y < outside.N + 1,
		S = outside.S and y > outside.S,
		W = outside.W and x < outside.W + 1,
		E = outside.E and x > outside.E,
	}
	local cut, cutOff = outside.cut, false
	if cut then
		local cx = cut[1] > 0 and x or CELL - x
		local cy = cut[2] > 0 and y or CELL - y
		cutOff = cx + cy < (cut[3] or 9.5)
	end
	if outside.all then
		for side in pairs(beyond) do
			if outside[side] and not beyond[side] then return false end
		end
		return not cut or cutOff
	end
	return beyond.N or beyond.S or beyond.W or beyond.E or cutOff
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

-- The directions a piece's shadow is cut off in, as a string ("ES").
local function Clip(shape)
	local clip = shape.clip
	if shape.fade then
		-- The tip fades out by itself; only the continuing side is cut.
		clip = { [shape.fade] = true }
	elseif not clip then
		clip = shape.arms
	end
	local text = ""
	for _, direction in ipairs({ "N", "E", "S", "W" }) do
		if clip[direction] then text = text .. direction end
	end
	return text
end

-- The first lit texel is one step inside the line. At a foot the band
-- narrows towards that texel while its intensity fades to zero.
local function LightValue(tier, distance, width)
	local d = math.max(0, distance - 1) / width ^ 0.94
	local band = tier.peak * math.exp(-(d / tier.spread) ^ 2)
	local core = tier.core * math.exp(-d / tier.coreReach)
	return Clamp(band + core) * width ^ 0.48 * (1 - Clamp((d + 1) / tier.reach) ^ 3)
end

-- Keep the bright rim against the straight runs. Bend the diffuse band
-- along a quarter circle tangent to both runs before the strip starts.
local function ChamferDistance(segments, x, y, radius)
	local a = math.abs(x - segments[1][1])
	local b = math.abs(y - segments[3][2])
	local d = math.min(a, b)
	-- The last drawn texel centre sits half a texel before the seam.
	if math.max(a, b) >= radius - 0.5 then return d end
	local dx, dy = radius - a, radius - b
	local arc = radius - math.sqrt(dx * dx + dy * dy)
	return d + (arc - d) * Clamp((d - 1) / 3)
end

-- The texels a glow step grows around: where the glow starts, inside the
-- line (see Outside), on each axis the piece has a box side on.
local function StepCentre(outside)
	return outside.W and 4 or outside.E and 12 or nil, outside.N and 4 or outside.S and 12 or nil
end

-- Segments moved `step` times closer to the step's centre. Ends out past
-- the cell (FAR, mirrored or doubled) stay, so the line still runs on.
local function Shrunk(segments, outside, step)
	local cx, cy = StepCentre(outside)
	local function Far(v) return v >= FAR or v <= CELL - FAR end
	local function X(x) return (cx and not Far(x)) and cx + (x - cx) / step or x end
	local function Y(y) return (cy and not Far(y)) and cy + (y - cy) / step or y end
	local shrunk = {}
	for index, s in ipairs(segments) do
		shrunk[index] = { X(s[1]), Y(s[2]), X(s[3]), Y(s[4]), s[5] }
	end
	return shrunk
end

-- The outside of a grown piece: its sides sit at the centre and stay; a
-- chamfer's cut (cx + cy < 9.5 from the corner) moves closer to it.
local function Cut(outside, step)
	if not outside.cut then return outside end
	local grown = {}
	for key, value in pairs(outside) do grown[key] = value end
	local cut = outside.cut
	grown.cut = { cut[1], cut[2], 8 + ((cut[3] or 9.5) - 8) / step }
	return grown
end

-- Shadow of a piece in one tier, SHADOW_CELL x SHADOW_CELL alphas.
local function DrawShadow(shape, tier)
	local segments = {}
	if shape.polyline then
		segments = Polyline(shape.polyline)
	else
		for direction in pairs(shape.arms) do
			local arm = Arm(shape.node, direction)
			arm.direction = direction
			segments[#segments + 1] = arm
		end
	end
	-- Rail ends share their strip's dividing line, including at a tee.
	local boundary = shape.outside
	if shape.name:match("^end%.") or shape.fade or shape.name:match("^tee%.") then
		local horizontal = shape.arms.E or shape.arms.W
		boundary = horizontal and { N = 3 } or { W = 3 }
	end
	-- A chamfer's inner step is opaque line too. Glows light it like the rest
	-- of the line, or it draws a dark (glow) or bright (glowInner) diagonal
	-- over the corner.
	local step = tier.glow and shape.inner and Polyline(shape.inner)
	if tier.step then
		segments, step, boundary = Shrunk(segments, boundary, tier.step), step and Shrunk(step, boundary, tier.step), Cut(boundary, tier.step)
	end
	if step then
		for _, s in ipairs(step) do segments[#segments + 1] = s end
	end
	local function OnStep(x, y)
		if not step then return false end
		for _, s in ipairs(step) do
			if Distance(x, y, s[1], s[2], s[3], s[4]) < 0.5 then return true end
		end
		return false
	end
	local texels = {}
	for sy = 0, SHADOW_CELL - 1 do
		for sx = 0, SHADOW_CELL - 1 do
			local x, y = sx - PAD + 0.5, sy - PAD + 0.5
			local alpha = 0
			local skip
			if tier.outside then
				skip = boundary and not Outside(boundary, x, y) and not OnStep(x, y)
			elseif tier.glowInner then
				skip = not boundary or Outside(boundary, x, y) or OnStep(x, y)
			elseif tier.inside then
				-- Box pieces only, and only their inside, past the line.
				skip = not shape.outside or Outside(shape.outside, x, y)
			end
			if not skip then
				-- Use one distance so two walls never brighten a corner twice.
				local distance = math.huge
				if tier.spread and shape.outside.cut and not shape.outside.all then
					distance = ChamferDistance(segments, x, y, tier.reach)
				else
					local side = shape.base and Side(shape.base, x, y)
					for _, s in ipairs(segments) do
						if not shape.base or s.direction == side then
							distance = math.min(distance, Distance(x, y, s[1], s[2], s[3], s[4]))
						end
					end
				end
				if tier.spread then
					alpha = LightValue(tier, distance, 1)
				else
					local t = Clamp(1 - distance / tier.reach)
					alpha = tier.peak * t ^ (tier.falloff or 2)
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

--[[
Light feet: where a lit wall meets a join corner (a tab's wall turning into
the rail), its light fades out towards the join instead of
stopping, as a rail's fade end does. A foot is a wedge: the light tier's
band across its strip (so it meets the wall's light exactly) narrowing and
dimming towards one end, so it hugs the line to its tip.
light.foot.<edge>.<end>: the edge's strip, ending to the north, south, east
or west. White; Box:SetLight tints it.
]]
local LIGHT_TIER
for _, tier in ipairs(TIERS) do
	if tier.name == "light" then LIGHT_TIER = tier end
end
local EDGE_STRIPS = { top = "strip.h3", bottom = "strip.h12", left = "strip.v3", right = "strip.v12" }
local FEET = {
	{ edge = "top", ends = { "w", "e" } }, { edge = "bottom", ends = { "w", "e" } },
	{ edge = "left", ends = { "n", "s" } }, { edge = "right", ends = { "n", "s" } },
}
local feet = {}
for _, foot in ipairs(FEET) do
	local strip
	for _, piece in ipairs(PIECES) do
		if piece.name == EDGE_STRIPS[foot.edge] then strip = piece end
	end
	for _, side in ipairs(foot.ends) do
		local texels = {}
		for y = 0, CELL - 1 do
			for x = 0, CELL - 1 do
				local cx, cy = x + 0.5, y + 0.5
				local along = (side == "e" or side == "w") and cx or cy
				if side == "w" or side == "n" then along = CELL - along end
				-- Match the strip and the tip at the first and last drawn texel centres.
				local width = 1 - Clamp((along - 1.5) / (CELL - 3))
				local alpha = 0
				if width > 0 and not Outside(strip.outside, cx, cy) then
					local a, b = strip.polyline[1], strip.polyline[2]
					alpha = LightValue(LIGHT_TIER, Distance(cx, cy, a[1], a[2], b[1], b[2]), width)
				end
				texels[y * CELL + x + 1] = { alpha, alpha }
			end
		end
		feet[#feet + 1] = { name = "light.foot." .. foot.edge .. "." .. side, texels = texels }
	end
end

-- Rails.tga: the line pieces, then the light feet.
local rails, railCells = {}, {}
for index, piece in ipairs(PIECES) do
	local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
	railCells[index] = { column = column, row = row, texels = DrawLine(piece) }
	rails[piece.name] = railCells[index]
end
for _, foot in ipairs(feet) do
	local index = #railCells + 1
	local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
	railCells[index] = { column = column, row = row, texels = foot.texels }
	rails[foot.name] = railCells[index]
end
local railWidth = COLUMNS * CELL
local railHeight = PowerOfTwo(math.ceil(#railCells / COLUMNS) * CELL)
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
		if tier.only and not tier.only[shape.name] then goto continue end
		local column, row = index % COLUMNS, math.floor(index / COLUMNS)
		local cell = { column = column, row = row, texels = DrawShadow(shape, tier) }
		shadowAt[row * COLUMNS + column] = cell
		shadows[tier.name][shape.name] = cell
		index = index + 1
		::continue::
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

--[[
Icons.tga: the glyphs the components draw (white; tinted in use). Strokes
of half-width w around segments or a ring, and dots of radius w, in
ICON x ICON cells.
]]
local ICON = 32
local GLYPHS = {
	{ name = "check", w = 1.9, lines = { { 7.5, 16.5, 13.5, 22.5 }, { 13.5, 22.5, 24.5, 9.5 } } },
	{ name = "chevron", w = 1.6, lines = { { 9.5, 13, 16, 19.5 }, { 16, 19.5, 22.5, 13 } } },
	{ name = "close", w = 1.6, lines = { { 10, 10, 22, 22 }, { 22, 10, 10, 22 } } },
	{ name = "search", w = 1.6, ring = { 14, 14, 6.5 }, lines = { { 19.2, 19.2, 25, 25 } } },
	-- A drag handle's two columns of three dots.
	{ name = "grip", w = 2.2, lines = {}, dots = {
		{ 12.5, 9 }, { 19.5, 9 }, { 12.5, 16 }, { 19.5, 16 }, { 12.5, 23 }, { 19.5, 23 },
	} },
	-- A resize grip's diagonal strokes, in the bottom-right corner.
	{ name = "resize", w = 1.4, lines = { { 27, 9, 9, 27 }, { 27, 15, 15, 27 }, { 27, 21, 21, 27 } } },
	{ name = "bullet", w = 4, lines = {}, dots = { { 16, 16 } } },
}
local function GlyphAlpha(glyph, x, y)
	local distance = math.huge
	for _, line in ipairs(glyph.lines) do
		distance = math.min(distance, Distance(x, y, line[1], line[2], line[3], line[4]))
	end
	for _, dot in ipairs(glyph.dots or {}) do
		local dx, dy = x - dot[1], y - dot[2]
		distance = math.min(distance, math.sqrt(dx * dx + dy * dy))
	end
	if glyph.ring then
		local dx, dy = x - glyph.ring[1], y - glyph.ring[2]
		distance = math.min(distance, math.abs(math.sqrt(dx * dx + dy * dy) - glyph.ring[3]))
	end
	return Clamp(glyph.w - distance + 0.5)
end
local iconWidth = PowerOfTwo(#GLYPHS * ICON)
WriteTga(OUT .. "/Icons.tga", iconWidth, ICON, function(x, y)
	local glyph = GLYPHS[math.floor(x / ICON) + 1]
	if not glyph then return 0, 0 end
	return 255, Byte(GlyphAlpha(glyph, x % ICON + 0.5, y + 0.5))
end)

--[[
Fill.tga: an optional bevelled background (Box bevel = true), white and
tinted with the fill colour: full at the top, darker towards the bottom.
Uniform across, so it stretches to any width.
]]
local FILL_WIDTH, FILL_HEIGHT = 8, 64
WriteTga(OUT .. "/Fill.tga", FILL_WIDTH, FILL_HEIGHT, function(_, y)
	local t = (y + 0.5) / FILL_HEIGHT
	local grey = 1 - 0.3 * t ^ 1.4
	return Byte(grey), 255
end)

--[[
Bloom.tga: light rising from the middle of a bottom line, as a header's
halo: brightest where it meets the line, fading upwards and out to the
sides in a half ellipse as wide and tall as the cell, with a narrow core
along the line. White; tinted and added in use, so its colour is a theme
token. Soft: the light stays well under full.
]]
local BLOOM_WIDTH, BLOOM_HEIGHT = 128, 32
local BLOOM_PEAK, BLOOM_CORE = 0.55, 0.3
WriteTga(OUT .. "/Bloom.tga", BLOOM_WIDTH, BLOOM_HEIGHT, function(x, y)
	-- u across (-1 to 1), v up from the bottom edge (0 to 1).
	local u = (x + 0.5) / BLOOM_WIDTH * 2 - 1
	local v = (BLOOM_HEIGHT - y - 0.5) / BLOOM_HEIGHT
	local glow = Clamp(1 - math.sqrt(u * u + v * v)) ^ 2
	local core = (1 - u * u) * math.exp(-v * 12)
	return 255, Byte(Clamp(BLOOM_PEAK * glow + BLOOM_CORE * core))
end)

-- Left cell: tinted facets, bevel and halo. The right cell adds white
-- light to the core and upper bevel, even on a saturated tint.
local DIAMOND = 64
WriteTga(OUT .. "/Diamond.tga", DIAMOND * 2, DIAMOND, function(x, y)
	local half = DIAMOND / 2
	local u = (x % DIAMOND + 0.5 - half) / (half / 3)
	local v = (y + 0.5 - half) / (half / 3)
	local distance = math.abs(u) + math.abs(v)
	local bevel = distance > 0.72 and distance <= 1

	if x >= DIAMOND then
		if bevel and v < 0 then return 255, u < 0 and 210 or 135 end
		return 255, Byte(Clamp(1 - distance / 0.65))
	end
	if distance > 1.24 then
		local radius = math.sqrt(u * u + v * v) / 3
		return 255, Byte(Clamp(1 - radius) ^ 2)
	end
	if distance > 1 then return 60, 235 end
	if bevel then return v < 0 and SHINE or GREY, 255 end

	-- Four triangular faces meet at the bright centre.
	if math.abs(u) > math.abs(v) then return u < 0 and 215 or 175, 255 end
	return v < 0 and 255 or 115, 255
end)

-- A continuous edge wash with a narrower, brighter centre. One alpha
-- mask keeps the peak bounded even where the two profiles meet.
local BEAM_SIZE = 128
WriteTga(OUT .. "/Beam.tga", BEAM_SIZE, BEAM_SIZE, function(x, y)
	local u = (x + 0.5) / BEAM_SIZE * 2 - 1
	local v = (BEAM_SIZE - y - 0.5) / BEAM_SIZE
	local wash = 0.46 * (1 - v) ^ 3
	local spot = 0.54 * math.exp(-8 * u * u - 10 * v)
	return 255, Byte(wash + spot)
end)

-- A brighter, wider edge light for rows that need a stronger emphasis.
WriteTga(OUT .. "/BeamStrong.tga", BEAM_SIZE, BEAM_SIZE, function(x, y)
	local u = (x + 0.5) / BEAM_SIZE * 2 - 1
	local v = (BEAM_SIZE - y - 0.5) / BEAM_SIZE
	local wash = 0.50 * (1 - v) ^ 2
	local spot = 0.50 * math.exp(-5 * u * u - 4 * v)
	return 255, Byte(wash + spot)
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
for _, foot in ipairs(feet) do
	local cell = rails[foot.name]
	lines[#lines + 1] = string.format("\t\t[%q] = { %d, %d },", foot.name, cell.column, cell.row)
end
lines[#lines + 1] = "\t} },"
lines[#lines + 1] = string.format("\tshadows = { file = \"Shadows\", width = %d, height = %d, tiers = {", shadowWidth, shadowHeight)
for _, tier in ipairs(TIERS) do
	lines[#lines + 1] = string.format("\t\t%s = {", tier.name)
	for _, shape in ipairs(shapes) do
		local cell = shadows[tier.name][shape.name]
		if cell then
			lines[#lines + 1] = string.format("\t\t\t[%q] = { %d, %d, %q },", shape.name, cell.column, cell.row, Clip(shape))
		end
	end
	lines[#lines + 1] = "\t\t},"
end
lines[#lines + 1] = "\t} },"
lines[#lines + 1] = string.format("\tfill = { file = \"Fill\", width = %d, height = %d },", FILL_WIDTH, FILL_HEIGHT)
lines[#lines + 1] = string.format("\tbloom = { file = \"Bloom\", width = %d, height = %d },", BLOOM_WIDTH, BLOOM_HEIGHT)
lines[#lines + 1] = string.format("\tbeam = { file = \"Beam\", width = %d, height = %d },", BEAM_SIZE, BEAM_SIZE)
lines[#lines + 1] = string.format("\tbeamStrong = { file = \"BeamStrong\", width = %d, height = %d },", BEAM_SIZE, BEAM_SIZE)
lines[#lines + 1] = string.format("\ticons = { file = \"Icons\", width = %d, height = %d, cell = %d, glyphs = {", iconWidth, ICON, ICON)
for index, glyph in ipairs(GLYPHS) do
	lines[#lines + 1] = string.format("\t\t%s = %d,", glyph.name, index - 1)
end
lines[#lines + 1] = "\t} },"
lines[#lines + 1] = "}"
local file = assert(io.open(OUT .. "/Atlas.lua", "wb"))
file:write(table.concat(lines, "\n"), "\n")
file:close()

print(string.format("%s: Rails.tga %dx%d (%d pieces), Shadows.tga %dx%d (%d per tier), Atlas.lua",
	OUT, railWidth, railHeight, #PIECES, shadowWidth, shadowHeight, #shapes))

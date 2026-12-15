local usage = "luajit scripts/bake-symbols.lua [output dir]"
local OUT = arg[1] or "FramesUI/Art"
if OUT == "--help" then print(usage); return end

--[[
Bakes the SVG symbols of symbols/manifest.lua into game art: every symbol in
every finish, in CELL x CELL cells of Symbols.tga, and their cells in
Symbols.lua.

A symbol's native size is a 20 pixel cell with a glyph of about 16, the
size of Blizzard's yellow glyphs. It is baked SCALE times larger, so round
ends stay round when it is drawn larger than that: its 24-unit design grid
spans VIEW texels (a symbol that isn't square fits into VIEW x VIEW and
keeps its shape), in the middle of a CELL texel cell. The edges and the
shadow are EDGE texels, half a pixel at the native size.

rsvg-convert renders the SVG at SUPER times the bake size, and ImageMagick
grows it and scales it down into a coverage mask. The finish is drawn here,
texel by texel, from that mask: the gradient fill, the light and dark edges
and the shadow. Needs rsvg-convert, ImageMagick and curl (for sources not
in symbols/svg/ yet).
]]

local MANIFEST = "symbols/manifest.lua"
local SOURCES = "symbols/svg"
local SCALE, SUPER = 4, 4
local CELL, VIEW = 20 * SCALE, 16 * SCALE
local EDGE = SCALE / 2
local WIDTH = 1024
local COLUMNS = math.floor(WIDTH / CELL)

local manifest = dofile(MANIFEST)

local function Run(command)
	local ok = os.execute(command)
	return ok == true or ok == 0
end

local function Exists(path)
	local file = io.open(path, "rb")
	if file then file:close() end
	return file ~= nil
end

-- symbols/svg/<name>.svg, downloaded on first use: the filled variant, or
-- the symbol itself when it has none (chevrons and arrows are solid).
local function Source(name)
	local path = string.format("%s/%s.svg", SOURCES, name)
	if Exists(path) then return path end
	for _, variant in ipairs({ name .. "-fill", name }) do
		local url = string.format(manifest.source, variant)
		if Run(string.format("curl -fsSL -m 30 '%s' -o '%s'", url, path)) then return path end
	end
	os.remove(path)
	error("no source for symbol " .. name .. " at " .. manifest.source:format(name))
end

-- Coverage of every texel of the cell, 0 to 1, row by row.
local function Mask(symbol)
	local name = symbol[1]
	local grow = (symbol.grow or 0) * SCALE * SUPER
	local command = string.format(
		"rsvg-convert -a -w %d -h %d '%s' | magick png:- -alpha extract %s"
			.. " -background black -gravity center -extent %dx%d -filter Box -resize %dx%d -depth 8 gray:-",
		VIEW * SUPER, VIEW * SUPER, Source(name),
		grow > 0 and string.format("-morphology Dilate Disk:%g", grow) or "",
		CELL * SUPER, CELL * SUPER, CELL, CELL)
	local pipe = assert(io.popen(command, "r"))
	local bytes = pipe:read("*a")
	pipe:close()
	assert(#bytes == CELL * CELL, "could not render symbol " .. name)
	local mask = {}
	for index = 1, #bytes do mask[index] = bytes:byte(index) / 255 end
	return mask
end

local function Clamp(value) return math.max(0, math.min(1, value)) end

local function Byte(value)
	return math.floor(Clamp(value) * 255 + 0.5)
end

local function Color(hex)
	return {
		tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
	}
end

local function Mix(from, to, t)
	return {
		from[1] + (to[1] - from[1]) * t, from[2] + (to[2] - from[2]) * t, from[3] + (to[3] - from[3]) * t,
	}
end

-- A reader for a CELL x CELL grid: 0 outside it.
local function Reader(values)
	return function(x, y)
		if x < 0 or y < 0 or x >= CELL or y >= CELL then return 0 end
		return values[y * CELL + x + 1]
	end
end

-- Coverage EDGE texels from (x, y) towards the top-left (-1) or the
-- bottom-right (1), read between texels: a neighbour at (x + EDGE, y + EDGE)
-- is 1.4 times further, and would draw a diagonal edge too deep.
local DIAGONAL = math.sqrt(0.5) * EDGE
local function Toward(At, x, y, side)
	local sx, sy = x + side * DIAGONAL, y + side * DIAGONAL
	local x0, y0 = math.floor(sx), math.floor(sy)
	local fx, fy = sx - x0, sy - y0
	local top = At(x0, y0) * (1 - fx) + At(x0 + 1, y0) * fx
	local bottom = At(x0, y0 + 1) * (1 - fx) + At(x0 + 1, y0 + 1) * fx
	return top * (1 - fy) + bottom * fy
end

-- A new grid with value(At, x, y) in every texel.
local function Map(At, value)
	local values = {}
	for y = 0, CELL - 1 do
		for x = 0, CELL - 1 do values[y * CELL + x + 1] = value(At, x, y) end
	end
	return Reader(values)
end

local function Dilate(At, x, y)
	return math.max(At(x, y), At(x - 1, y), At(x + 1, y), At(x, y - 1), At(x, y + 1))
end

local function Blur(At, x, y)
	local sum = 0
	for dy = -1, 1 do
		for dx = -1, 1 do sum = sum + At(x + dx, y + dy) * (2 - math.abs(dx)) * (2 - math.abs(dy)) end
	end
	return sum / 16
end

-- The shadow's coverage: the mask EDGE texels down and right, grown by EDGE
-- texels and softened as much.
local function ShadowMask(At)
	local shadow = Map(At, function(_, x, y) return At(x - EDGE, y - EDGE) end)
	for _ = 1, EDGE do shadow = Map(shadow, Dilate) end
	for _ = 1, EDGE do shadow = Map(shadow, Blur) end
	return shadow
end

-- The finished cell: pixels[y * CELL + x + 1] = { r, g, b, a }, straight alpha.
local function Finish(mask, finish)
	local At = Reader(mask)
	local Shadow = ShadowMask(At)
	-- The gradient runs over the symbol's own extent, not the cell's.
	local low, high = math.huge, -math.huge
	for y = 0, CELL - 1 do
		for x = 0, CELL - 1 do
			if At(x, y) > 0.5 then
				local along = y + finish.tilt * x
				low, high = math.min(low, along), math.max(high, along)
			end
		end
	end
	local top, bottom = Color(finish.top), Color(finish.bottom)
	local light, edge = Color(finish.light), Color(finish.edge)
	local pixels = {}
	for y = 0, CELL - 1 do
		for x = 0, CELL - 1 do
			local cover = At(x, y)
			local color = Mix(top, bottom, Clamp((y + finish.tilt * x - low) / math.max(1, high - low)))
			color = Mix(color, light, math.max(0, cover - Toward(At, x, y, -1)) * finish.lightAlpha)
			color = Mix(color, edge, math.max(0, cover - Toward(At, x, y, 1)) * finish.edgeAlpha)
			local shadow = Shadow(x, y) * finish.shadow
			local alpha = cover + shadow * (1 - cover)
			-- The shadow is black: over it, the symbol keeps its share.
			local share = alpha > 0 and cover / alpha or 0
			pixels[y * CELL + x + 1] = { color[1] * share, color[2] * share, color[3] * share, alpha }
		end
	end
	return pixels
end

local function UInt16(value)
	return string.char(value % 256, math.floor(value / 256))
end

-- An uncompressed 32-bit top-left TGA. pixel(x, y) returns r, g, b, a (0 to 255).
local function WriteTga(path, width, height, pixel)
	local bytes = {
		string.char(0, 0, 2), string.rep("\0", 5), UInt16(0), UInt16(0), UInt16(width), UInt16(height),
		string.char(32, 0x28),
	}
	for y = 0, height - 1 do
		for x = 0, width - 1 do
			local r, g, b, a = pixel(x, y)
			bytes[#bytes + 1] = string.char(b, g, r, a)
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

-- Every symbol in every finish, finish by finish.
local cells, byIndex = {}, {}
for _, finish in ipairs(manifest.finishes) do
	cells[finish.name] = {}
end
local masks = {}
for _, symbol in ipairs(manifest.symbols) do masks[symbol[1]] = Mask(symbol) end
for _, finish in ipairs(manifest.finishes) do
	for _, symbol in ipairs(manifest.symbols) do
		local index = #byIndex
		local cell = { column = index % COLUMNS, row = math.floor(index / COLUMNS) }
		cell.pixels = Finish(masks[symbol[1]], finish)
		cells[finish.name][symbol[1]] = cell
		byIndex[index + 1] = cell
	end
end

local height = PowerOfTwo(math.ceil(#byIndex / COLUMNS) * CELL)
WriteTga(OUT .. "/Symbols.tga", WIDTH, height, function(x, y)
	local cell = byIndex[math.floor(y / CELL) * COLUMNS + math.floor(x / CELL) + 1]
	if not cell or x >= COLUMNS * CELL then return 0, 0, 0, 0 end
	local pixel = cell.pixels[(y % CELL) * CELL + x % CELL + 1]
	return Byte(pixel[1]), Byte(pixel[2]), Byte(pixel[3]), Byte(pixel[4])
end)

-- Symbols.lua: where every symbol is, and the manifest's order.
local lines = {
	"-- Generated by scripts/bake-symbols.lua. Do not edit.",
	"local FUI = LibStub(\"FramesUI-1.0\")",
	"if not FUI.__building then return end",
	"",
	"FUI.Atlas.symbols = {",
	string.format("\tfile = \"Symbols\", width = %d, height = %d, cell = %d,", WIDTH, height, CELL),
	"\torder = {",
}
for _, symbol in ipairs(manifest.symbols) do
	lines[#lines + 1] = string.format("\t\t%q,", symbol[1])
end
lines[#lines + 1] = "\t},"
lines[#lines + 1] = "\tfinishes = {"
for _, finish in ipairs(manifest.finishes) do
	lines[#lines + 1] = string.format("\t\t%s = {", finish.name)
	for _, symbol in ipairs(manifest.symbols) do
		local cell = cells[finish.name][symbol[1]]
		lines[#lines + 1] = string.format("\t\t\t[%q] = { %d, %d },", symbol[1], cell.column, cell.row)
	end
	lines[#lines + 1] = "\t\t},"
end
lines[#lines + 1] = "\t},"
lines[#lines + 1] = "}"
local file = assert(io.open(OUT .. "/Symbols.lua", "wb"))
file:write(table.concat(lines, "\n"), "\n")
file:close()

print(string.format("%s: Symbols.tga %dx%d (%d symbols, %d finishes), Symbols.lua",
	OUT, WIDTH, height, #manifest.symbols, #manifest.finishes))

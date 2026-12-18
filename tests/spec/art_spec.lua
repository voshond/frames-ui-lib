local Helpers = require("helpers")

local ART = { "Rails.tga", "Shadows.tga", "Diamond.tga", "Beam.tga", "BeamStrong.tga", "Atlas.lua" }

-- An uncompressed 32-bit TGA: width, height and a pixel reader (grey, alpha).
local function ReadTga(bytes)
	local width = bytes:byte(13) + bytes:byte(14) * 256
	local height = bytes:byte(15) + bytes:byte(16) * 256
	return width, height, function(x, y)
		local offset = 18 + (y * width + x) * 4
		return bytes:byte(offset + 1), bytes:byte(offset + 4)
	end
end

local function LoadAtlas()
	local chunk = assert(loadfile("FramesUI/Art/Atlas.lua"))
	local FUI = { __building = true }
	setfenv(chunk, setmetatable({ LibStub = function() return FUI end }, { __index = _G }))
	chunk()
	return FUI.Atlas
end

-- Reads one cell of Rails.tga: pixel(x, y) inside the 16x16 cell.
local function RailCell(name)
	local atlas = LoadAtlas()
	local cell = assert(atlas.rails.pieces[name], name)
	local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Rails.tga"))
	return function(x, y) return pixel(cell[1] * 16 + x, cell[2] * 16 + y) end
end

describe("Generated border art #art", function()
	it("matches the generator byte for byte", function()
		local pipe = io.popen("mktemp -d")
		local dir = pipe:read("*l")
		pipe:close()
		local chunk = assert(loadfile("scripts/generate-art.lua"))
		setfenv(chunk, setmetatable({ arg = { dir }, print = function() end }, { __index = _G }))
		chunk()
		for _, file in ipairs(ART) do
			assert.equals(Helpers.ReadFile(dir .. "/" .. file), Helpers.ReadFile("FramesUI/Art/" .. file),
				file .. " differs; regenerate with luajit scripts/generate-art.lua")
			os.remove(dir .. "/" .. file)
		end
		os.remove(dir)
	end)

	it("lights the whole beam edge with a tighter central hotspot", function()
		local width, height, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Beam.tga"))
		local function Alpha(x, y)
			local _, alpha = pixel(x, y)
			return alpha
		end
		local edge = height - 1
		for x = 0, width - 1 do
			assert.is_true(Alpha(x, edge) > 0)
			assert.equals(0, Alpha(x, 0))
		end
		assert.is_true(Alpha(width / 2, edge) > 1.5 * Alpha(width / 4, edge))
		assert.is_true(Alpha(width / 2, height / 2) < Alpha(0, edge))
	end)

	it("gives the strong beam a wider and deeper hotspot", function()
		local _, _, normal = ReadTga(Helpers.ReadFile("FramesUI/Art/Beam.tga"))
		local _, _, strong = ReadTga(Helpers.ReadFile("FramesUI/Art/BeamStrong.tga"))
		local _, normalWidth = normal(32, 127)
		local _, strongWidth = strong(32, 127)
		local _, normalDepth = normal(64, 64)
		local _, strongDepth = strong(64, 64)
		assert.is_true(strongWidth > normalWidth)
		assert.is_true(strongDepth > normalDepth)
	end)

	it("draws every opaque line texel in one grey, so pieces never step or stripe", function()
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Rails.tga"))
		-- Chamfers add Blizzard's darker inner step (114 here, 170 under a
		-- shiny top); shiny pieces draw their top line in 247. Light feet are light,
		-- not line: they peak opaque at the line, in their own grey.
		local lines = {}
		for name, cell in pairs(LoadAtlas().rails.pieces) do
			if not name:match("^light%.") then lines[name] = cell end
		end
		for name, cell in pairs(lines) do
			local allowed = { [165] = true }
			local chamfer = name:match("chamfer") ~= nil
			if name:match("%.shine") then
				allowed[247] = true
				if chamfer then allowed[170] = true end
			elseif chamfer then
				allowed[114] = true
			end
			for y = 0, 15 do
				for x = 0, 15 do
					local grey, alpha = pixel(cell[1] * 16 + x, cell[2] * 16 + y)
					if alpha == 255 then
						assert.is_true(allowed[grey] == true, string.format("%s texel %d,%d: grey %d", name, x, y, grey))
					end
				end
			end
		end
	end)

	it("gives cards and buttons a shiny top like the tooltip border", function()
		local strip, shine = RailCell("strip.h3"), RailCell("strip.h3.shine")
		assert.equals(165, (strip(8, 3)))
		assert.equals(247, (shine(8, 3)))
		local corner = RailCell("chamfer.tl.shine")
		assert.equals(247, (corner(8, 3)))
		assert.equals(247, (corner(4, 4)))
		assert.equals(170, (corner(5, 4)))
		-- The wall below the chamfer keeps the side grey.
		assert.equals(165, (corner(3, 10)))
	end)

	it("keeps a solid piece's halo outside the box only", function()
		local plain, solid = RailCell("strip.h3"), RailCell("strip.h3.solid")
		for y = 0, 3 do assert.equals(select(2, plain(8, y)), select(2, solid(8, y)), "row " .. y) end
		assert.equals(136, select(2, plain(8, 4)))
		assert.equals(0, select(2, solid(8, 4)))
		assert.equals(0, select(2, solid(8, 5)))
		local corner = RailCell("chamfer.tl.solid")
		assert.equals(255, select(2, corner(5, 4)), "the chamfer's inner step is line, not halo")
		assert.equals(0, select(2, corner(6, 6)))
	end)

	it("has an inset tier that only shades the inside of a box", function()
		local atlas = LoadAtlas()
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Shadows.tga"))
		local span = atlas.cell + 2 * atlas.pad
		local cell = atlas.shadows.tiers.inset["strip.v3"]
		local function Alpha(x) return select(2, pixel(cell[1] * span + x, cell[2] * span + span / 2)) end
		local line = atlas.pad + 3
		assert.equals(0, Alpha(line - 1))
		assert.equals(0, Alpha(line))
		assert.is_true(Alpha(line + 1) > Alpha(line + 2))
		assert.is_true(Alpha(line + 2) > 0)
		-- Pieces that are no box edge have no inset shade.
		local tee = atlas.shadows.tiers.inset["tee.h3.s"]
		for y = 0, span - 1 do
			for x = 0, span - 1 do assert.equals(0, select(2, pixel(tee[1] * span + x, tee[2] * span + y))) end
		end
	end)

	it("matches tab light across corners, strips and tapered feet", function()
		local atlas = LoadAtlas()
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Shadows.tga"))
		local span = atlas.cell + 2 * atlas.pad
		local function Light(name, x, y)
			local cell = atlas.shadows.tiers.light[name]
			return select(2, pixel(cell[1] * span + atlas.pad + x, cell[2] * span + atlas.pad + y))
		end
		local foot = RailCell("light.foot.left.s")
		for x = 1, 14 do
			local strip = Light("strip.v3", x, 8)
			assert.equals(strip, Light("chamfer.tl", x, 14))
			assert.equals(strip, Light("chamfer.tr", 15 - x, 14))
			assert.equals(strip, select(2, foot(x, 0)))
			assert.equals(0, select(2, foot(x, 15)))
		end
		assert.equals(0, Light("chamfer.tl", 4, 4))
		assert.is_true(Light("chamfer.tl", 5, 5) > Light("corner.tl", 5, 5))
		assert.equals(Light("strip.v3", 5, 8), Light("corner.tl", 5, 5))
		assert.is_true(select(2, foot(4, 9)) > select(2, foot(7, 9)))
	end)

	it("draws a bevelled fill, full at the top and darker at the bottom", function()
		local width, height, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Fill.tga"))
		assert.equals(8, width)
		assert.is_true(pixel(4, 0) > 250)
		assert.is_true(pixel(4, height - 1) < pixel(4, height / 2))
		assert.equals(pixel(0, 10), pixel(7, 10))
	end)

	it("has a glow tier that only lights the outside of a box", function()
		local atlas = LoadAtlas()
		assert.is_not_nil(atlas.shadows.tiers.glow["chamfer.tl"])
		assert.is_not_nil(atlas.shadows.tiers.glow["strip.h3"])
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Shadows.tga"))
		local span = atlas.cell + 2 * atlas.pad
		local function Alpha(tier, x)
			local cell = atlas.shadows.tiers[tier]["strip.v3"]
			return select(2, pixel(cell[1] * span + x, cell[2] * span + span / 2))
		end
		-- Left of the line (texel 3 + pad) both reach out; right of it, inside
		-- the box, only the shadow does.
		local line = atlas.pad + 3
		assert.is_true(Alpha("outer", line - 4) > 0)
		assert.is_true(Alpha("glow", line - 4) > 0)
		assert.is_true(Alpha("outer", line + 4) > 0)
		assert.equals(0, Alpha("glow", line + 4))
		assert.equals(0, Alpha("glowInner", line - 4))
		assert.is_true(Alpha("glowInner", line + 4) > 0)
		for x = 0, span - 1 do
			assert.equals(Alpha("glowBoth", x), Alpha("glow", x) + Alpha("glowInner", x))
		end
	end)

	it("glows a chamfer's whole line, inner step included, so no line crosses the corner", function()
		local atlas = LoadAtlas()
		local _, _, shadows = ReadTga(Helpers.ReadFile("FramesUI/Art/Shadows.tga"))
		local span = atlas.cell + 2 * atlas.pad
		local function Alpha(tier, name, x, y)
			local cell = atlas.shadows.tiers[tier][name]
			return select(2, shadows(cell[1] * span + atlas.pad + x, cell[2] * span + atlas.pad + y))
		end
		local peak = Alpha("glow", "strip.v3", 3, 8)
		assert.is_true(peak > 0)
		-- Distances to mirrored lines round a texel either way.
		local function Peak(alpha, message)
			assert.is_true(math.abs(alpha - peak) <= 1, string.format("%s: expected %d, got %d", message, peak, alpha))
		end
		local checked = 0
		for name in pairs(atlas.shadows.tiers.glow) do
			if name:match("chamfer") then
				local line = RailCell(name)
				for y = 1, 14 do
					for x = 1, 14 do
						if select(2, line(x, y)) == 255 then
							local at = string.format("%s texel %d,%d", name, x, y)
							Peak(Alpha("glow", name, x, y), "glow " .. at)
							Peak(Alpha("glowBoth", name, x, y), "glowBoth " .. at)
							assert.equals(0, Alpha("glowInner", name, x, y), "glowInner " .. at)
							checked = checked + 1
						end
					end
				end
			end
		end
		assert.is_true(checked > 0)
		-- glowInner starts right behind the step, as bright as behind a wall.
		assert.is_true(Alpha("glowInner", "chamfer.tl", 5, 5) >= Alpha("glowInner", "strip.v3", 4, 8))
	end)

	it("turns a side tab's bottom line down into the wall it stands on", function()
		-- join.se: from the east at the tab's bottom line (texel 12) down the
		-- right wall (texel 12); join.sw mirrors it onto a left wall.
		local se, sw = RailCell("join.se"), RailCell("join.sw")
		for x = 12, 15 do assert.equals(255, select(2, se(x, 12)), "se across " .. x) end
		for y = 12, 15 do assert.equals(255, select(2, se(12, y)), "se down " .. y) end
		assert.equals(0, select(2, se(6, 6)))
		for x = 0, 3 do assert.equals(255, select(2, sw(x, 12)), "sw across " .. x) end
		for y = 12, 15 do assert.equals(255, select(2, sw(3, y)), "sw down " .. y) end
		-- The chamfered one cuts the turn's outer corner like join.left.chamfer.
		local cut = RailCell("join.se.chamfer")
		assert.is_true(select(2, cut(12, 12)) < 255, "the turn's corner is cut off")
		assert.equals(255, select(2, cut(13, 13)))
		assert.equals(255, select(2, cut(15, 12)))
		assert.equals(255, select(2, cut(12, 15)))
	end)

	it("glows a join only in the quarter outside both of its lines", function()
		local atlas = LoadAtlas()
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Shadows.tga"))
		local span = atlas.cell + 2 * atlas.pad
		local function Alpha(tier, name, x, y)
			local cell = atlas.shadows.tiers[tier][name]
			return select(2, pixel(cell[1] * span + atlas.pad + x, cell[2] * span + atlas.pad + y))
		end
		for _, name in ipairs({ "join.se", "join.se.chamfer" }) do
			assert.is_true(Alpha("glow", name, 15, 15) > 0, name .. " outside")
			assert.equals(0, Alpha("glow", name, 8, 8), name .. " inside the tab and the panel")
			assert.equals(0, Alpha("glow", name, 15, 8), name .. " inside the tab")
			assert.equals(0, Alpha("glow", name, 8, 15), name .. " inside the panel")
			assert.is_true(Alpha("inset", name, 14, 10) > 0, name .. " inset inside")
			assert.equals(0, Alpha("inset", name, 15, 15), name .. " no inset outside")
		end
	end)

	it("draws power-of-two 32-bit top-left TGAs", function()
		for _, file in ipairs({ "Rails.tga", "Shadows.tga" }) do
			local bytes = Helpers.ReadFile("FramesUI/Art/" .. file)
			local width, height = ReadTga(bytes)
			assert.equals(2, bytes:byte(3))
			assert.equals(32, bytes:byte(17))
			assert.equals(0x28, bytes:byte(18))
			assert.equals(0, width % 16)
			assert.is_true(width == 2 ^ math.floor(math.log(width) / math.log(2) + 0.5), file)
			assert.is_true(height == 2 ^ math.floor(math.log(height) / math.log(2) + 0.5), file)
		end
	end)

	it("gives every line the tooltip border's profile across it: 0, 51, 136, line, 136, 51, 0", function()
		local pixel = RailCell("end.e")
		local alphas = {}
		for y = 0, 6 do alphas[#alphas + 1] = select(2, pixel(10, y)) end
		assert.same({ 0, 51, 136, 255, 136, 51, 0 }, alphas)
		pixel = RailCell("end.s")
		alphas = {}
		for x = 0, 6 do alphas[#alphas + 1] = select(2, pixel(x, 10)) end
		assert.same({ 0, 51, 136, 255, 136, 51, 0 }, alphas)
	end)

	it("turns a straight line into a T junction when a tee is drawn over it", function()
		local pixel = RailCell("tee.h3.s")
		-- The base line under it: the profile across row 3.
		local function Base(y) return ({ [1] = 51, [2] = 136, [3] = 255, [4] = 136, [5] = 51 })[y] or 0 end
		local function Over(x, y)
			local _, over = pixel(x, y)
			local under = Base(y)
			return math.floor(over + under * (255 - over) / 255 + 0.5)
		end
		-- The base line is untouched along its length, the stem is a full line.
		for x = 0, 15 do assert.equals(Base(3), Over(x, 3)) end
		for y = 4, 15 do assert.equals(255, Over(3, y), "stem row " .. y) end
		-- Beside the stem: the stem's halo where it is darker than the base's.
		assert.equals(136, Over(2, 8))
		assert.equals(51, Over(1, 8))
		assert.equals(136, Over(2, 4))
		assert.equals(Base(1), Over(10, 1))
	end)

	it("lists every piece the border code names", function()
		local atlas = LoadAtlas()
		for _, name in ipairs({
			"corner.tl", "corner.tr", "corner.bl", "corner.br", "join.left", "join.right", "join.se", "join.sw",
			"join.se.chamfer", "join.sw.chamfer",
			"end.e", "end.w", "end.s", "end.n", "fade.e", "fade.w", "fade.s", "fade.n",
			"tee.h3.s", "tee.h3.n", "tee.h12.n", "tee.v3.e", "tee.v3.w", "tee.v12.w", "cross.h3", "cross.v3",
		}) do
			assert.is_not_nil(atlas.rails.pieces[name], name)
			for _, tier in ipairs({ "inner", "outer" }) do assert.is_not_nil(atlas.shadows.tiers[tier][name], tier .. " " .. name) end
		end
		for _, name in ipairs({ "chamfer.tl", "chamfer.br", "strip.h3", "strip.h12", "strip.v3", "strip.v12" }) do
			assert.is_not_nil(atlas.shadows.tiers.outer[name], name)
		end
	end)

	-- Needs the proof art (scripts/proof.sh fetches it) and ImageMagick.
	it("draws lines exactly like Blizzard's left edge cell", function()
		local pipe = io.popen("find .proof-art -iname 'ui-tooltip-border.png' 2>/dev/null | head -n 1")
		local reference = pipe:read("*l")
		pipe:close()
		local magick = os.execute("command -v magick >/dev/null 2>&1")
		if not reference or reference == "" or (magick ~= 0 and magick ~= true) then
			io.stderr:write("skipped: no .proof-art reference or ImageMagick; run scripts/proof.sh first\n")
			return
		end
		pipe = io.popen("magick '" .. reference .. "' -depth 8 rgba:-")
		local raw = pipe:read("*a")
		pipe:close()
		local ours = RailCell("end.s")
		for y = 0, 15 do
			for x = 0, 6 do
				local offset = (y * 128 + x) * 4
				local _, alpha = ours(x, 10)
				assert.equals(raw:byte(offset + 4), alpha, string.format("texel %d,%d", x, y))
			end
		end
	end)
end)

local Helpers = require("helpers")

local BLIZZARD = "Interface\\Tooltips\\UI-Tooltip-Border"

local function State(region) return region.__state end

local function Near(expected, actual, message)
	assert.is_true(math.abs(expected - actual) < 1e-9, (message or "") .. ": expected " .. expected .. ", got " .. actual)
end

local function Coords(region, expected, message)
	local coords = State(region).texCoords
	assert.equals(#expected, #coords, message)
	for index, value in ipairs(expected) do Near(value, coords[index], message) end
end

local function Setup()
	local FUI = Helpers.LoadLibrary()
	local UI = FUI:New("Host")
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(200, 100)
	return FUI, UI, frame
end

-- One texel on the mock's 1080 pixel tall screen: one physical pixel.
local TEXEL = 768 / 1080

describe("Border boxes #border", function()
	it("draws every piece from the generated atlas, none from Blizzard's file", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, { corners = { tl = "chamfer", tr = "sharp", bl = "join", br = false } })
		local rails = FUI:Media("Rails")
		for _, list in ipairs({ box.corners, box.edges }) do
			for key, texture in pairs(list) do
				if key ~= "br" then
					assert.equals(rails, State(texture).texture, key)
					assert.is_false(State(texture).texture == BLIZZARD, key)
				end
			end
		end
		assert.is_false(State(box.corners.br).shown)
		assert.has_error(function() UI:Box(frame, { corners = { tl = "join" } }) end)
	end)

	it("draws whole pixels per texel: one at 1080p, two at 1440p, more for larger sizes", function()
		local FUI = Setup()
		local size, texel = FUI.Pieces.Metrics(UIParent, 14)
		Near(TEXEL, texel, "1080p texel")
		Near(14 * TEXEL, size, "1080p size")
		GetPhysicalScreenSize = function() return 2560, 1440 end
		_, texel = FUI.Pieces.Metrics(UIParent, 14)
		Near(2 * 768 / 1440, texel, "1440p texel")
		GetPhysicalScreenSize = function() return 1920, 1080 end
		_, texel = FUI.Pieces.Metrics(UIParent, 28)
		Near(3 * TEXEL, texel, "size 28 at 1080p")
		_, texel = FUI.Pieces.Metrics(UIParent, 1)
		Near(TEXEL, texel, "never under one pixel")
	end)

	it("stretches straight edges from their uniform cell", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, {})
		local rails = FUI.Atlas.rails
		local cell = rails.pieces["strip.h3"]
		local coords = State(box.edges.top).texCoords
		Near((cell[1] * 16 + 1) / rails.width, coords[1], "left")
		Near((cell[1] * 16 + 15) / rails.width, coords[2], "right")
		Near((cell[2] * 16 + 1) / rails.height, coords[3], "top")
		Near((cell[2] * 16 + 15) / rails.height, coords[4], "bottom")
	end)

	it("picks shiny and solid art by option, keeping the base shadows", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, { shine = true, halo = "outer", shadow = "outer" })
		local rails = FUI.Atlas.rails
		local function Name(texture)
			local coords = State(texture).texCoords
			for name, cell in pairs(rails.pieces) do
				if math.abs(coords[1] - (cell[1] * 16 + 1) / rails.width) < 1e-9
					and math.abs(coords[3] - (cell[2] * 16 + 1) / rails.height) < 1e-9 then
					return name
				end
			end
		end
		assert.equals("chamfer.tl.shine.solid", Name(box.corners.tl))
		assert.equals("chamfer.bl.solid", Name(box.corners.bl))
		assert.equals("strip.h3.shine.solid", Name(box.edges.top))
		assert.equals("strip.v3.solid", Name(box.edges.left))
		assert.equals("chamfer.tl", box.outline["corner.tl"].name)
		local plain = UI:Box(frame, {})
		assert.equals("chamfer.tl", Name(plain.corners.tl))
	end)

	it("turns a tab's walls into the rail, sharply or chamfered, shiny on request", function()
		local FUI, UI, frame = Setup()
		local rails = FUI.Atlas.rails
		local function Name(texture)
			local coords = State(texture).texCoords
			for name, cell in pairs(rails.pieces) do
				if math.abs(coords[1] - (cell[1] * 16 + 1) / rails.width) < 1e-9
					and math.abs(coords[3] - (cell[2] * 16 + 1) / rails.height) < 1e-9 then
					return name
				end
			end
		end
		local sharp = UI:Box(frame, { corners = { bl = "join", br = "join" }, open = { bottom = true } })
		assert.equals("join.left", Name(sharp.corners.bl))
		local cut = UI:Box(frame, {
			corners = { bl = "joinChamfer", br = "joinChamfer" }, open = { bottom = true }, joinShine = true,
		})
		assert.equals("join.left.chamfer.shine", Name(cut.corners.bl))
		assert.equals("join.right.chamfer.shine", Name(cut.corners.br))
		local rail = UI:Rail(frame, {
			axis = "h", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 }, ends = "tee", shine = true,
		})
		assert.equals("tee.v3.e.shine", Name(rail.textures.fromPiece))
		assert.equals("strip.h3.shine", Name(rail.textures.strip))
		local upright = UI:Rail(frame, {
			axis = "v", from = { frame, "TOPLEFT", 40, 0 }, to = { frame, "BOTTOMLEFT", 40, 0 }, ends = "cap", shine = true,
		})
		assert.equals("strip.v3", Name(upright.textures.strip))
	end)

	it("stops a shadow at the cell's edge where the line runs on, and pads it elsewhere", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = "outer" })
		local pad = 8 * TEXEL
		-- The top-left corner's line runs on east and south.
		local corner = State(box.shadows["corner.tl"]).points
		Near(-pad, corner[1][4], "corner left"); Near(pad, corner[1][5], "corner top")
		Near(0, corner[2][4], "corner right"); Near(0, corner[2][5], "corner bottom")
		-- The top edge is padded across only.
		local edge = State(box.shadows["edge.top"]).points
		Near(0, edge[1][4], "edge left"); Near(pad, edge[1][5], "edge top")
		Near(0, edge[2][4], "edge right"); Near(-pad, edge[2][5], "edge bottom")
	end)

	it("puts the fill under the border at the inset, and to the rail under an open edge", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { open = { bottom = true } })
		local points = State(box.fill).points
		local inset, size = 3 * TEXEL, 14 * TEXEL
		assert.equals("TOPLEFT", points[1][1])
		Near(inset, points[1][4], "left")
		Near(-inset, points[1][5], "top")
		Near(-inset, points[2][4], "right")
		Near(size - inset, points[2][5], "bottom")
		assert.equals("BACKGROUND", State(box.fill).layer)
		assert.equals("BORDER", State(box.corners.tl).layer)
	end)

	it("casts shadows only when asked", function()
		local FUI, UI, frame = Setup()
		local plain = UI:Box(frame, {})
		assert.is_nil(next(plain.shadows))
		local shadowed = UI:Box(frame, { shadow = "outer" })
		local count = 0
		for _, texture in pairs(shadowed.shadows) do
			count = count + 1
			assert.equals(FUI:Media("Shadows"), State(texture).texture)
		end
		assert.equals(8, count)
	end)

	it("restyles its lines when the theme changes", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, {})
		assert.same({ 0.5, 0.5, 0.5, 1 }, State(box.corners.tl).vertexColor)
		UI:SetTheme({ preset = "gold" })
		assert.same({ 0.48, 0.38, 0.19, 1 }, State(box.corners.tl).vertexColor)
		assert.same({ 0.075, 0.062, 0.045, 0.97 }, State(box.fill).vertexColor)
	end)
end)

describe("Border rails #border", function()
	local function RailPieces(UI, frame, opts)
		opts.from = opts.from or { frame, "TOPLEFT", 0, -20 }
		opts.to = opts.to or (opts.axis == "h" and { frame, "TOPRIGHT", 0, -20 } or { frame, "BOTTOMLEFT", 40, 0 })
		local rail = UI:Rail(frame, opts)
		return rail, rail.textures.fromPiece, rail.textures.toPiece, rail.textures.strip
	end

	local function PieceName(FUI, texture)
		local coords = State(texture).texCoords
		local rails = FUI.Atlas.rails
		for name, cell in pairs(rails.pieces) do
			if math.abs(coords[1] - (cell[1] * 16 + 1) / rails.width) < 1e-9
				and math.abs(coords[3] - (cell[2] * 16 + 1) / rails.height) < 1e-9 then
				return name
			end
		end
	end

	it("meets left and right walls in tees", function()
		local FUI, UI, frame = Setup()
		local _, first, last, strip = RailPieces(UI, frame, { axis = "h", ends = "tee" })
		assert.equals("tee.v3.e", PieceName(FUI, first))
		assert.equals("tee.v12.w", PieceName(FUI, last))
		assert.same({ "TOPLEFT", frame, "TOPLEFT", 0, -20 }, State(first).points[1])
		assert.same({ "TOPRIGHT", frame, "TOPRIGHT", 0, -20 }, State(last).points[1])
		assert.same({ "TOPLEFT", first, "TOPRIGHT" }, { unpack(State(strip).points[1], 1, 3) })
		assert.same({ "BOTTOMRIGHT", last, "BOTTOMLEFT" }, { unpack(State(strip).points[2], 1, 3) })
		-- Tees go on top of the wall they join.
		assert.is_not_nil(State(first).texture)
	end)

	it("meets top and bottom edges in tees, and rails with base 3", function()
		local FUI, UI, frame = Setup()
		local _, first, last = RailPieces(UI, frame, { axis = "v", ends = "tee", bases = { 3, 12 } })
		assert.equals("tee.h3.s", PieceName(FUI, first))
		assert.equals("tee.h12.n", PieceName(FUI, last))
		_, first, last = RailPieces(UI, frame, { axis = "v", ends = { "cap", "tee" }, bases = { 3, 3 } })
		assert.equals("end.s", PieceName(FUI, first))
		assert.equals("tee.h3.n", PieceName(FUI, last))
	end)

	it("caps and fades its ends", function()
		local FUI, UI, frame = Setup()
		local _, first, last = RailPieces(UI, frame, { axis = "h", ends = "cap" })
		assert.equals("end.e", PieceName(FUI, first))
		assert.equals("end.w", PieceName(FUI, last))
		_, first, last = RailPieces(UI, frame, { axis = "h", ends = "fade" })
		assert.equals("fade.e", PieceName(FUI, first))
		assert.equals("fade.w", PieceName(FUI, last))
	end)

	it("runs to the anchor itself with no end piece", function()
		local _, UI, frame = Setup()
		local other = CreateFrame("Frame", nil, frame)
		local rail, first, last, strip = RailPieces(UI, frame, {
			axis = "h", ends = { "tee", "none" }, to = { other, "BOTTOMLEFT", 0, 12 },
		})
		assert.is_nil(last)
		assert.same({ "BOTTOMRIGHT", other, "BOTTOMLEFT", 0 }, { unpack(State(strip).points[2], 1, 4) })
		Near(12 - 14 * TEXEL, State(strip).points[2][5], "strip bottom")
		assert.is_not_nil(first)
		assert.is_not_nil(rail)
	end)

	it("refuses tees the atlas has no piece for", function()
		local _, UI, frame = Setup()
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "tee", bases = { 12, 12 } }) end)
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "dotted" }) end)
	end)
end)

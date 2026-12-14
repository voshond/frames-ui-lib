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

describe("Border boxes #border", function()
	it("draws chamfered corners from Blizzard's file with Backdrop's texture coordinates", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, {})
		local expected = {
			tl = { 0.5078125, 0.6171875, 0.0625, 0.9375 }, tr = { 0.6328125, 0.7421875, 0.0625, 0.9375 },
			bl = { 0.7578125, 0.8671875, 0.0625, 0.9375 }, br = { 0.8828125, 0.9921875, 0.0625, 0.9375 },
		}
		for corner, coords in pairs(expected) do
			local texture = box.corners[corner]
			assert.equals(BLIZZARD, State(texture).texture, corner)
			Coords(texture, coords, corner)
			assert.equals(12, State(texture).width, corner)
		end
	end)

	it("tiles edges with Backdrop's coordinates and repeat count", function()
		local FUI = Setup()
		local Pieces = FUI.Pieces
		-- BackdropTemplateMixin:SetupTextureCoordinates for a 200 wide frame, edgeSize 12, scale 1.
		local repeats = (200 / 12) * 1 - 2 - 0.0625
		Near(repeats, Pieces.Repeat(200 - 24, 12, 1), "repeat")
		local top = { Pieces.StripCoords("top", repeats) }
		local expected = { 0.2578125, repeats, 0.3671875, repeats, 0.2578125, 0.0625, 0.3671875, 0.0625 }
		for index, value in ipairs(expected) do Near(value, top[index], "top " .. index) end
		local left = { Pieces.StripCoords("left", 3) }
		expected = { 0.0078125, 0.0625, 0.0078125, 3, 0.1171875, 0.0625, 0.1171875, 3 }
		for index, value in ipairs(expected) do Near(value, left[index], "left " .. index) end
	end)

	it("draws sharp and join corners from the atlas and leaves open edges out", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, {
			corners = { tl = "sharp", tr = "chamfer", bl = "join", br = "join" }, open = { bottom = true },
		})
		local rails = FUI:Media("Rails")
		assert.equals(rails, State(box.corners.tl).texture)
		assert.equals(BLIZZARD, State(box.corners.tr).texture)
		assert.equals(rails, State(box.corners.bl).texture)
		assert.is_false(State(box.edges.bottom).shown)
		assert.is_true(State(box.edges.top).shown)
		assert.has_error(function() UI:Box(frame, { corners = { tl = "join" } }) end)
	end)

	it("puts the fill under the border at the inset, and to the rail under an open edge", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { open = { bottom = true } })
		local points = State(box.fill).points
		assert.same({ "TOPLEFT", frame, "TOPLEFT", 3, -3 }, points[1])
		assert.same({ "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 9 }, points[2])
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
		assert.same({ "BOTTOMRIGHT", other, "BOTTOMLEFT", 0, 0 }, State(strip).points[2])
		assert.is_not_nil(first)
		assert.is_not_nil(rail)
	end)

	it("refuses tees the atlas has no piece for", function()
		local _, UI, frame = Setup()
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "tee", bases = { 12, 12 } }) end)
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "dotted" }) end)
	end)
end)

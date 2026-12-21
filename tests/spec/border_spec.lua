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

-- An offset on whole physical pixels, as rails place their anchors.
local function Px(value)
	return math.floor(value / TEXEL + 0.5) * TEXEL
end

-- The atlas piece a line texture shows.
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

	it("turns a side tab's edges along the wall it joins, under an open side", function()
		local FUI, UI, frame = Setup()
		local tab = UI:Box(frame, {
			corners = { tl = "through", bl = "joinChamfer" }, open = { left = true }, shine = true, shadow = "outer",
		})
		local size, inset = 14 * TEXEL, 3 * TEXEL
		assert.is_false(State(tab.corners.tl).shown)
		assert.equals("join.se.chamfer", PieceName(FUI, tab.corners.bl))
		assert.equals("join.se.chamfer", tab.outline["corner.bl"].name)
		assert.is_true(State(tab.shadows["corner.bl"]).shown)
		assert.is_nil(tab.outline["corner.tl"])
		-- The top line runs through the corner cell to the frame's edge; the
		-- bottom one starts at the join's cell.
		Near(0, State(tab.edges.top).points[1][4], "top start")
		Near(size, State(tab.edges.bottom).points[1][4], "bottom start")
		assert.is_false(State(tab.edges.left).shown)
		-- The fill meets the joined box's fill, one inset short of its edge.
		Near(size - inset, State(tab.fill).points[1][4], "fill left")
		-- Its cut's notch gets the fill too, at the turn's node.
		local notch = State(tab.notches.bl)
		assert.is_true(notch.shown)
		-- 11 texels into the corner's cell, which sits at the frame's bottom left.
		assert.same({ "TOPLEFT", frame, "BOTTOMLEFT" }, { unpack(notch.points[1], 1, 3) })
		Near(11 * TEXEL, notch.points[1][4], "notch x")
		Near(size - 11 * TEXEL, notch.points[1][5], "notch y")
		assert.same(State(tab.fill).vertexColor, notch.vertexColor)

		local right = UI:Box(frame, { corners = { tr = "join", br = "join" }, open = { right = true }, shine = true })
		assert.equals("join.left.shine", PieceName(FUI, right.corners.tr))
		assert.equals("join.sw", PieceName(FUI, right.corners.br))
		local up = UI:Box(frame, { corners = { tl = "joinChamfer" }, open = { left = true } })
		assert.equals("join.right.chamfer", PieceName(FUI, up.corners.tl))
	end)

	it("runs a closed edge through a corner to the frame's edge", function()
		local FUI, UI, frame = Setup()
		local tab = UI:Box(frame, { corners = { tl = "through", bl = "through" }, open = { left = true } })
		tab:SetGlow(true)
		for _, corner in ipairs({ "tl", "bl" }) do
			assert.is_false(State(tab.corners[corner]).shown, corner)
			assert.is_nil(tab.outline["corner." .. corner], corner)
		end
		assert.equals("chamfer.tr", PieceName(FUI, tab.corners.tr))
		Near(0, State(tab.edges.top).points[1][4], "top start")
		Near(0, State(tab.edges.bottom).points[1][4], "bottom start")
		Near(-14 * TEXEL, State(tab.edges.top).points[2][4], "top end")
		-- Nothing joined: the fill runs to the open edge.
		Near(0, State(tab.fill).points[1][4], "fill left")
		Near(3 * TEXEL, State(tab.fill).points[1][5] * -1, "fill top")
	end)

	it("refuses joins and through corners with no open edge to turn along", function()
		local _, UI, frame = Setup()
		assert.has_error(function() UI:Box(frame, { corners = { tl = "join" } }) end)
		assert.has_error(function() UI:Box(frame, { corners = { tr = "join" }, open = { left = true } }) end)
		assert.has_error(function() UI:Box(frame, { corners = { tl = "through" } }) end)
		assert.has_error(function() UI:Box(frame, { corners = { tl = "through" }, open = { top = true, left = true } }) end)
		-- A bottom join with no open side still turns into a rail.
		assert.has_no_error(function() UI:Box(frame, { corners = { bl = "join" } }) end)
	end)

	it("starts an edge lower down for the side tab that takes its place", function()
		local _, UI, frame = Setup()
		local panel = UI:Box(frame, { corners = { tr = false }, edgeStart = { right = 64 }, shadow = "outer" })
		local size = 14 * TEXEL
		assert.is_false(State(panel.corners.tr).shown)
		assert.same({ "TOPLEFT", frame, "TOPRIGHT", -size }, { unpack(State(panel.edges.right).points[1], 1, 4) })
		Near(-64, State(panel.edges.right).points[1][5], "right start")
		Near(size, State(panel.edges.right).points[2][5], "right end")
		-- The top edge stops where the tab's cell starts.
		Near(-size, State(panel.edges.top).points[2][4], "top end")
		-- The fill keeps its inset on the right: the tab's fill meets it.
		Near(-3 * TEXEL, State(panel.fill).points[2][4], "fill right")
	end)

	it("restyles in place when its shape changes", function()
		local FUI, UI, frame = Setup()
		local closed = { corners = { tl = "through", bl = "through" }, open = { left = true } }
		local tab = UI:Box(frame, {
			corners = closed.corners, open = closed.open, shadow = "outer", inset = true, shine = true,
		})
		tab:SetGlow(true)
		assert.is_false(State(tab.corners.bl).shown)
		tab:SetShape({ corners = { tl = "through", bl = "joinChamfer" }, open = { left = true } })
		assert.is_true(State(tab.corners.bl).shown)
		assert.equals("join.se.chamfer", PieceName(FUI, tab.corners.bl))
		assert.is_true(State(tab.shadows["corner.bl"]).shown)
		assert.is_true(State(tab.glows["corner.bl"]).shown)
		assert.is_true(State(tab.insets["corner.bl"]).shown)
		Near(14 * TEXEL, State(tab.edges.bottom).points[1][4], "bottom start")
		tab:SetShape(closed)
		assert.is_false(State(tab.corners.bl).shown)
		assert.is_false(State(tab.notches.bl).shown)
		assert.is_false(State(tab.shadows["corner.bl"]).shown)
		assert.is_false(State(tab.glows["corner.bl"]).shown)
		assert.is_false(State(tab.insets["corner.bl"]).shown)
		Near(0, State(tab.edges.bottom).points[1][4], "bottom start")
		-- Back to the default shape: every corner chamfered, every edge drawn.
		tab:SetShape({})
		assert.equals("chamfer.bl", PieceName(FUI, tab.corners.bl))
		assert.is_true(State(tab.edges.left).shown)
		tab:SetShown(false)
		tab:SetShape(closed)
		assert.is_false(State(tab.edges.top).shown)
		assert.is_false(State(tab.fill).shown)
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

	it("makes no fill texture with fill = false, and one when a fill token comes later", function()
		local _, UI, frame = Setup()
		local function Textures()
			local count = 0
			for _, object in ipairs(Helpers.Mock.objects) do
				if object.__type == "Texture" then count = count + 1 end
			end
			return count
		end
		local before = Textures()
		local filled = UI:Box(frame, { shadow = false })
		local made = Textures() - before
		before = Textures()
		local box = UI:Box(frame, { fill = false, shadow = false })
		assert.equals(made - 1, Textures() - before)
		assert.is_nil(box.fill)
		box:Apply()
		box:SetShown(false)
		box:SetShown(true)
		box:SetFillColorRGBA(1, 0, 0, 1)
		assert.is_nil(box.fill)
		box:SetColors("panel")
		assert.is_true(State(box.fill).shown)
		assert.same(State(filled.fill).points, State(box.fill).points)
	end)

	it("washes a box without a fill where its fill would be, and follows its shape", function()
		local FUI, UI, frame = Setup()
		local filled = UI:Box(frame, { shadow = false, open = { bottom = true }, corners = { bl = "join", br = "join" } })
		local box = UI:Box(frame, { fill = false, shadow = false })
		local wash = FUI.Highlight.Wash(box)
		assert.is_nil(box.fill)
		local inset = box:GetInset()
		assert.same({ "TOPLEFT", frame, "TOPLEFT", inset, -inset }, State(wash).points[1])
		assert.same({ "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset }, State(wash).points[2])
		box:SetShape({ open = { bottom = true }, corners = { bl = "join", br = "join" } })
		assert.same(State(filled.fill).points, State(wash).points)
		FUI.Highlight.SetWash(UI, wash, true, nil, true)
		assert.same(UI.theme.colors.hover, State(wash).vertexColor)
	end)

	it("skips an unchanged Apply with known metrics: no client call, no byte", function()
		local FUI, UI, frame = Setup()
		local size, texel = FUI.Pieces.Metrics(frame, UI.theme.border.size)
		local box = UI:Box(frame, {
			instant = true, shadow = "outer", halo = "outer", hoverHalo = { style = "wide", intensity = 0.4 },
			metrics = { size = size, texel = texel, width = 200, height = 100 },
		})
		box:SetGlow(true, "accent", "outer")
		box:SetLight(true)
		box:Apply()
		assert.equals(0, Helpers.CountClientCalls(Helpers.LIBRARY, function() box:Apply() end))
		assert.equals(0, Helpers.Allocated(function() box:Apply() end))
	end)

	it("redraws an Apply when its shape, options, metrics or theme changed", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = false })
		local function Redraws(change)
			change()
			return Helpers.CountClientCalls(Helpers.LIBRARY, function() box:Apply() end) > 1
		end
		assert.is_false(Redraws(function() end))
		assert.is_true(Redraws(function() box.opts.open = { bottom = true } end))
		assert.is_true(Redraws(function() box.opts.open.bottom = false end))
		assert.is_true(Redraws(function() box.opts.corners = { tl = "sharp" } end))
		assert.is_true(Redraws(function() box.opts.edgeStart = { left = 20 } end))
		assert.is_true(Redraws(function() box.opts.thin = true end))
		assert.is_true(Redraws(function() UI.theme = FUI:New("Other").theme end))
		local size, texel = box:GetMetrics()
		box:SetMetrics(size, texel, 200, 100)
		assert.is_false(Redraws(function() end))
		assert.is_true(Redraws(function() box.metrics.texel = 2 * texel end))
		-- SetShape redraws at once.
		box:SetShape({ corners = "sharp" })
		assert.equals("corner.tl", PieceName(FUI, box.corners.tl))
	end)

	it("keeps redrawing feet of light that measure the host", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = false, corners = { bl = "join", br = "join" }, open = { bottom = true } })
		box:SetLight(true)
		assert.is_not_nil(box.lights["foot.left.s"])
		assert.is_true(Helpers.CountClientCalls(Helpers.LIBRARY, function() box:Apply() end) > 1)
	end)

	it("allocates nothing on toggles and setters, instant or with motion off", function()
		local FUI, UI, frame = Setup()
		FUI.motion = false
		local size, texel = UI:BorderSize(frame)
		local on = false
		local function Toggled(run)
			return Helpers.LibraryAllocated(function()
				on = not on
				run(on)
			end)
		end
		local function Unit(instant)
			-- Known metrics, as on unit frames: the mock's size getters allocate.
			local box = UI:Box(frame, {
				instant = instant, shadow = "outer", halo = "outer", hoverHalo = { style = "wide", intensity = 0.4 },
				metrics = { size = size, texel = texel, width = 200, height = 100 },
			})
			box:SetGlow(true, "accent", "outer")
			box:SetLight(true)
			return box
		end
		local sharp, joined = { corners = "sharp" }, { corners = { bl = "join", br = "join" }, open = { bottom = true } }
		for _, instant in ipairs({ true, false }) do
			local box = Unit(instant)
			local name = instant and "instant " or ""
			assert.equals(0, Toggled(function(on) box:SetColors(on and "surface" or "panel", on and "accent" or "border") end), name .. "SetColors")
			assert.equals(0, Toggled(function(on) box:SetGlow(on, "accent", "outer") end), name .. "SetGlow")
			assert.equals(0, Toggled(function(on) box:SetGlowColor(on and 1 or 0, 0, 0, 1) end), name .. "SetGlowColor")
			assert.equals(0, Toggled(function(on) box:SetBorderColorRGBA(on and 1 or 0, 0, 0, 1) end), name .. "SetBorderColorRGBA")
			assert.equals(0, Toggled(function(on) box:SetFillColorRGBA(on and 1 or 0, 0, 0, 1) end), name .. "SetFillColorRGBA")
			assert.equals(0, Toggled(function(on) box:SetHoverHalo(on) end), name .. "SetHoverHalo")
			assert.equals(0, Toggled(function(on) box:SetLight(on) end), name .. "SetLight")
			assert.equals(0, Toggled(function(on) box:SetShown(on) end), name .. "SetShown")
			assert.equals(0, Toggled(function(on) box:SetShape(on and sharp or joined) end), name .. "SetShape")
			assert.equals(0, Toggled(function(on) box:SetMetrics(on and size or 2 * size, on and texel or 2 * texel, 200, 100) end), name .. "SetMetrics")
		end
		local rail = UI:Rail(frame, {
			axis = "h", instant = true, shadow = "inner", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 },
		})
		assert.equals(0, Toggled(function(on) rail:SetColor(on and "accent" or "border") end), "Rail:SetColor")
		assert.equals(0, Toggled(function(on) rail:SetLight(on, "accent") end), "Rail:SetLight")
		assert.equals(0, Toggled(function(on) rail:SetGlow(on, "accent") end), "Rail:SetGlow")
		assert.equals(0, Toggled(function(on) rail:SetShown(on) end), "Rail:SetShown")
	end)

	it("grows the outer glow in whole steps of its reach, on whole texels", function()
		local FUI, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = false })
		box:SetGlow(true, "accent")
		local texel = select(2, box:GetMetrics())
		local corner, top = box.glows["corner.tl"], box.glows["edge.top"]
		local before = State(corner).points[1][4]
		Near(-8 * texel, before, "1x reach")
		local function Whole(region)
			for _, point in ipairs(State(region).points) do
				for index = 4, 5 do
					local texels = point[index] / texel
					assert.is_true(math.abs(texels - math.floor(texels + 0.5)) < 1e-6, tostring(texels))
				end
			end
		end
		for _, reach in ipairs({ 2, 3 }) do
			box:SetGlowReach(reach)
			-- Grown around texel 3 (11 at the far sides), where the glow starts:
			-- its 11 texels of art reach 11 x reach, on every side.
			Near((3 - 11 * reach) * texel, State(corner).points[1][4], reach .. "x corner")
			Near((11 * reach - 3) * texel, State(box.glows["corner.br"]).points[2][4], reach .. "x far corner")
			-- In the step's own art.
			local shadows = FUI.Atlas.shadows
			local cell = shadows.tiers["glow" .. reach]["chamfer.tl"]
			Near((cell[1] * (FUI.Atlas.cell + 2 * FUI.Atlas.pad) + 1) / shadows.width, State(corner).texCoords[1], reach .. "x art")
			-- The top edge's glow starts where the grown corners stop.
			Near(11 * (reach - 1) * texel, State(top).points[1][4], reach .. "x edge start")
			Near(-11 * (reach - 1) * texel, State(top).points[2][4], reach .. "x edge end")
			Near((11 * reach - 3) * texel, State(top).points[1][5], reach .. "x edge reach")
			for _, glow in pairs(box.glows) do Whole(glow) end
		end
		-- The inner glow stays 1x.
		box:SetGlow(true, "accent", "inner")
		Near(State(box.glows["corner.tl"]).points[1][4], before, "inner glow")
		box:SetGlow(true, "accent")
		box:SetGlowReach(1)
		Near(before, State(corner).points[1][4], "back to 1x")
		local tab = UI:Box(frame, { open = { bottom = true }, corners = { bl = "join", br = "join" } })
		tab:SetGlow(true)
		assert.has_error(function() tab:SetGlowReach(2) end)
	end)

	it("turns a glow size setting into a reach step", function()
		local _, UI = Setup()
		local texel = select(2, UI:BorderSize(UIParent))
		assert.equals(1, UI:GlowReach(4, texel))
		assert.equals(2, UI:GlowReach(12, texel))
		assert.equals(4, UI:GlowReach(32, texel))
		assert.equals(5, UI:GlowReach(64, texel))
		-- A 48 unit tall unit frame keeps its grown corners apart.
		assert.equals(2, UI:GlowReach(32, texel, 48))
		assert.equals(1, UI:GlowReach(32, texel, 10))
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
		assert.is_nil(plain.shadows)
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

	-- Counts calls of `method` on `region` while `run` runs.
	local function Calls(region, method, run)
		local count, original = 0, region[method]
		region[method] = function(...) count = count + 1; return original(...) end
		run()
		region[method] = original
		return count
	end

	it("retints prepared box and rail glows without layout", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { instant = true, halo = "outer" })
		local rail = UI:Rail(frame, {
			axis = "v", ends = { "tee", "fade" }, instant = true,
			from = { frame, "TOPLEFT" }, to = { frame, "BOTTOMLEFT" },
		})
		for _, owner in ipairs({ box, rail }) do
			owner:SetGlow(true, "accent", "inner", 0)
			assert.is_not_nil(next(owner.glows))
			local function Unexpected() error("tint changed layout") end
			owner.Apply, owner.GetMetrics = Unexpected, Unexpected
			for _, glow in pairs(owner.glows) do
				assert.equals(0, Helpers.GlowAlpha(glow))
				glow.SetPoint, glow.ClearAllPoints, glow.SetTexCoord = Unexpected, Unexpected, Unexpected
			end
			owner:SetGlow(true, "border", "inner", 0.8)
			for _, glow in pairs(owner.glows) do
				local color = UI:Color("border")
				assert.equals(color[1], State(glow).vertexColor[1])
				Near((color[4] or 1) * 0.8, Helpers.GlowAlpha(glow))
			end
		end
	end)

	it("mixes independent strengths without layout during tint updates", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { instant = true })
		local rail = UI:Rail(frame, {
			axis = "h", ends = "tee", instant = true,
			from = { frame, "TOPLEFT" }, to = { frame, "TOPRIGHT" },
		})
		for _, owner in ipairs({ box, rail }) do
			owner:SetGlowMix(true, "accent", 0, 0)
			local function Unexpected() error("mixed glow changed layout") end
			for _, list in ipairs({ owner.glows, owner.innerGlow.glows }) do
				for _, glow in pairs(list) do
					glow.SetPoint, glow.ClearAllPoints, glow.SetTexCoord = Unexpected, Unexpected, Unexpected
				end
			end
			owner:SetGlowMix(true, "accent", 0.25, 1)
			for _, glow in pairs(owner.glows) do Near(1, Helpers.GlowAlpha(glow)) end
			for _, glow in pairs(owner.innerGlow.glows) do Near(0.25, Helpers.GlowAlpha(glow)) end
			owner:SetGlowMix(true, "accent", 1, 0)
			for _, glow in pairs(owner.glows) do Near(0, Helpers.GlowAlpha(glow)) end
			for _, glow in pairs(owner.innerGlow.glows) do Near(1, Helpers.GlowAlpha(glow)) end
			owner:SetGlow(true, "accent", "outer", 1)
			for _, glow in pairs(owner.innerGlow.glows) do Near(0, Helpers.GlowAlpha(glow)) end
			owner:SetShown(false)
			for _, glow in pairs(owner.innerGlow.glows) do assert.is_false(State(glow).shown) end
		end
	end)

	it("keeps the glow flush where a tab joins a rail after scaling", function()
		local _, UI, frame = Setup()
		local tab = UI:Box(frame, {
			corners = { bl = "joinChamfer", br = "joinChamfer" }, open = { bottom = true },
		})
		local rail = UI:Rail(frame, {
			axis = "h", ends = "none", from = { frame, "TOPLEFT" }, to = { frame, "TOPRIGHT" },
		})
		tab:SetGlow(true, "accent", "both")
		rail:SetGlow(true, "accent", "both")
		for _, scale in ipairs({ 0.8, 1, 1.5 }) do
			frame.GetEffectiveScale = function() return scale end
			tab:Apply()
			rail:Apply()
			local join = State(tab.glows["corner.bl"]).points
			local strip = State(rail.glows.strip).points
			Near(0, join[1][4], "join left")
			Near(0, strip[2][4], "strip right")
			Near(strip[2][5], join[2][5], "matching bottom padding")
			Near((scale == 1.5 and 2 or 1) * TEXEL / scale, tab.outline["corner.bl"].texel)
		end
	end)

	it("reuses rail textures across sides and hides removed ends", function()
		local _, UI, frame = Setup()
		local rail = UI:Rail(frame, {
			axis = "h", from = { frame, "TOPLEFT" }, to = { frame, "TOPRIGHT" },
		})
		rail:SetGlow(true)
		local strip = rail.glows.strip
		local outer = State(strip).texCoords[3]
		rail:SetGlow(true, "accent", "both", 1)
		assert.is_true(outer ~= State(strip).texCoords[3])
		rail:SetShown(false)
		assert.is_false(State(strip).shown)
		rail.opts.ends = "none"
		rail:SetShown(true)
		assert.is_false(State(rail.glows.fromPiece).shown)
		assert.is_true(State(strip).shown)
		rail:SetGlow(true)
		assert.equals(outer, State(strip).texCoords[3])
		Near(UI.theme.glow.opacity, Helpers.GlowAlpha(strip))
		rail:Release()
		assert.is_false(State(strip).shown)
	end)

	-- The client keeps one alpha per texture (the helpers make the mock do so):
	-- a SetAlpha before SetVertexColor was lost, and every glow drew at 1.
	it("draws a glow at its opacity, for a token and for a raw colour", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { instant = true })
		box:SetGlow(true, "accent", "outer", 0.4)
		local accent = UI.theme.colors.accent[4] or 1
		for _, glow in pairs(box.glows) do Near(0.4 * accent, Helpers.GlowAlpha(glow)) end
		box:SetGlowColor(1, 0, 0, 1)
		for _, glow in pairs(box.glows) do
			Near(0.4, Helpers.GlowAlpha(glow))
			assert.equals(1, State(glow).vertexColor[1])
		end
		box:SetGlow(true, "accent", "outer", 1)
		for _, glow in pairs(box.glows) do Near(accent, Helpers.GlowAlpha(glow)) end
	end)

	it("does nothing when colours, glow, light or visibility stay the same", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = "outer" })
		box:SetGlow(true, "accent")
		box:SetLight(true, "accent")
		local glow = select(2, next(box.glows))
		local light = select(2, next(box.lights))
		assert.equals(0, Calls(box.corners.tl, "SetVertexColor", function() box:SetColors("panel", "border") end))
		assert.equals(0, Calls(glow, "SetVertexColor", function() box:SetGlow(true, "accent") end))
		assert.equals(0, Calls(glow, "SetVertexColor", function() box:SetGlow(true) end))
		assert.equals(0, Calls(light, "SetVertexColor", function() box:SetLight(true) end))
		assert.equals(0, Calls(box.corners.tl, "SetShown", function() box:SetShown(true) end))
		assert.equals(1, Calls(box.corners.tl, "SetVertexColor", function() box:SetColors(nil, "accent") end))
	end)

	it("turns its glow on and off by colour alone, and lays it out again on a new shape", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, {})
		box:SetGlow(true)
		local glow = select(2, next(box.glows))
		assert.equals(0, Calls(glow, "SetPoint", function()
			box:SetGlow(false)
			box:SetGlow(true)
		end))
		assert.is_true(State(glow).vertexColor[4] > 0)
		assert.is_true(Calls(glow, "SetPoint", function() box:SetShape({ corners = "sharp" }) end) > 0)
	end)

	it("keeps the art of a piece that shows it already", function()
		local _, UI, frame = Setup()
		local box = UI:Box(frame, { shadow = "outer" })
		assert.equals(0, Calls(box.corners.tl, "SetTexture", function() box:Apply() end))
		assert.equals(0, Calls(box.shadows["corner.tl"], "SetTexture", function() box:Apply() end))
		box:SetShape({ corners = "sharp" })
		assert.equals("corner.tl", PieceName(LibStub("FramesUI-1.0"), box.corners.tl))
	end)

	it("draws its lines on the host itself with overlay = false, with no frame of its own", function()
		local _, UI, frame = Setup()
		local before = #Helpers.Mock.objects
		local box = UI:Box(frame, { shadow = "outer", inset = true, overlay = false })
		box:SetGlow(true)
		for _, texture in ipairs({ box.corners.tl, box.edges.top, box.insets["corner.tl"], select(2, next(box.glows)) }) do
			assert.equals(frame, texture:GetParent())
			assert.equals("OVERLAY", State(texture).layer)
		end
		assert.equals(frame, box.fill:GetParent())
		assert.equals("BACKGROUND", State(box.fill).layer)
		assert.equals(frame, box.shadows["corner.tl"]:GetParent())
		local made = 0
		for index = before + 1, #Helpers.Mock.objects do
			if Helpers.Mock.objects[index].__type == "Frame" then made = made + 1 end
		end
		assert.equals(0, made)
	end)

	it("jumps to new colours with instant, also where motion is on", function()
		local FUI, UI, frame = Setup()
		FUI.motion = true
		local box = UI:Box(frame, { instant = true })
		box:SetColors("accent", "danger")
		assert.same(UI.theme.colors.accent, State(box.fill).vertexColor)
		assert.same(UI.theme.colors.danger, State(box.corners.tl).vertexColor)
		box:SetGlow(true, "accent")
		assert.is_true(State(select(2, next(box.glows))).vertexColor[4] > 0)
	end)

	-- Polymorph tweens (Motion:to) started while `run` runs.
	local function Tweens(run)
		local motion = getmetatable(LibStub("Polymorph-1.0")(UIParent))
		local to, count = motion.to, 0
		motion.to = function(...)
			count = count + 1
			return to(...)
		end
		local ok, err = pcall(run)
		motion.to = to
		assert(ok, err)
		return count
	end

	-- Hover and colour changes twice each: the second change of a channel is the
	-- one that would animate.
	local function Changes(UI, frame, instant)
		local box = UI:Box(frame, { instant = instant })
		local wash = LibStub("FramesUI-1.0").Highlight.Wash(box)
		local rail = UI:Rail(frame, {
			axis = "h", instant = instant, from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 },
		})
		local icon = UI:Icon(frame, { texture = 134400, size = 32, highlight = true, instant = instant })
		local iconFrame = icon:GetFrame()
		return Tweens(function()
			for _, shown in ipairs({ true, false }) do
				LibStub("FramesUI-1.0").Highlight.SetWash(UI, wash, shown, nil, instant)
				rail:SetColor(shown and "accent" or "danger")
				iconFrame:RunScript(shown and "OnEnter" or "OnLeave")
			end
		end)
	end

	it("starts no animation with instant in the wash, rails and icons", function()
		local FUI, UI, frame = Setup()
		FUI.motion = true
		assert.is_true(Changes(UI, frame, false) >= 3)
		assert.equals(0, Changes(UI, frame, true))
	end)
end)

--[[
The unit-frame budgets of the plan "Unit-frames chrome on FramesUI", for the
Box as unit frames draw it: instant, no shadow or fill, on the frame's own
border child, with known metrics. The aura rows are in components_spec
("Unit-frame budgets: aura borders"); /uf perf suite is unit-frames'.
]]
describe("Unit-frame budgets #border #budgets", function()
	local LAYOUT = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight" }

	local function UnitFrame(UI)
		local button = CreateFrame("Button", nil, UIParent)
		button:SetSize(200, 48)
		local border = CreateFrame("Frame", nil, button)
		border:SetAllPoints()
		local size, texel = UI:BorderSize(button)
		return button, border, {
			instant = true, shadow = false, fill = false, overlay = border,
			hoverHalo = { beamEdge = "top", intensity = 0.4 },
			metrics = { size = size, texel = texel, width = 200, height = 48 },
		}
	end

	local function Textures(...)
		local count = 0
		for _, frame in ipairs({ ... }) do count = count + #Helpers.Textures(frame) end
		return count
	end

	-- Client calls of the named methods from the library while `run` runs.
	local function Calls(names, run)
		local wanted = {}
		for _, name in ipairs(names) do wanted[name] = true end
		local count = 0
		local wrapper = debug.getinfo(UIParent.Show, "S")
		if jit then jit.off() end
		debug.sethook(function()
			local callee = debug.getinfo(2, "nS")
			if not (callee and callee.source == wrapper.source and callee.linedefined == wrapper.linedefined) then return end
			local caller = debug.getinfo(3, "S")
			if caller and caller.source:find("FramesUI/", 1, true) and wanted[callee.name] then count = count + 1 end
		end, "c")
		local ok, err = pcall(run)
		debug.sethook()
		if jit then jit.on() end
		assert(ok, err)
		return count
	end

	it("textures: at most 10 without glow, at most 18 with the threat glow", function()
		local _, UI = Setup()
		local button, border, opts = UnitFrame(UI)
		opts.hoverHalo = nil
		local box = UI:Box(button, opts)
		assert.is_true(Textures(button, border) <= 10, Textures(button, border) .. " textures")
		box:SetGlowColor(1, 0, 0, 1)
		box:SetGlow(true, "accent")
		assert.is_true(Textures(button, border) <= 18, Textures(button, border) .. " textures")
	end)

	it("frames FramesUI creates per unit frame: 0, and it re-levels none", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local made, levels = Helpers.CountFrameCalls(function()
			local box = UI:Box(button, opts)
			box:SetGlow(true, "accent")
			box:Apply()
		end)
		assert.equals(0, made)
		assert.equals(0, levels)
	end)

	it("unit-frame Box create: at most 70 client calls", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		opts.hoverHalo = nil
		local calls = Helpers.CountClientCalls(Helpers.LIBRARY, function() UI:Box(button, opts) end)
		assert.is_true(calls <= 70, calls .. " calls")
	end)

	it("Box:Apply with nothing changed: 0 calls, 0 B with metrics", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		assert.equals(0, Helpers.CountClientCalls(Helpers.LIBRARY, function() box:Apply() end))
		assert.equals(0, Helpers.LibraryAllocated(function() box:Apply() end))
	end)

	it("SetGlowColor and the border colour: 8 SetVertexColor, 0 B", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		local r, g, b, a = Helpers.SecretColor(1, 0.1, 0, 1)
		assert.equals(8, Calls({ "SetVertexColor" }, function() box:SetGlowColor(r, g, b, a) end))
		assert.equals(8, Helpers.CountClientCalls(Helpers.LIBRARY, function() box:SetBorderColorRGBA(1, 0.1, 0, 1) end))
		assert.equals(8, Calls({ "SetVertexColor" }, function() box:SetBorderColorRGBA(1, 0.1, 0, 1) end))
		assert.equals(0, Helpers.LibraryAllocated(function() box:SetGlowColor(1, 0.1, 0, 1) end))
		assert.equals(0, Helpers.LibraryAllocated(function() box:SetBorderColorRGBA(1, 0.1, 0, 1) end))
	end)

	it("glow or hover toggle: 0 layout writes", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		box:SetGlow(false)
		box:SetHoverHalo(true)
		box:SetHoverHalo(false)
		assert.equals(0, Calls(LAYOUT, function()
			for _, on in ipairs({ true, false, true, false }) do
				box:SetGlow(on, "accent")
				box:SetHoverHalo(on)
			end
		end))
	end)

	-- The tables and closures a box keeps: in its fields and inside them, not
	-- its host, context, options or textures. The signature counts as one: it
	-- holds the theme and other values, not tables of the box's.
	local function Kept(box)
		local tables, closures, seen = 0, 0, {}
		local SKIP = { host = true, context = true, opts = true }
		local function Walk(value)
			if type(value) == "function" then
				closures = closures + 1
			elseif type(value) == "table" and not seen[value] and rawget(value, "__state") == nil then
				seen[value] = true
				tables = tables + 1
				for _, inner in pairs(value) do Walk(inner) end
			end
		end
		for key, value in pairs(box) do
			if key == "signature" then
				tables = tables + 1
			elseif not SKIP[key] then
				Walk(value)
			end
		end
		return tables, closures
	end

	it("plain unit-frame Box: 8 textures, 64 calls, 4 tables, 1 closure, nothing for unused features", function()
		local _, UI = Setup()
		local button, border, opts = UnitFrame(UI)
		opts.hoverHalo = nil
		local box
		local calls = Helpers.CountClientCalls("FramesUI/", function() box = UI:Box(button, opts) end)
		-- v1.48.0 (MINOR 51): 70 calls, about 30 tables and 4 closures.
		assert.equals(64, calls)
		assert.equals(8, Textures(button, border))
		-- corners, edges, signature and metrics; the line colour's writer.
		local tables, closures = Kept(box)
		assert.equals(4, tables)
		assert.equals(1, closures)
		for _, key in ipairs({
			"shadows", "shadowShown", "outline", "parts", "glows", "insets", "lights", "lightPlaced", "trims",
			"notches", "notched", "raw", "rawColors", "channels", "glowRaw", "writeGlow", "writeLight", "writeFill",
		}) do
			assert.is_nil(box[key], key)
		end
		-- The glow makes its tables when first shown.
		box:SetGlow(true, "accent")
		local glows = 0
		for _ in pairs(box.glows) do glows = glows + 1 end
		assert.equals(8, glows)
	end)

	it("glow-only Box (lines = false): 8 glow textures, 0 line textures, anchored to the host", function()
		local _, UI = Setup()
		local button, border, opts = UnitFrame(UI)
		opts.hoverHalo, opts.lines = nil, false
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		assert.equals(8, Textures(button, border))
		assert.is_nil(next(box.corners))
		assert.is_nil(next(box.edges))
		local size, texel = box:GetMetrics()
		local pad = LibStub("FramesUI-1.0").Atlas.pad
		-- The corner's glow: its cell at the host's corner, grown by the glow's padding.
		local points = State(box.glows["corner.tl"]).points
		assert.same({ "TOPLEFT", button, "TOPLEFT" }, { unpack(points[1], 1, 3) })
		Near(-pad * texel, points[1][4], "glow left")
		assert.same({ "BOTTOMRIGHT", button, "TOPLEFT" }, { unpack(points[2], 1, 3) })
		Near(size, points[2][4], "glow cell right")
		-- An edge's glow runs between the corner cells.
		points = State(box.glows["edge.top"]).points
		assert.same({ "TOPLEFT", button, "TOPLEFT" }, { unpack(points[1], 1, 3) })
		Near(size, points[1][4], "edge start")
		assert.same({ "BOTTOMRIGHT", button, "TOPRIGHT" }, { unpack(points[2], 1, 3) })
		Near(-size, points[2][4], "edge end")
		-- Toggles and raw colours still work, and light needs lines.
		box:SetGlowColor(1, 0, 0, 1)
		box:SetBorderColorRGBA(1, 0, 0, 1)
		box:SetGlow(false)
		assert.has_error(function() box:SetLight(true) end)
	end)

	it("host size change with the same settings: 0 calls; glow reach steps redraw", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local size, texel = opts.metrics.size, opts.metrics.texel
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		box:SetGlowColor(1, 0, 0, 1)
		local width = 200
		assert.equals(0, Helpers.CountClientCalls("FramesUI/", function()
			width = width + 10
			button:SetSize(width, 48)
			box:SetMetrics(size, texel, width, 48)
		end))
		-- A new scale redraws.
		assert.is_true(Helpers.CountClientCalls("FramesUI/", function() box:SetMetrics(size * 2, texel * 2, width, 48) end) > 0)
		-- A grown glow is capped by the size, so it follows it.
		box:SetGlowReach(2)
		assert.is_true(Helpers.CountClientCalls("FramesUI/", function() box:SetMetrics(size * 2, texel * 2, 300, 48) end) > 0)
	end)

	it("SetGlowColor with the same colour: 0 calls; a secret colour is always written", function()
		local _, UI = Setup()
		local button, _, opts = UnitFrame(UI)
		local box = UI:Box(button, opts)
		box:SetGlow(true, "accent")
		box:SetGlowColor(1, 0.1, 0, 1)
		assert.equals(0, Helpers.CountClientCalls("FramesUI/", function() box:SetGlowColor(1, 0.1, 0, 1) end))
		assert.equals(8, Helpers.CountClientCalls("FramesUI/", function() box:SetGlowColor(1, 0.2, 0, 1) end))
		local r, g, b, a = Helpers.SecretColor(1, 0.2, 0, 1)
		box:SetGlowColor(r, g, b, a)
		assert.equals(8, Helpers.CountClientCalls("FramesUI/", function() box:SetGlowColor(r, g, b, a) end))
		-- After a secret one, a plain colour is written again.
		assert.equals(8, Helpers.CountClientCalls("FramesUI/", function() box:SetGlowColor(1, 0.2, 0, 1) end))
		-- A token glow in between ends the raw colour: the same raw colour writes again.
		box:SetGlow(true, "danger")
		assert.equals(8, Helpers.CountClientCalls("FramesUI/", function() box:SetGlowColor(1, 0.2, 0, 1) end))
	end)

	it("40-raid refresh with the same settings: 0 FramesUI calls", function()
		local _, UI = Setup()
		for _ = 1, 40 do
			local button, _, opts = UnitFrame(UI)
			UI:Box(button, opts):SetGlow(true, "accent")
		end
		assert.equals(0, Helpers.CountClientCalls(Helpers.LIBRARY, function() UI:RefreshAll() end))
		assert.equals(0, Helpers.LibraryAllocated(function() UI:RefreshAll() end, 10))
	end)
end)

describe("Border rails #border", function()
	it("skips an unchanged Apply and SetLight, and shows again after SetShown", function()
		local _, UI, frame = Setup()
		local rail = UI:Rail(frame, {
			axis = "h", shadow = "inner", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 },
		})
		rail:SetLight(true, "accent")
		-- Only the measure: the host's effective scale.
		assert.equals(1, Helpers.CountClientCalls(Helpers.LIBRARY, function() rail:Apply() end))
		assert.equals(1, Helpers.CountClientCalls(Helpers.LIBRARY, function() rail:SetLight(true, "accent") end))
		assert.equals(0, Helpers.Allocated(function() rail:Apply() end))
		-- An anchor moved in place redraws.
		rail.opts.to[4] = -30
		assert.is_true(Helpers.CountClientCalls(Helpers.LIBRARY, function() rail:Apply() end) > 1)
		Near(Px(-30), State(rail.textures.toPiece).points[1][5], "moved anchor")
		rail:SetShown(false)
		assert.is_false(rail.textures.strip:IsShown())
		rail:SetShown(true)
		assert.is_true(rail.textures.strip:IsShown())
		assert.is_true(rail.textures.stripLight:IsShown())
	end)

	local function RailPieces(UI, frame, opts)
		opts.from = opts.from or { frame, "TOPLEFT", 0, -20 }
		opts.to = opts.to or (opts.axis == "h" and { frame, "TOPRIGHT", 0, -20 } or { frame, "BOTTOMLEFT", 40, 0 })
		local rail = UI:Rail(frame, opts)
		return rail, rail.textures.fromPiece, rail.textures.toPiece, rail.textures.strip
	end

	it("meets left and right walls in tees", function()
		local FUI, UI, frame = Setup()
		local _, first, last, strip = RailPieces(UI, frame, { axis = "h", ends = "tee" })
		assert.equals("tee.v3.e", PieceName(FUI, first))
		assert.equals("tee.v12.w", PieceName(FUI, last))
		assert.same({ "TOPLEFT", frame, "TOPLEFT", 0 }, { unpack(State(first).points[1], 1, 4) })
		assert.same({ "TOPRIGHT", frame, "TOPRIGHT", 0 }, { unpack(State(last).points[1], 1, 4) })
		Near(Px(-20), State(first).points[1][5], "first tee")
		Near(Px(-20), State(last).points[1][5], "last tee")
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
		Near(Px(12) - 14 * TEXEL, State(strip).points[2][5], "strip bottom")
		assert.is_not_nil(first)
		assert.is_not_nil(rail)
	end)

	it("puts its anchors on whole pixels, so NEAREST art shows the line", function()
		local _, UI, frame = Setup()
		local rail = UI:Rail(frame, {
			axis = "v", ends = "tee", shadow = "inner",
			from = { frame, "TOPLEFT", 60.3, -20 }, to = { frame, "BOTTOMLEFT", 60.3, 0 },
		})
		local x = State(rail.textures.fromPiece).points[1][4]
		Near(Px(60.3), x, "from x")
		Near(0, math.abs(x / TEXEL - math.floor(x / TEXEL + 0.5)), "whole pixels")
		Near(x, State(rail.textures.toPiece).points[1][4], "to x")
	end)

	it("refuses tees the atlas has no piece for", function()
		local _, UI, frame = Setup()
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "tee", bases = { 12, 12 } }) end)
		assert.has_error(function() RailPieces(UI, frame, { axis = "h", ends = "dotted" }) end)
	end)
end)

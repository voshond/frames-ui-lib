local Helpers = require("helpers")

local function Setup(opts)
	local ui = Helpers.LoadLibrary():New("TableSpec")
	opts = opts or {}
	opts.columns = {
		{ id = "name", min = 80, max = 250 },
		{ id = "price", type = "money", format = function(n) return n .. "c" end },
		{ id = "online", type = "boolean", fixed = true, width = 90 },
	}
	opts.rows = {
		{ id = 1, name = "Bee", price = 10, online = false },
		{ id = 2, name = "Ant", price = 2, online = true },
		{ id = 3, name = "Ape", price = 10, online = true },
	}
	return ui:Table(UIParent, opts)
end

describe("Table", function()
	it("lights rows from their bottom edge by default, and beamEdge = false keeps them flat", function()
		local beamed = Setup({ selection = "single" })
		assert.equals("bottom", beamed.list.opts.beamEdge)
		beamed:Select(1)
		local row = beamed.list.rows[1]
		assert.equals("ADD", row.tint.__state.blendMode)
		assert.equals("ADD", row.highlight.__state.blendMode)
		local flat = Setup({ selection = "single", beamEdge = false })
		assert.is_false(flat.list.opts.beamEdge)
		flat:Select(1)
		assert.is_nil(flat.list.rows[1].tint.__state.blendMode)
		assert.same(flat.context.theme.colors.selected, flat.list.rows[1].tint.__state.vertexColor)
	end)

	it("joins the search, header and footer to the box and clears the search", function()
		local t = Setup({ bordered = true, search = true, footer = "Counts" })
		local function Check()
			local _, texel = t.box:GetMetrics()
			local y = -t.list.frame.__state.points[1][5]
			assert.equals(t.top - 4 * texel, -t.searchRail.opts.from[4])
			assert.equals(y - 4 * texel, -t.topRail.opts.from[4])
			assert.equals(y + t.list:GetHeight() - 3 * texel, -t.bottomRail.opts.to[4])
			assert.is_false(t.search.box.shown)
			local fill = t.context.theme.input.normal.fill
			assert.same({ t.context:ColorRGBA(fill) }, t.search.backing.__state.colorTexture)
			local pixel = LibStub("FramesUI-1.0").Pixel.Unit(t.search.control)
			assert.equals(pixel, t.search.glass.__state.points[1][5])
			assert.equals("tertiary", t.clear.opts.variant)
			assert.equals("close", t.clear.opts.symbol)
			assert.equals(t.clear.icon, t.clear.text.__state.points[1][2])
			assert.equals(t.clear.frame, t.clearRail.opts.from[1])
			assert.equals(4 * texel, t.clearRail.opts.from[4])
			assert.equals(-2 * texel, t.clearRail.opts.to[4])
		end
		Check()
		t:SetHeight(212)
		t.context:SetTheme({ preset = "bagsmith" })
		Check()
		t:SetSearch("bee")
		assert.equals(1, #t.list.items)
		t.search.clear:RunScript("OnClick")
		t.search.edit:RunScript("OnTextChanged", false)
		t.frame:RunScript("OnUpdate", 0.21)
		assert.equals(3, #t.list.items)
		t:Release()
		assert.is_true(t.bottomRail.released)
		assert.is_true(t.clearRail.released)
	end)

	it("draws column lines as rails teed into the walls and crossing the header's rail", function()
		local t = Setup({ bordered = true, footer = "Counts" })
		local _, texel = t.box:GetMetrics()
		local y = -t.list.frame.__state.points[1][5]
		local lines = t.headers.name.rail.lines
		assert.equals(2, #lines)
		assert.equals("tee", lines[1].opts.ends)
		assert.equals("inner", lines[1].opts.shadow)
		assert.equals(t.top - 4 * texel, -lines[1].opts.from[4])
		assert.equals(y + texel, -lines[1].opts.to[4])
		assert.equals(y - 4 * texel, -lines[2].opts.from[4])
		assert.equals(y + t.list:GetHeight() + 2 * texel, -lines[2].opts.to[4])
		assert.is_false(lines[1].hidden == true)
		assert.is_true(t.headers.online.rail.lines[1].hidden)
		t.headers.name.rail:RunScript("OnEnter")
		assert.equals("borderHover", lines[2].borderToken)
		t.headers.name.rail:RunScript("OnLeave")
		assert.equals("border", lines[2].borderToken)
		t:Release()
		assert.is_true(lines[2].released)
	end)

	it("shows column lines only while hovered with columnLines = false", function()
		local t = Setup({ columnLines = false })
		local lines = t.headers.name.rail.lines
		assert.equals(1, #lines)
		assert.equals("none", lines[1].opts.ends)
		assert.is_true(lines[1].hidden)
		t.headers.name.rail:RunScript("OnEnter")
		assert.is_false(lines[1].hidden)
	end)

	it("keeps the search and button aligned after resize and a theme change", function()
		local t = Setup({ search = true })
		local function Check(height)
			assert.equals(height, t.search:GetHeight())
			assert.equals(height, t.clear:GetHeight())
			assert.equals(t.search.frame.__state.points[1][5], t.clear.frame.__state.points[1][5])
		end
		Check(28)
		t:SetWidth(600)
		Check(28)
		t.context:SetTheme({ controls = { md = 32 } })
		Check(32)
	end)

	it("keeps both active symbols visible after the pointer leaves", function()
		local t = Setup()
		local h = t.headers.name
		assert.is_false(h.menu.glyph:IsShown())
		h:RunScript("OnEnter")
		assert.is_true(h.menu.glyph:IsShown())
		t:Sort("price")
		t:Sort("name", "asc", true)
		t:SetFilter("name", { text = "a" })
		h:RunScript("OnLeave")
		assert.is_true(h.menu.glyph:IsShown())
		assert.is_true(h.menu.filter:IsShown())
		assert.equals("2", h.menu.rank:GetText())
	end)

	it("sorts raw values, preserves ties and cycles back to source order", function()
		local t = Setup()
		t:Sort("price")
		assert.equals(2, t.list.items[1].key)
		assert.equals(1, t.list.items[2].key)
		t:Sort("price")
		t:Sort("name", nil, true)
		assert.equals(3, t.list.items[1].key)
		t:Sort("price")
		assert.equals(0, #t.prefs.sort)
		assert.equals(1, t.list.items[1].key)
	end)

	it("combines filters and restores independent preferences", function()
		local t = Setup({ search = true })
		t:SetSearch("e")
		t:SetFilter("price", { min = 9, max = 11 })
		t:SetFilter("online", false)
		t:SetVisible("price", false)
		local state = t:GetState()
		t:SetFilter("name", { mode = "starts", text = "a" })
		assert.is_true(t.reset:IsShown())
		t:ClearFilters()
		t:RestoreState(state)
		assert.equals(1, #t.list.items)
		assert.is_nil(t.layout.price)
		t:SetLoading(true)
		assert.equals("Loading...", t.message:GetText())
		t:SetRows({})
		t:SetLoading(false)
		assert.equals("No data", t.message:GetText())
		t:Release()
	end)

	it("bounds changes, keeps fixed widths and shares the body width", function()
		local t = Setup({ bordered = true, corners = "sharp", height = 88 })
		t:Resize("name", 10)
		assert.equals(80, t.layout.name.w)
		assert.equals(90, t.layout.online.w)
		assert.equals(t.list.area:GetContent():GetWidth(), t.layout.online.x + 90)
		t:Resize("name", 900)
		assert.equals(250, t.layout.name.w)
		t:AutoFit("name")
		assert.is_true(t.layout.name.w < 250)
	end)

	it("keeps keys across replacements and updates a visible value in place", function()
		local t = Setup({ selection = "multiple", header = false, density = "compact" })
		t:Select(1)
		t:Select(2)
		t:SetRows({ { id = 1, name = "New", price = 1 } })
		local row = t.list:GetRow(t.keys[1])
		assert.is_true(row.tint:IsShown())
		t.rows[1].price = 8
		t:RefreshRow(1)
		assert.equals("8c", row.cells.price.text:GetText())
		assert.is_false(t.headers.name:IsShown())
	end)

	it("filters categories, dates, numeric bounds and custom values", function()
		local t = Setup()
		local row = t.rows[1]
		local c = t.columns[2]
		for _, kind in ipairs({ "date", "number" }) do
			c.type = kind
			t:SetFilter("price", { min = 5 })
			assert.equals(2, #t.list.items)
		end
		c.type = "category"
		t:SetFilter("price", { [2] = true })
		assert.equals(2, t.list.items[1].key)
		c.predicate = function(v, q) return v > tonumber(q) end
		t:SetFilter("price", "8")
		assert.equals(row, t.list.items[1].data)
		t:Menu(c, t.headers.price)
	end)
	it("commits the guide only on release and stops its update script", function()
		local t = Setup()
		local rail = t.headers.name.rail
		local original = t.layout.name.w
		Helpers.Mock.MoveCursor(300, 100)
		rail:RunScript("OnMouseDown", "LeftButton")
		Helpers.Mock.MoveCursor(250, 100)
		rail:RunScript("OnUpdate", 0.1)
		assert.equals(original, t.layout.name.w)
		assert.is_true(t.guide:IsShown())
		rail:RunScript("OnMouseUp", "LeftButton")
		assert.is_true(t.layout.name.w < original)
		assert.is_false(t.guide:IsShown())
		assert.is_nil(rail:GetScript("OnUpdate"))
	end)

	it("closes text and range popovers with the shared corner control", function()
		local t = Setup()
		for _, id in ipairs({ "name", "price" }) do
			t:Edit(t.byId[id], "Filter")
			assert.is_true(t.editor:IsShown())
			assert.is_not_nil(t.editor.close.glyph)
			t.editor.close.frame:RunScript("OnClick", "LeftButton")
			assert.is_false(t.editor:IsShown())
		end
	end)

	it("uses the header and debounces the filter editor", function()
		local t = Setup()
		t.headers.price:RunScript("OnClick", "LeftButton")
		assert.equals(2, t.list.items[1].key)
		t:Edit(t.columns[1], "starts")
		local input = t.editor.first
		input:SetText("A")
		input.edit:RunScript("OnTextChanged", true)
		t.frame:RunScript("OnUpdate", 0.1)
		assert.equals(3, #t.list.items)
		t.frame:RunScript("OnUpdate", 0.15)
		assert.equals(2, #t.list.items)
		assert.is_nil(t.frame:GetScript("OnUpdate"))
	end)

	it("reuses custom cells without a filter pass during scroll", function()
		local t = Setup({ height = 140 })
		local calls, made = 0, 0
		local rows = {}
		for i = 1, 1000 do rows[i] = { id = i } end
		local grid = t.context:Table(UIParent, {
			height = 140, rows = rows,
			columns = { { id = "id",
				create = function() made = made + 1 end,
				bind = function(cell, v) cell.value = v end,
				predicate = function() calls = calls + 1 return true end,
			} },
		})
		grid:SetFilter("id", "active")
		for i = 1, 100 do grid.list.area:ScrollTo(i * 28, true) end
		-- Only the pooled rows make cells, not every row scrolled past.
		assert.is_true(made <= 8, made .. " cells")
		assert.equals(1000, calls)
		assert.equals(101, grid.list:GetRow(grid.keys[101]).cells.id.value)
	end)
end)

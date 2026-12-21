local Helpers = require("helpers")

local function Setup()
	return Helpers.LoadLibrary():New("Host")
end

local function Type(search, text)
	search.edit:SetText(text)
	search.edit:RunScript("OnTextChanged", true)
end

describe("Item search", function()
	local items = {
		{ id = 2770, name = "Copper Ore", icon = 134566 },
		{ id = 2840, name = "Copper Bar", icon = 133216 },
	}

	it("previews matches, selects by keyboard and clears an edited selection", function()
		local UI = Setup()
		local calls = 0
		local search = UI:ItemSearch(UIParent, {
			items = items, onSelect = function() calls = calls + 1 end,
		})
		search.edit:RunScript("OnEditFocusGained")
		Type(search, "oPP")
		assert.equals(2, #search.matches)
		assert.equals("ID: 2770", search.rows[1].id:GetText())
		assert.is_nil(search:GetItem())
		search.edit:RunScript("OnArrowPressed", "DOWN")
		search.edit:RunScript("OnEnterPressed")
		assert.equals(items[2], search:GetItem())
		assert.equals("ID: 2840", search.idText:GetText())
		assert.equals("Copper Bar", search:GetText())
		assert.is_false(search.popup:IsShown())
		Type(search, "")
		assert.equals("", search.idText:GetText())
		assert.is_nil(search:GetItem())
		assert.equals(2, calls)
		search:SetItem(items[1])
		assert.equals(2, calls)
		search:Release()
	end)

	it("uses an exact ID, supports clicks and hides stale rows", function()
		local UI = Setup()
		local search = UI:ItemSearch(UIParent, { items = items })
		search.edit:RunScript("OnEditFocusGained")
		Type(search, "copper")
		Type(search, "2770")
		assert.is_false(search.rows[2]:IsShown())
		search.rows[1]:RunScript("OnClick")
		assert.equals(items[1], search:GetItem())
		Type(search, "missing")
		assert.is_true(search.message:IsShown())
		search.edit:RunScript("OnEditFocusLost")
		assert.is_false(search.popup:IsShown())
	end)

	it("discards late results and accepts the current client lookup", function()
		local UI = Setup()
		local requested, ready
		C_Item.DoesItemExistByID = function() return true end
		C_Item.RequestLoadItemDataByID = function(id) requested = id end
		C_Item.GetItemNameByID = function(id) if ready == id then return "Runecloth" end end
		local search = UI:ItemSearch(UIParent, { items = items })
		search.edit:RunScript("OnEditFocusGained")
		Type(search, "14047")
		assert.equals(14047, requested)
		Type(search, "ore")
		search.control:RunScript("OnEvent", "ITEM_DATA_LOAD_RESULT", 14047, true)
		assert.equals(items[1], search.matches[1])
		Type(search, "14047")
		ready = 14047
		search.control:RunScript("OnEvent", "ITEM_DATA_LOAD_RESULT", 14047, true)
		search.edit:RunScript("OnEnterPressed")
		assert.equals("Runecloth", search:GetText())
		search:Release()
	end)
end)

describe("Input units", function()
	it("reserves the suffix width across theme changes", function()
		local UI = Setup()
		local plain = UI:Input(UIParent)
		for _, unit in ipairs({ "gold", "silver", "copper", "seconds" }) do
			local input = UI:Input(UIParent, { unit = unit })
			UI:SetTheme({ preset = "gold" })
			local edge = input.unitFill:GetAnchor("TOPLEFT")[4]
			assert.is_true(edge < 0)
			assert.equals(plain.edit:GetAnchor("BOTTOMRIGHT")[4] + edge, input.edit:GetAnchor("BOTTOMRIGHT")[4])
			if unit == "seconds" then
				assert.equals(unit, input.unitText:GetText())
			else
				assert.is_true(input.coin.__state.texture:lower():find(unit) ~= nil)
			end
			input:Release()
		end
	end)
end)

describe("Toggle sizes", function()
	it("draws its knob at about 70% of a button's height, thin and narrow under two cells", function()
		local UI = Setup()
		local compact = UI:Toggle(UIParent)
		local cells, texel = compact.knobBox:GetMetrics()
		cells = 2 * cells
		local inset = compact.box:GetInset()
		local previous = 0
		for _, size in ipairs({ false, "sm", "md", "lg", "xl" }) do
			local toggle = size and UI:Toggle(UIParent, { size = size }) or compact
			local before = cells
			if size then
				local button = UI:Button(UIParent, { size = size, text = size })
				before = math.max(cells, button:GetFrame():GetHeight() - 2 * inset)
			end
			local knob = toggle.knob:GetHeight()
			assert.is_true(math.abs(knob - math.max(17 * texel, 0.7 * before)) <= 1, tostring(size))
			assert.is_true(knob >= previous)
			assert.equals(knob + 2 * inset, toggle.track:GetHeight())
			assert.equals(knob < cells, toggle.knobBox.opts.narrow == true)
			assert.equals(knob < cells, toggle.knobBox.opts.thin == true)
			assert.is_true(toggle.travel > 0)
			previous = knob
		end
	end)
end)

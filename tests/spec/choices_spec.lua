local Helpers = require("helpers")

local function State(region) return region.__state end

local function Setup(theme)
	local FUI = Helpers.LoadLibrary()
	return FUI, FUI:New("Host", theme)
end

-- x and y of a widget's first anchor.
local function Offset(widget)
	local point = State(widget:GetFrame()).points[1]
	return point[4], point[5]
end

local function Click(widget)
	widget:GetFrame():RunScript("OnClick", "LeftButton")
end

describe("SelectionCard #choices", function()
	it("stacks its content, title row and description, and grows with them", function()
		local _, UI = Setup()
		local card = UI:SelectionCard(UIParent, { title = "Square", width = 180, contentHeight = 60 })
		local content = card:GetContent()
		assert.is_true(State(content).shown ~= false)
		local pad = card.box:GetInset() + 8
		assert.equals(180 - 2 * pad, content:GetWidth())
		assert.equals(60, content:GetHeight())
		local plain = card:GetHeight()
		card:SetDescription("Small square frames.")
		assert.is_true(card:GetHeight() > plain)
		assert.is_true(card.detail:IsShown())
		card:SetDescription(nil)
		assert.equals(plain, card:GetHeight())
		local bare = UI:SelectionCard(UIParent, { title = "Bare", contentHeight = 0 })
		assert.is_false(State(bare:GetContent()).shown)
		assert.is_true(bare:GetHeight() < plain)
	end)

	it("puts badges left of the indicator and reuses them", function()
		local _, UI = Setup()
		local card = UI:SelectionCard(UIParent, { title = "Raid", width = 200, badges = { "New", { text = "40", color = "accentMuted" } } })
		assert.equals(2, #card.badges)
		assert.equals("New", card.badges[1]:GetText())
		assert.same(UI.theme.colors.accentMuted, State(card.badges[2].middle).vertexColor)
		local first, second = card.badges[1], card.badges[2]
		assert.is_true(Offset(first) < Offset(second))
		assert.is_true(Offset(second) < Offset(card.indicator))
		card:SetBadges({ "Old" })
		assert.equals(first, card.badges[1])
		assert.equals("Old", first:GetText())
		assert.is_false(second:IsShown())
		local none = UI:SelectionCard(UIParent, { title = "None", indicator = false })
		assert.is_nil(none.indicator)
	end)

	it("takes the button theme's colours and shows the tick while selected", function()
		local _, UI = Setup()
		local theme = UI.theme
		local card = UI:SelectionCard(UIParent, { title = "Square" })
		assert.same(theme.colors.border, State(card.box.corners.tl).vertexColor)
		assert.is_false(card.indicator:GetChecked())
		assert.is_false(State(card.indicator.check).shown)
		card:GetFrame():RunScript("OnEnter")
		assert.same(theme.colors.borderHover, State(card.box.corners.tl).vertexColor)
		assert.is_true(card.indicator.state.hover)
		card:GetFrame():RunScript("OnMouseDown", "LeftButton")
		assert.same(theme.colors.surfacePressed, State(card.box.fill).vertexColor)
		card:GetFrame():RunScript("OnLeave")
		card:SetSelected(true)
		assert.same(theme.colors.accent, State(card.box.corners.tl).vertexColor)
		assert.same(theme.colors.selected, State(card.box.fill).vertexColor)
		assert.is_true(card.indicator:GetChecked())
		assert.is_true(State(card.indicator.check).shown)
		card:SetEnabled(false)
		assert.is_false(card.indicator:IsEnabled())
		assert.same(theme.colors.borderDisabled, State(card.box.corners.tl).vertexColor)
		assert.same(theme.colors.textDisabled, State(card.title).textColor)
		assert.equals(0.5, State(card:GetContent()).alpha)
	end)

	it("calls onClick without selecting itself, and not while disabled", function()
		local _, UI = Setup()
		local clicks = 0
		local card = UI:SelectionCard(UIParent, { title = "Square", onClick = function() clicks = clicks + 1 end })
		Click(card)
		assert.equals(1, clicks)
		assert.is_false(card:IsSelected())
		card:SetEnabled(false)
		Click(card)
		assert.equals(1, clicks)
	end)

	it("releases its badges and indicator and forgets onClick", function()
		local _, UI = Setup()
		local clicks = 0
		local card = UI:SelectionCard(UIParent, { title = "Square", badges = { "New" }, onClick = function() clicks = clicks + 1 end })
		local frame = card:GetFrame()
		card:Release()
		assert.is_true(card.badges[1].released)
		assert.is_true(card.indicator.released)
		assert.is_nil(frame:GetScript("OnClick"))
		assert.equals(0, clicks)
	end)
end)

describe("ChoiceGroup #choices", function()
	local MODES = {
		{ value = "solo", label = "Solo" }, { value = "party", label = "Party" },
		{ value = "raid", label = "Raid" }, { value = "arena", label = "Arena", disabled = true },
	}

	it("chooses one value, with one onChange per change", function()
		local _, UI = Setup()
		local seen = {}
		local group = UI:ChoiceGroup(UIParent, {
			options = MODES, value = "solo",
			onChange = function(_, value, option) seen[#seen + 1] = { value, option.label } end,
		})
		local solo, party = group:GetControl("solo"), group:GetControl("party")
		assert.is_true(solo:IsSelected())
		Click(party)
		assert.equals("party", group:GetValue())
		assert.is_true(party:IsSelected())
		assert.is_false(solo:IsSelected())
		Click(party)
		assert.same({ { "party", "Party" } }, seen)
		group:SetValue("raid")
		assert.is_true(group:IsSelected("raid"))
		assert.is_false(party:IsSelected())
		assert.equals(1, #seen)
		group:SetValue(nil)
		assert.is_nil(group:GetValue())
	end)

	it("turns values on and off with multiple, and hands out copies", function()
		local _, UI = Setup()
		local seen = {}
		local group = UI:ChoiceGroup(UIParent, {
			options = MODES, multiple = true, values = { solo = true },
			onChange = function(_, values) seen[#seen + 1] = values end,
		})
		Click(group:GetControl("raid"))
		Click(group:GetControl("solo"))
		assert.same({ { solo = true, raid = true }, { raid = true } }, seen)
		local values = group:GetValue()
		values.party = true
		assert.is_false(group:IsSelected("party"))
		group:SetValue({ party = true, solo = true })
		assert.same({ party = true, solo = true }, group:GetValue())
		assert.is_true(group:GetControl("party"):IsSelected())
		assert.equals(2, #seen)
	end)

	it("ignores clicks on a disabled option and while disabled", function()
		local _, UI = Setup()
		local changes = 0
		local group = UI:ChoiceGroup(UIParent, { options = MODES, value = "solo", onChange = function() changes = changes + 1 end })
		local arena = group:GetControl("arena")
		assert.is_false(arena:IsEnabled())
		Click(arena)
		group:Click(arena)
		group:SetEnabled(false)
		assert.is_false(group:GetControl("party"):IsEnabled())
		Click(group:GetControl("party"))
		group:Click(group:GetControl("party"))
		assert.equals("solo", group:GetValue())
		assert.equals(0, changes)
		group:SetEnabled(true)
		assert.is_true(group:GetControl("party"):IsEnabled())
		assert.is_false(arena:IsEnabled())
	end)

	it("lays six cards out in three equal columns with rows as tall as their tallest", function()
		local _, UI = Setup()
		local options = {}
		for index = 1, 6 do
			options[index] = { value = index, title = "Preset " .. index, description = index == 2 and "Taller" or nil }
		end
		local group = UI:ChoiceGroup(UIParent, { control = "card", options = options, columns = 3, width = 480, spacing = 12, rowSpacing = 16 })
		local controls = group:GetControls()
		local cell = controls[1]:GetWidth()
		assert.is_true(cell <= (480 - 24) / 3 and cell > (480 - 24) / 3 - 1)
		for index = 1, 6 do assert.equals(cell, controls[index]:GetWidth()) end
		assert.same({ 0, 0 }, { Offset(controls[1]) })
		assert.same({ cell + 12, 0 }, { Offset(controls[2]) })
		assert.same({ 2 * (cell + 12), 0 }, { Offset(controls[3]) })
		local top = controls[2]:GetHeight()
		assert.equals(top, controls[1]:GetHeight())
		assert.equals(top, controls[3]:GetHeight())
		assert.same({ 0, -(top + 16) }, { Offset(controls[4]) })
		assert.is_true(controls[4]:GetHeight() < top)
		assert.equals(480, group:GetWidth())
		assert.equals(top + 16 + controls[4]:GetHeight(), group:GetHeight())
	end)

	it("wraps buttons at its width and lays out again when resized", function()
		local _, UI = Setup()
		local group = UI:ChoiceGroup(UIParent, { options = MODES, width = 1000, spacing = 8 })
		local controls = group:GetControls()
		local height = controls[1]:GetHeight()
		assert.equals(height, group:GetHeight())
		-- Two buttons a row: as wide as the wider pair.
		local first = controls[1]:GetWidth() + controls[2]:GetWidth()
		group:SetWidth(math.max(first, controls[3]:GetWidth() + controls[4]:GetWidth()) + 8)
		assert.same({ 0, -(height + 8) }, { Offset(controls[3]) })
		assert.equals(2 * height + 8, group:GetHeight())
		local single = UI:ChoiceGroup(UIParent, { options = MODES, width = 60, wrap = false })
		local _, y = Offset(single:GetControls()[4])
		assert.equals(0, y)
		assert.equals(single:GetControls()[1]:GetHeight(), single:GetHeight())
	end)

	it("lays out again when a control resizes itself", function()
		local _, UI = Setup()
		local group = UI:ChoiceGroup(UIParent, { options = MODES, spacing = 8, wrap = false })
		local width = group:GetWidth()
		group:GetControl("solo"):SetText("Solo, but a lot longer")
		assert.is_true(group:GetWidth() > width)
		local first = group:GetControl("solo")
		assert.equals(first:GetWidth() + 8, (Offset(group:GetControl("party"))))
	end)

	it("reuses controls for new options, unbinds what goes, and leaves no stale callbacks", function()
		local _, UI = Setup()
		local bound, unbound, changes = {}, {}, 0
		-- Options match by identity: the same tables bind nothing again.
		local A, B, C, X = { value = "a" }, { value = "b" }, { value = "c" }, { value = "x", title = "X" }
		local group = UI:ChoiceGroup(UIParent, {
			control = "card", options = { A, B, C }, value = "c",
			onBind = function(_, _, option) bound[#bound + 1] = option.value end,
			onUnbind = function(_, _, option) unbound[#unbound + 1] = option.value end,
			onChange = function() changes = changes + 1 end,
		})
		assert.same({ "a", "b", "c" }, bound)
		local first, third = group.controls[1], group.controls[3]
		for _ = 1, 3 do group:SetOptions({ X, B }) end
		assert.equals(first, group.controls[1])
		assert.equals("X", first:GetTitle())
		assert.same({ "a", "b", "c", "x" }, bound)
		assert.same({ "a", "c" }, unbound)
		assert.is_false(third:IsShown())
		assert.is_nil(third.option)
		-- A hidden control's click does nothing; "c" stays chosen for when it comes back.
		group:Click(third)
		assert.equals(0, changes)
		assert.equals("c", group:GetValue())
		group:SetOptions({ X, B, C })
		assert.equals(third, group.controls[3])
		assert.is_true(third:IsSelected())
		group:Rebind()
		assert.same({ "a", "c", "x", "b", "c" }, unbound)
		local frame = first:GetFrame()
		group:Release()
		assert.is_true(first.released)
		assert.is_nil(frame:GetScript("OnClick"))
		assert.equals(8, #unbound)
		group:Click(first)
		assert.equals(0, changes)
	end)

	it("makes a button anew when its icon changes", function()
		local _, UI = Setup()
		local group = UI:ChoiceGroup(UIParent, { options = { { value = "a", label = "A", icon = 134400 } } })
		local old = group.controls[1]
		group:SetOptions({ { value = "a", label = "A", icon = 134400 } })
		assert.equals(old, group.controls[1])
		group:SetOptions({ { value = "a", label = "A", symbol = "check" } })
		assert.is_true(old.released)
		assert.is_false(group.controls[1] == old)
		assert.is_true(group.controls[1]:IsShown())
	end)

	it("restyles its controls on a theme change", function()
		local _, UI = Setup()
		local group = UI:ChoiceGroup(UIParent, { control = "card", options = { { value = "a" }, { value = "b" } }, value = "a", columns = 2, width = 300 })
		UI:SetTheme({ preset = "gold" })
		assert.same(UI.theme.colors.accent, State(group:GetControl("a").box.corners.tl).vertexColor)
		assert.equals(300, group:GetWidth())
	end)
end)

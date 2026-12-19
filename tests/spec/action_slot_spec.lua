local Helpers = require("helpers")

local function State(region) return region.__state end

local EMPTY = { action = "none" }
local SPELLS = {
	[2061] = { name = "Flash Heal", icon = 135907 },
	[139] = { name = "Renew", icon = 135953 },
}

-- A slot that takes spells from the cursor and saves them unless `saved`
-- says no. Returns the slot and the record of what it was handed.
local function Setup(opts)
	local FUI = Helpers.LoadLibrary()
	local UI = FUI:New("Host")
	local record = { changes = {}, saved = true }
	opts = opts or {}
	opts.accept = opts.accept or function()
		local kind, _, _, spellID = GetCursorInfo()
		if kind == nil then return nil end
		if kind ~= "spell" then return nil, "Only spells and macros fit here." end
		return { action = "spell", id = spellID }
	end
	opts.describe = opts.describe or function(value)
		if value.action == "none" then return { name = "Nothing" } end
		local spell = SPELLS[value.id]
		return { icon = spell.icon, name = spell.name, status = "Spell", inactive = value.id == 139 }
	end
	opts.onChange = opts.onChange or function(value)
		record.changes[#record.changes + 1] = value
		if record.saved then return true end
		return false, "Not in this specialization."
	end
	if opts.empty == nil then opts.empty = EMPTY end
	return UI:ActionSlot(UIParent, opts), record, UI
end

local function Carry(...)
	Helpers.Mock.cursorInfo = { ... }
end

describe("ActionSlot #components", function()
	it("takes a dropped spell, shows it and clears the cursor", function()
		local slot, record = Setup({ label = "Left click" })
		slot:SetValue(EMPTY)
		Carry("spell", 1, "spell", 2061)
		slot.slot:RunScript("OnReceiveDrag")
		assert.same({ { action = "spell", id = 2061 } }, record.changes)
		assert.same({ action = "spell", id = 2061 }, slot:GetValue())
		assert.equals("Flash Heal", slot.name:GetText())
		assert.equals("Spell", slot.status:GetText())
		assert.is_nil(GetCursorInfo())
		assert.is_true(slot.clear:IsEnabled())
	end)

	it("takes a click while carrying a spell the same way", function()
		local slot, record = Setup()
		Carry("spell", 1, "spell", 2061)
		slot.slot:RunScript("OnClick", "LeftButton")
		assert.equals(1, #record.changes)
		assert.equals("Flash Heal", slot.name:GetText())
	end)

	it("keeps the value and the cursor when the save fails, and shows why", function()
		local slot, record, UI = Setup()
		slot:SetValue({ action = "spell", id = 2061 })
		record.saved = false
		Carry("spell", 1, "spell", 139)
		slot.slot:RunScript("OnReceiveDrag")
		assert.same({ action = "spell", id = 2061 }, slot:GetValue())
		assert.is_not_nil(GetCursorInfo())
		assert.equals("Not in this specialization.", slot.status:GetText())
		assert.same(UI.theme.colors.danger, State(slot.status:GetFrame()).textColor)
		slot:SetValue({ action = "spell", id = 139 })
		assert.is_nil(slot:GetMessage())
	end)

	it("shows the reason for a refused cursor and selects on an empty click", function()
		local selected = 0
		local slot, record = Setup({ onSelect = function() selected = selected + 1 end })
		Carry("item", 6948)
		slot.slot:RunScript("OnReceiveDrag")
		assert.equals("Only spells and macros fit here.", slot.status:GetText())
		assert.equals(0, #record.changes)
		ClearCursor()
		slot.slot:RunScript("OnReceiveDrag")
		assert.equals(0, selected)
		slot.slot:RunScript("OnClick", "LeftButton")
		assert.equals(1, selected)
	end)

	it("greys an inactive action and colours its status", function()
		local slot, _, UI = Setup()
		slot:SetValue({ action = "spell", id = 139 })
		assert.is_true(State(slot.icon.texture).desaturated)
		assert.same(UI.theme.colors.danger, State(slot.status:GetFrame()).textColor)
		slot:SetValue({ action = "spell", id = 2061 })
		assert.is_false(State(slot.icon.texture).desaturated)
	end)

	it("clears to a copy of the empty value, and disables Clear while empty", function()
		local slot, record = Setup()
		slot:SetValue({ action = "spell", id = 2061 })
		slot.clear:GetFrame():RunScript("OnClick", "LeftButton")
		assert.same(EMPTY, record.changes[1])
		assert.is_false(EMPTY == record.changes[1])
		assert.is_false(slot.clear:IsEnabled())
		assert.equals("Nothing", slot.name:GetText())
	end)

	it("lays out the label, the slot and the buttons right to left under it", function()
		local clicked = 0
		local slot = Setup({
			label = "Left click", width = 260,
			extras = { { text = "Spellbook", onClick = function() clicked = clicked + 1 end } },
		})
		local clear, extra = slot.buttons[1], slot.buttons[2]
		assert.equals("TOPRIGHT", State(clear:GetFrame()).points[1][1])
		assert.equals(clear:GetFrame(), State(extra:GetFrame()).points[1][2])
		assert.equals(260, slot:GetWidth())
		local top = State(slot.slot).points[1][5]
		assert.is_true(top < 0)
		local height = -top + slot.icon:GetHeight() + 6 + clear:GetHeight()
		assert.is_true(math.abs(slot:GetHeight() - height) < 0.01)
		extra:GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(1, clicked)
	end)

	it("disables combat-locked extras in combat", function()
		local clicked = 0
		local slot = Setup({
			extras = {
				{ text = "Spellbook", combatLocked = true, onClick = function() clicked = clicked + 1 end },
				{ text = "Help", onClick = function() end },
			},
		})
		local locked, free = slot.buttons[2], slot.buttons[3]
		Helpers.Mock.State.SetCombat(true)
		assert.is_false(locked:IsEnabled())
		assert.is_true(free:IsEnabled())
		Helpers.Mock.State.SetCombat(false)
		assert.is_true(locked:IsEnabled())
		locked:GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(1, clicked)
	end)

	it("takes nothing while disabled", function()
		local slot, record = Setup()
		slot:SetEnabled(false)
		Carry("spell", 1, "spell", 2061)
		slot.slot:RunScript("OnReceiveDrag")
		assert.equals(0, #record.changes)
		assert.is_false(slot.clear:IsEnabled())
	end)

	it("draws one row when compact, with no label, status or buttons", function()
		local slot = Setup({ compact = true, label = "Ignored", width = 120 })
		slot:SetValue({ action = "spell", id = 2061 })
		assert.is_nil(slot.label)
		assert.is_nil(slot.status)
		assert.equals(0, #slot.buttons)
		assert.equals(20, slot.icon:GetWidth())
		assert.equals(120, slot:GetWidth())
		assert.equals(slot:GetFrame(), State(slot.slot).points[1][2])
	end)

	it("shows its tooltip and drops its scripts on release", function()
		local slot = Setup({ tooltip = { title = "Left click", text = "Drop a spell here." } })
		local tooltip = Helpers.StubTooltip()
		slot.slot:RunScript("OnEnter")
		assert.is_true(tooltip.shown)
		slot:Release()
		assert.is_nil(slot.slot:GetScript("OnReceiveDrag"))
		assert.is_true(slot.clear.released)
	end)
end)

local _, ns = ...

--[[
Action slots: drop a spell or a macro from the spellbook, an action bar or
the macro window, or click with one on the cursor. The page keeps what you
drop until /reload; its values carry their own name and icon, so describe
needs no client calls.
]]
local COLUMN = 290
local EMPTY = { action = "none" }

-- The cursor's spell or macro as a value, or why it doesn't fit.
local function Accept()
	local kind, first, _, spellID = GetCursorInfo()
	if kind == nil then return nil end
	if kind == "spell" then
		local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spellID)
		if not info then return nil, "That spell has no information yet." end
		return { action = "spell", id = spellID, name = info.name, icon = info.iconID }
	elseif kind == "macro" then
		local name, icon = GetMacroInfo(first)
		if not name then return nil, "That macro was deleted." end
		return { action = "macro", id = first, name = name, icon = icon }
	end
	return nil, "Only spells and macros fit here."
end

local function Describe(value)
	if value.action == "none" then return { status = "Drop a spell or macro" } end
	local status = value.action == "spell" and "Spell" or "Macro"
	if value.inactive then status = status .. " · not known by this character" end
	return { icon = value.icon, name = value.name, status = status, inactive = value.inactive }
end

local function Section(UI, parent, text, x, y)
	local heading = UI:Heading(parent, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT", x, -y)
	return heading
end

local function Slot(UI, page, opts)
	opts.accept, opts.describe, opts.empty = Accept, Describe, EMPTY
	opts.placeholder = "Empty"
	opts.onChange = opts.onChange or function() return true end
	local slot = UI:ActionSlot(page, opts)
	slot:SetValue(opts.value or EMPTY)
	return slot
end

local function Slots(UI, page)
	Section(UI, page, "Action slots", 0, 0)
	local spellbook = {
		text = "Spellbook", tooltip = "Opens the spellbook. Not in combat.", combatLocked = true,
		onClick = function() if ToggleSpellBook then ToggleSpellBook("spell") end end,
	}
	local slots = {
		Slot(UI, page, {
			label = "Left click", width = 260, extras = { spellbook },
			tooltip = { title = "Left click", text = "Drop a spell or macro here, or click with one on the cursor." },
			value = { action = "spell", id = 2061, name = "Flash Heal", icon = 135907 },
		}),
		Slot(UI, page, { label = "Right click", width = 260, extras = { spellbook } }),
		Slot(UI, page, {
			label = "Shift + left click", width = 260,
			value = { action = "spell", id = 139, name = "Renew", icon = 135953, inactive = true },
		}),
		Slot(UI, page, {
			label = "Refuses every drop", width = 260,
			value = { action = "macro", id = 1, name = "Dispel", icon = 136066 },
			onChange = function() return false, "Saved bindings are locked in this preview." end,
		}),
	}
	slots[4]:ShowMessage("Saved bindings are locked in this preview.")
	local y = 24
	for _, slot in ipairs(slots) do
		slot:SetPoint("TOPLEFT", 0, -y)
		y = y + slot:GetHeight() + 16
	end
	ns.Gallery.actionSlots = slots
end

-- Compact slots as the lines of a grid cell: friendly and hostile.
local function Compact(UI, page)
	local x = COLUMN
	Section(UI, page, "Compact", x, 0)
	local cell = CreateFrame("Frame", nil, page)
	cell:SetSize(220, 56)
	cell:SetPoint("TOPLEFT", x, -24)
	local box = UI:Box(cell, { fill = "surface", shadow = false })
	local inset = box:GetInset() + 4
	local lines = {
		Slot(UI, cell, { compact = true, value = { action = "spell", id = 2061, name = "Flash Heal", icon = 135907 } }),
		Slot(UI, cell, { compact = true }),
	}
	for index, line in ipairs(lines) do
		line:SetPoint("TOPLEFT", cell, "TOPLEFT", inset, -inset - (index - 1) * 22)
		line:SetPoint("RIGHT", cell, "RIGHT", -inset, 0)
	end
	ns.Gallery.compactSlots = lines
end

local function Build(UI, page)
	Slots(UI, page)
	Compact(UI, page)
end

ns.Gallery:AddPage("actions", "Actions", Build)

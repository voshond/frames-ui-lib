local _, ns = ...

--[[
Text boxes, lists, and window parts: a panel that moves and resizes, a card
with a drag handle, and a button that opens a modal.
]]
local COLUMN = 290

local function Section(UI, parent, text, x, y)
	local heading = UI:Heading(parent, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT", x, -y)
	return heading
end

local function TextBoxes(UI, page)
	Section(UI, page, "Text boxes", 0, 0)
	local empty = UI:TextBox(page, { width = 260, height = 84, placeholder = "Notes for this character" })
	empty:SetPoint("TOPLEFT", 0, -24)
	local filled = UI:TextBox(page, {
		width = 260, height = 84,
		text = "Farm Arcanite at the Burning Steppes.\nSell the bars on Tuesday after the reset.",
	})
	filled:SetPoint("TOPLEFT", 0, -118)
	filled:SetState("focused", true)
	local disabled = UI:TextBox(page, { width = 260, height = 52, text = "Read only", disabled = true })
	disabled:SetPoint("TOPLEFT", 0, -212)
end

local function Lists(UI, page)
	Section(UI, page, "Lists", COLUMN, 0)
	local numbered = UI:List(page, {
		style = "number", width = 260,
		items = {
			"Open the auction house",
			"Scan every page of herbs, then post below the cheapest seller",
			"Collect the gold",
		},
	})
	numbered:SetPoint("TOPLEFT", COLUMN, -24)
	local bullets = UI:List(page, {
		style = "bullet", width = 260,
		items = { "Arcanite Bar", "Black Lotus, the rarest herb in the old world", "Elemental Fire" },
	})
	bullets:SetPoint("TOPLEFT", numbered:GetFrame(), "BOTTOMLEFT", 0, -16)
	local checks = UI:List(page, {
		style = "check", width = 260,
		items = { { text = "Daily cooldowns", checked = true }, "Restock reagents for the raid tonight", "Repair" },
	})
	checks:SetPoint("TOPLEFT", bullets:GetFrame(), "BOTTOMLEFT", 0, -16)
end

local function Windows(UI, page)
	local x = 2 * COLUMN
	Section(UI, page, "Windows", x, 0)
	local resizable = UI:Panel(page, {
		width = 270, height = 170, title = "Drag me, size me", movable = true, resizable = true,
		minWidth = 200, minHeight = 120,
	})
	resizable:SetPoint("TOPLEFT", x, -24)
	local hint = UI:Paragraph(resizable:GetContent(), {
		text = "Drag the header to move this window. The grip in the corner resizes it.",
	})
	hint:SetPoint("TOPLEFT")
	hint:SetPoint("TOPRIGHT")

	local card = UI:Panel(page, { width = 270, height = 56 })
	card:SetPoint("TOPLEFT", x, -210)
	local handle = UI:DragHandle(card:GetFrame(), { tooltip = "Move" })
	handle:SetPoint("LEFT", 12, 0)
	local label = UI:Text(card:GetFrame(), { text = "A card with a drag handle", style = "label" })
	label:SetPoint("LEFT", handle:GetFrame(), "RIGHT", 8, 0)

	local modal = UI:Modal(UIParent, {
		title = "Delete the profile?",
		text = "The profile's settings and saved positions are deleted too. You can't undo this.",
		primary = { text = "Delete" },
		secondary = { text = "Cancel" },
	})
	ns.Gallery.modal = modal
	local open = UI:Button(page, { text = "Open modal", variant = "primary", onClick = function() modal:Open() end })
	open:SetPoint("TOPLEFT", x, -282)
end

local function Build(UI, page)
	TextBoxes(UI, page)
	Lists(UI, page)
	Windows(UI, page)
end

ns.Gallery:AddPage("windows", "Windows", Build)

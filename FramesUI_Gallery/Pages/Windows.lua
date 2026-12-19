local _, ns = ...

--[[
Text boxes, segment buttons, lists, window parts (a panel that moves and
resizes, a card with a drag handle, buttons that open a modal, with and
without a scrim) and
content that scrolls.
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
		text = "Farm Arcanite at the Burning Steppes.\nSell the bars on Tuesday after the reset.\n"
			.. "Keep twenty for the guild bank.\nCheck the price of Thorium first.\nPost the rest in stacks of five.",
	})
	filled:SetPoint("TOPLEFT", 0, -118)
	filled:SetState("focused", true)
	local disabled = UI:TextBox(page, { width = 260, height = 52, text = "Read only", disabled = true })
	disabled:SetPoint("TOPLEFT", 0, -212)
end

local function SegmentButtons(UI, page)
	local y = 290
	Section(UI, page, "Segment buttons", 0, y)
	local specs = {
		{ options = { { value = "buy", label = "Buy" }, { value = "sell", label = "Sell" } }, value = "buy" },
		{
			width = 260, value = "week",
			options = { { value = "day", label = "Day" }, { value = "week", label = "Week" }, { value = "month", label = "Month" } },
		},
		{
			width = 260, value = 3,
			options = {
				{ value = 1, label = "I" }, { value = 2, label = "II" }, { value = 3, label = "III" },
				{ value = 4, label = "IV" }, { value = 5, label = "V" },
			},
		},
		{
			value = "herbs",
			options = {
				{ value = "herbs", label = "Herbs" }, { value = "ore", label = "Ore" },
				{ value = "leather", label = "Leather", disabled = true },
			},
		},
		{ disabled = true, value = "on", options = { { value = "on", label = "On" }, { value = "off", label = "Off" } } },
	}
	ns.Gallery.segments = {}
	for index, spec in ipairs(specs) do
		local control = UI:SegmentButton(page, spec)
		control:SetPoint("TOPLEFT", 0, -(y + 24 + (index - 1) * 38))
		ns.Gallery.segments[index] = control
	end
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

	local dimmed = UI:Modal(UIParent, {
		title = "Start the tour?",
		text = "The screen behind dims until you choose. A click outside the dialog closes it.",
		scrim = true, scrimCloses = true,
		primary = { text = "Start" },
		secondary = { text = "Later" },
	})
	ns.Gallery.scrimModal = dimmed
	local openDimmed = UI:Button(page, { text = "Open with scrim", onClick = function() dimmed:Open() end })
	openDimmed:SetPoint("LEFT", open:GetFrame(), "RIGHT", 8, 0)
end

local REAGENTS = {
	"Arcanite Bar", "Black Lotus", "Dreamfoil", "Elemental Fire", "Essence of Earth", "Felcloth", "Gromsblood",
	"Icecap", "Large Brilliant Shard", "Living Essence", "Mountain Silversage", "Plaguebloom", "Righteous Orb",
	"Runecloth", "Sungrass", "Thorium Bar", "Truesilver Bar", "Wildvine", "Winter's Bite", "Ironfoe Fragment",
}

-- A Select with more options than it shows, and a list in a bordered
-- ScrollArea.
local function Scrolling(UI, page)
	local x, y = 2 * COLUMN, 330
	Section(UI, page, "Scrolling", x, y)
	local options = {}
	for index, name in ipairs(REAGENTS) do options[index] = { value = index, label = name } end
	local select = UI:Select(page, { width = 270, options = options, value = 14, placeholder = "Reagent" })
	select:SetPoint("TOPLEFT", x, -(y + 24))
	ns.Gallery.longSelect = select

	local holder = CreateFrame("Frame", nil, page)
	holder:SetSize(270, 132)
	holder:SetPoint("TOPLEFT", x, -(y + 62))
	local box = UI:Box(holder, { fill = "background", shadow = false, halo = "outer", inset = true })
	local pad = box:GetInset() + 6
	local area = UI:ScrollArea(holder, { width = 270 - 2 * pad, height = 132 - 2 * pad })
	area:SetPoint("TOPLEFT", pad, -pad)
	local items = {}
	for index, name in ipairs(REAGENTS) do items[index] = { text = name, checked = index % 4 == 1 } end
	area:Fit(UI:List(area:GetContent(), { style = "check", width = 270 - 2 * pad - 8, items = items }))
end

local function Build(UI, page)
	TextBoxes(UI, page)
	SegmentButtons(UI, page)
	Lists(UI, page)
	Windows(UI, page)
	Scrolling(UI, page)
end

ns.Gallery:AddPage("windows", "Windows", Build)

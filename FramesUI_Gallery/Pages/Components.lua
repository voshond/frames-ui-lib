local _, ns = ...

-- Every component of milestone 1 in every state. States are forced with
-- SetState so the page shows them all at once; the live ones react to the
-- mouse as usual.
local STATES = { "normal", "hover", "pressed", "selected", "disabled" }
local VARIANTS = { "primary", "secondary", "tertiary" }
local ICONS = {
	{ "Interface\\Icons\\INV_Misc_QuestionMark", { 0.62, 0.62, 0.62, 1 } },
	{ "Interface\\Icons\\INV_Misc_Coin_01", { 1, 1, 1, 1 } },
	{ "Interface\\Icons\\INV_Misc_Herb_01", { 0.12, 1, 0, 1 } },
	{ "Interface\\Icons\\INV_Sword_04", { 0, 0.44, 0.87, 1 } },
	{ "Interface\\Icons\\INV_Misc_Gem_01", { 0.64, 0.21, 0.93, 1 } },
	{ "Interface\\Icons\\INV_Ore_Copper_01", { 1, 0.5, 0, 1 } },
}

local function Force(widget, state)
	if state == "disabled" then
		widget:SetEnabled(false)
	elseif state ~= "normal" then
		widget:SetState(state, true)
	end
end

local function Section(UI, parent, text, x, y)
	local heading = UI:Heading(parent, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT", x, -y)
	return heading
end

local function Typography(UI, page)
	Section(UI, page, "Typography", 0, 0)
	local y = 22
	for _, spec in ipairs({
		{ "Title", "title" }, { "Heading 1", "h1" }, { "Heading 2", "h2" }, { "Heading 3", "h3" },
		{ "Body text", "body" }, { "Muted text", "muted" }, { "Label", "label" }, { "Small print", "small" },
	}) do
		local text = UI:Text(page, { text = spec[1], style = spec[2] })
		text:SetPoint("TOPLEFT", 0, -y)
		local _, size = UI:Font(spec[2])
		y = y + size + 8
	end
	local paragraph = UI:Paragraph(page, {
		width = 220,
		text = "A paragraph wraps at its width and keeps a little line spacing, for help text under a setting.",
	})
	paragraph:SetPoint("TOPLEFT", 0, -(y + 4))
end

local function Buttons(UI, page, x)
	Section(UI, page, "Buttons", x, 0)
	for column, state in ipairs(STATES) do
		local label = UI:Text(page, { text = state, style = "small" })
		label:SetPoint("TOPLEFT", x + 74 + (column - 1) * 96, -24)
	end
	for row, variant in ipairs(VARIANTS) do
		local y = 40 + (row - 1) * 38
		local label = UI:Text(page, { text = variant, style = "small" })
		label:SetPoint("TOPLEFT", x, -(y + 9))
		for column, state in ipairs(STATES) do
			local button = UI:Button(page, { text = "Button", variant = variant, width = 86 })
			button:SetPoint("TOPLEFT", x + 74 + (column - 1) * 96, -y)
			Force(button, state)
		end
	end

	local y = 40 + #VARIANTS * 38 + 6
	local sizes = UI:Text(page, { text = "sizes", style = "small" })
	sizes:SetPoint("TOPLEFT", x, -(y + 9))
	local previous
	for _, size in ipairs({ "sm", "md", "lg" }) do
		local button = UI:Button(page, { text = "Size " .. size, size = size })
		if previous then
			button:SetPoint("LEFT", previous:GetFrame(), "RIGHT", 10, 0)
		else
			button:SetPoint("TOPLEFT", x + 74, -y)
		end
		previous = button
	end
	local withIcon = UI:Button(page, { text = "With icon", icon = "Interface\\Icons\\INV_Misc_Coin_01", variant = "primary" })
	withIcon:SetPoint("LEFT", previous:GetFrame(), "RIGHT", 10, 0)

	y = y + 44
	local iconLabel = UI:Text(page, { text = "icon", style = "small" })
	iconLabel:SetPoint("TOPLEFT", x, -(y + 9))
	for column, state in ipairs(STATES) do
		local button = UI:IconButton(page, { icon = "Interface\\Icons\\INV_Misc_Gear_01", tooltip = "Settings" })
		button:SetPoint("TOPLEFT", x + 74 + (column - 1) * 40, -y)
		Force(button, state)
	end

	y = y + 40
	local bareLabel = UI:Text(page, { text = "icon only", style = "small" })
	bareLabel:SetPoint("TOPLEFT", x, -(y + 9))
	for column, state in ipairs(STATES) do
		local button = UI:IconButton(page, { symbol = "settings", finish = "plain", tooltip = "Settings", variant = "icon" })
		button:SetPoint("TOPLEFT", x + 74 + (column - 1) * 40, -y)
		Force(button, state)
	end
	local item = UI:IconButton(page, { icon = "Interface\\Icons\\INV_Misc_Gear_01", tooltip = "Settings", variant = "icon" })
	item:SetPoint("TOPLEFT", x + 74 + #STATES * 40 + 12, -y)
	return y + 40
end

local function Checkboxes(UI, page, x, y)
	Section(UI, page, "Checkboxes", x, y)
	local specs = {
		{ "Unchecked" }, { "Checked", true }, { "Hover", false, "hover" },
		{ "Checked, hover", true, "hover" }, { "Disabled", false, "disabled" }, { "Disabled, checked", true, "disabled" },
	}
	for index, spec in ipairs(specs) do
		local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
		local checkbox = UI:Checkbox(page, { label = spec[1], checked = spec[2] })
		checkbox:SetPoint("TOPLEFT", x + column * 170, -(y + 24 + row * 32))
		if spec[3] then Force(checkbox, spec[3]) end
	end
	return y + 24 + 2 * 32
end

-- The second row draws the same icons with overlay = false: they should look
-- the same. The third draws compact ones.
local function Icons(UI, page, x, y)
	Section(UI, page, "Icons", x, y)
	for row, overlay in ipairs({ true, false }) do
		local top = y + 24 + (row - 1) * 48
		for index, spec in ipairs(ICONS) do
			local icon = UI:Icon(page, {
				texture = spec[1], borderColor = spec[2], count = index == 2 and 20 or nil, highlight = true,
				overlay = overlay,
			})
			icon:SetPoint("TOPLEFT", x + (index - 1) * 44, -top)
			if index == 3 then icon:SetState("hover", true) end
			if index == 5 then icon:SetGlow(true, spec[2]) end
		end
		local chamfered = UI:Icon(page, { texture = ICONS[4][1], corners = "chamfer", size = 44, overlay = overlay })
		chamfered:SetPoint("TOPLEFT", x + #ICONS * 44 + 16, -(top - 4))
		local disabled = UI:Icon(page, { texture = ICONS[5][1], disabled = true, overlay = overlay })
		disabled:SetPoint("TOPLEFT", x + #ICONS * 44 + 76, -top)
	end
	-- Compact icons, as list rows show them: 16 and 18 units, and one over
	-- two cells, which adds the edges.
	local top = y + 24 + 2 * 48
	local borderSize = UI:BorderSize(page)
	for index, spec in ipairs(ICONS) do
		for column, size in ipairs({ 16, 18 }) do
			local icon = UI:Icon(page, {
				compact = true, size = size, borderSize = borderSize, texture = spec[1], borderColor = spec[2],
				count = index == 2 and column == 2 and 5 or nil,
			})
			icon:SetPoint("TOPLEFT", x + (index - 1) * 44 + (column - 1) * 20, -(top + 10))
		end
	end
	local big = UI:Icon(page, { compact = true, size = 44, borderSize = borderSize, texture = ICONS[4][1] })
	big:SetPoint("TOPLEFT", x + #ICONS * 44 + 16, -(top - 4))
	local disabled = UI:Icon(page, { compact = true, size = 18, borderSize = borderSize, texture = ICONS[5][1], disabled = true })
	disabled:SetPoint("TOPLEFT", x + #ICONS * 44 + 76, -(top + 10))
	return y + 24 + 3 * 48
end

local function Dividers(UI, page, x, y)
	Section(UI, page, "Dividers", x, y)
	local width = 300
	for index, ends in ipairs({ "fade", "cap" }) do
		local label = UI:Text(page, { text = ends, style = "small" })
		label:SetPoint("TOPLEFT", x, -(y + 24 + (index - 1) * 26))
		local divider = UI:Divider(page, { ends = ends })
		divider:SetPoint("TOPLEFT", x + 40, -(y + 22 + (index - 1) * 26))
		divider:SetWidth(width)
	end
	local vertical = UI:Divider(page, { orientation = "vertical", ends = "fade" })
	vertical:SetPoint("TOPLEFT", x + width + 70, -(y + 16))
	vertical:SetHeight(60)
end

local QUALITIES = {
	{ value = "common", label = "Common" }, { value = "uncommon", label = "Uncommon" },
	{ value = "rare", label = "Rare" }, { value = "epic", label = "Epic" },
}
local SLOTS = {
	{ value = "head", label = "Head", icon = "Interface\\Icons\\INV_Helmet_03" },
	{ value = "chest", label = "Chest", icon = "Interface\\Icons\\INV_Chest_Chain" },
	{ value = "weapon", label = "Weapon", icon = "Interface\\Icons\\INV_Sword_04" },
	{ value = "trinket", label = "Trinket", icon = "Interface\\Icons\\INV_Misc_Gem_01", disabled = true },
}

-- Fields in the left column: a search box, inputs, and both kinds of Select.
local function Fields(UI, page, y)
	Section(UI, page, "Fields", 0, y)
	local width = 220
	local search = UI:SearchBox(page, { width = width })
	search:SetPoint("TOPLEFT", 0, -(y + 24))
	local filled = UI:SearchBox(page, { width = width, text = "Arcanite" })
	filled:SetPoint("TOPLEFT", 0, -(y + 58))
	local input = UI:Input(page, { width = width, placeholder = "Character name" })
	input:SetPoint("TOPLEFT", 0, -(y + 92))
	local focused = UI:Input(page, { width = 106, text = "Focused" })
	focused:SetPoint("TOPLEFT", 0, -(y + 126))
	focused:SetState("focused", true)
	local disabled = UI:Input(page, { width = 106, text = "Disabled", disabled = true })
	disabled:SetPoint("TOPLEFT", 114, -(y + 126))
	local single = UI:Select(page, { width = 106, options = QUALITIES, value = "rare" })
	single:SetPoint("TOPLEFT", 0, -(y + 160))
	local multiple = UI:Select(page, {
		width = 106, options = SLOTS, multiple = true, values = { head = true }, placeholder = "Slots",
	})
	multiple:SetPoint("TOPLEFT", 114, -(y + 160))
	return single, multiple
end

local function Build(UI, page)
	Typography(UI, page)
	ns.Gallery.selects = { Fields(UI, page, 270) }
	local x = 250
	local y = Buttons(UI, page, x)
	y = Checkboxes(UI, page, x, y + 6)
	y = Icons(UI, page, x, y + 10)
	Dividers(UI, page, x, y + 10)
end

ns.Gallery:AddPage("components", "Components", Build)

local ITEMS = {
	{ id = 2770, name = "Copper Ore", icon = ICONS[6][1] },
	{ id = 2840, name = "Copper Bar", icon = 133216 },
	{ id = 14047, name = "Runecloth", icon = 132903 },
}

local function FieldsPage(UI, page)
	Section(UI, page, "Item search", 0, 0)
	local selected = UI:ItemSearch(page, { width = 270, items = ITEMS, item = ITEMS[1] })
	selected:SetPoint("TOPLEFT", 0, -32)
	local search = UI:ItemSearch(page, { width = 270, items = ITEMS })
	search:SetPoint("TOPLEFT", 0, -74)
	ns.Gallery.itemSearch = search
	Section(UI, page, "Units", 310, 0)
	for i, unit in ipairs({ "gold", "silver", "copper", "seconds" }) do
		local field = UI:Input(page, { width = 160, unit = unit, numeric = true, placeholder = "0" })
		field:SetPoint("TOPLEFT", 310, -32 - (i - 1) * 42)
	end
	Section(UI, page, "Switch sizes", 510, 0)
	for i, size in ipairs({ "sm", "md", "lg", "xl" }) do
		local toggle = UI:Toggle(page, { size = size, label = size, value = i % 2 == 0 })
		toggle:SetPoint("TOPLEFT", 510, -32 - (i - 1) * 42)
	end
end

ns.Gallery:AddPage("fields", "Fields", FieldsPage)

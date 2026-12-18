local _, ns = ...

--[[
A settings window's parts: a NavList sidebar of categories, sliders,
colour swatches and toggles. Some states are forced with SetState so the page shows
them all at once.
]]
local NAV_WIDTH, NAV_HEIGHT, COLUMN = 200, 470, 240

local CATEGORIES = {
	{ "Frames", { "Player", "Target", "Target of target", "Focus", "Pet", "Party", "Raid", "Boss", "Arena" } },
	{ "Bars", { "Health", "Power", "Cast bar", "Class power", "Experience" } },
	{ "Text", { "Name", "Level", "Health text", "Power text" } },
	{ "Auras", { "Buffs", "Debuffs", "Filters", "Highlights" } },
	{ "Profiles", { "Current", "Import", "Export" } },
}

local function Section(UI, parent, text, x, y)
	local heading = UI:Heading(parent, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT", x, -y)
	return heading
end

-- Headers with their entries; every third entry has a second level.
local function NavItems()
	local items = {}
	for _, category in ipairs(CATEGORIES) do
		local name, entries = category[1], category[2]
		items[#items + 1] = { id = name, text = name, header = true }
		for index, entry in ipairs(entries) do
			-- Party starts collapsed, so both chevrons show.
			items[#items + 1] = { id = name .. "/" .. entry, text = entry, collapsed = entry == "Party" or nil }
			if index % 3 == 0 then
				items[#items + 1] = { id = name .. "/" .. entry .. "/text", text = "Text", depth = 1 }
				items[#items + 1] = { id = name .. "/" .. entry .. "/icon", text = "Icon", depth = 1 }
			end
		end
	end
	return items
end

-- The sidebar in a bordered frame, and a heading that names the choice.
local function Sidebar(UI, page)
	local title = UI:Heading(page, { text = "Player", level = 2 })
	title:SetPoint("TOPLEFT", NAV_WIDTH + 24, 0)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetSize(NAV_WIDTH, NAV_HEIGHT)
	holder:SetPoint("TOPLEFT")
	-- As in unit-frames' Workbench: the list inset by the box's own inset,
	-- so its headers reach under the box's chamfered corners.
	local box = UI:Box(holder, { fill = "background", shadow = "inner" })
	local pad = box:GetInset()
	local nav = UI:NavList(holder, {
		items = NavItems(), value = "Frames/Player", width = NAV_WIDTH - 2 * pad, height = NAV_HEIGHT - 2 * pad,
		onSelect = function(_, _, item) title:SetText(item.text) end,
	})
	nav:SetPoint("TOPLEFT", pad, -pad)
	ns.Gallery.settingsNav = nav
end

local function Sliders(UI, page, x)
	Section(UI, page, "Sliders", x, 36)
	local specs = {
		{ label = "Scale", description = "The size of every frame.", min = 0.5, max = 2, step = 0.05, value = 1, tooltip = "Scale" },
		{ label = "Opacity", min = 0, max = 100, step = 5, value = 80, format = "%d%%" },
		{ label = "Width (hover)", min = 60, max = 400, step = 1, value = 220, state = "hover" },
		{ label = "Height (dragged)", min = 10, max = 80, step = 1, value = 64, state = "pressed" },
		{ label = "Spacing (disabled)", min = 0, max = 20, step = 1, value = 4, state = "disabled" },
	}
	ns.Gallery.sliders = {}
	local y = 60
	for index, spec in ipairs(specs) do
		spec.width = 220
		local slider = UI:Slider(page, spec)
		slider:SetPoint("TOPLEFT", x, -y)
		if spec.state == "disabled" then
			slider:SetEnabled(false)
		elseif spec.state then
			slider:SetState(spec.state, true)
		end
		ns.Gallery.sliders[index] = slider
		y = y + slider:GetHeight() + 14
	end
end

local function Swatches(UI, page, x)
	Section(UI, page, "Colour swatches", x, 36)
	local specs = {
		{ label = "Health", description = "The bar's fill.", color = { 0.1, 0.8, 0.2, 1 } },
		{ label = "Background", color = { 0, 0, 0, 0.5 } },
		{ label = "Border (picking)", color = { 1, 0.82, 0, 1 }, state = "focused" },
		{ label = "Absorb (hover)", color = { 0.4, 0.8, 1, 0.6 }, state = "hover" },
		{ label = "Name, no alpha", color = { 1, 1, 1, 1 }, hasAlpha = false },
		{ label = "Threat (disabled)", color = { 1, 0.2, 0.2, 1 }, state = "disabled" },
	}
	ns.Gallery.swatches = {}
	local y = 60
	for index, spec in ipairs(specs) do
		spec.width = 200
		local swatch = UI:ColorSwatch(page, spec)
		swatch:SetPoint("TOPLEFT", x, -y)
		y = y + swatch:GetHeight() + 10
		if spec.state == "disabled" then
			swatch:SetEnabled(false)
		elseif spec.state then
			swatch:SetState(spec.state, true)
		end
		ns.Gallery.swatches[index] = swatch
	end
	return y
end

local function Toggles(UI, page, x, y)
	Section(UI, page, "Toggles", x, y)
	local specs = {
		{ label = "Show glow", description = "A soft light around the frame.", value = true },
		{ label = "Hide in combat", value = false, error = "Combat hides the whole frame." },
		{ label = "Hover", value = true, state = "hover" },
		{ label = "Locked (disabled)", value = true, state = "disabled" },
		{ label = "Off (disabled)", value = false, state = "disabled" },
	}
	ns.Gallery.toggles = {}
	y = y + 24
	for index, spec in ipairs(specs) do
		spec.width = 200
		local toggle = UI:Toggle(page, spec)
		toggle:SetPoint("TOPLEFT", x, -y)
		y = y + toggle:GetHeight() + 8
		if spec.state == "disabled" then
			toggle:SetEnabled(false)
		elseif spec.state then
			toggle:SetState(spec.state, true)
		end
		ns.Gallery.toggles[index] = toggle
	end
end

-- Fields with a label above and a description under them, and a row
-- control with its description under the label, stacked by height.
local function Fields(UI, page, x)
	Section(UI, page, "Form fields", x, 36)
	local width = 180
	local fields = {
		UI:Input(page, { width = width, label = "Profile name", description = "Shown in the profile list.", placeholder = "Default" }),
		UI:Select(page, {
			width = width, label = "Anchor", description = "Where the frame grows from.", value = "top",
			options = { { value = "top", label = "Top" }, { value = "bottom", label = "Bottom" } },
		}),
		UI:Checkbox(page, { label = "Lock frames", description = "They can't be dragged while locked.", width = width, checked = true }),
		UI:SearchBox(page, {
			width = width, label = "Find a setting", text = "glow", scope = "frames",
			scopes = { { value = "all", label = "All" }, { value = "frames", label = "Frames" }, { value = "auras", label = "Auras" } },
		}),
	}
	local y = 60
	for _, field in ipairs(fields) do
		field:SetPoint("TOPLEFT", x, -y)
		y = y + field:GetHeight() + 14
	end
	ns.Gallery.fields = fields
	ns.Gallery.scopedSearch = fields[#fields]
	return y
end

-- Game media, checked against wow-ui-source's forever branch.
local FONTS = {
	{ value = "friz", label = "Friz Quadrata", font = "Fonts\\FRIZQT__.TTF" },
	{ value = "morpheus", label = "Morpheus", font = "Fonts\\MORPHEUS.TTF" },
	{ value = "arialn", label = "Arial Narrow", font = "Fonts\\ARIALN.TTF" },
	{ value = "roboto", label = "Roboto Condensed" },
}
local TEXTURES = {
	{ value = "blizzard", label = "Blizzard", texture = "Interface\\TargetingFrame\\UI-StatusBar" },
	{ value = "skills", label = "Skills bar", texture = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar", textureColor = { 0.2, 0.6, 0.25, 1 } },
	{ value = "dialog", label = "Dialog background", texture = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark" },
	{ value = "rock", label = "Rock", texture = "Interface\\FrameGeneral\\UI-Background-Rock" },
}

-- Selects that preview what they pick: fonts and statusbar or background art.
local function Media(UI, page, x, y)
	local fonts = UI:Select(page, { width = 180, label = "Font", options = FONTS, value = "morpheus" })
	fonts:SetPoint("TOPLEFT", x, -y)
	local textures = UI:Select(page, { width = 180, label = "Bar texture", options = TEXTURES, value = "blizzard" })
	textures:SetPoint("TOPLEFT", x, -(y + fonts:GetHeight() + 14))
	ns.Gallery.mediaSelects = { fonts, textures }
	return y + fonts:GetHeight() + 14 + textures:GetHeight() + 14
end

-- A field's error, in place of its description, and a disabled field.
local function States(UI, page, x, y, disabledX, disabledY)
	Section(UI, page, "States", x, y)
	local invalid = UI:Input(page, {
		width = 220, label = "Frame name", text = "x", description = "2 to 12 letters.",
		error = "Names are 2 to 12 letters.",
	})
	invalid:SetPoint("TOPLEFT", x, -(y + 24))
	local disabled = UI:Input(page, {
		width = 180, label = "Profile file", description = "Set by your account.", text = "Default", disabled = true,
	})
	disabled:SetPoint("TOPLEFT", disabledX, -disabledY)
	ns.Gallery.states = { invalid, disabled }
end

local function Build(UI, page)
	Sidebar(UI, page)
	Sliders(UI, page, NAV_WIDTH + 24)
	local swatches = Swatches(UI, page, NAV_WIDTH + 24 + COLUMN + 20)
	Toggles(UI, page, NAV_WIDTH + 24 + COLUMN + 20, swatches + 10)
	local fields = Fields(UI, page, NAV_WIDTH + 24 + 2 * COLUMN + 10)
	local media = Media(UI, page, NAV_WIDTH + 24 + 2 * COLUMN + 10, fields)
	States(UI, page, NAV_WIDTH + 24, 420, NAV_WIDTH + 24 + 2 * COLUMN + 10, media)
end

ns.Gallery:AddPage("settings", "Settings", Build)

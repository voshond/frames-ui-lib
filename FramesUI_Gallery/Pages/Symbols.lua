local _, ns = ...

-- The baked symbols of Art/Symbols.tga (scripts/bake-symbols.lua), beside
-- Blizzard's own yellow glyphs at game size.
local FUI = LibStub("FramesUI-1.0")

local SMALL, LARGE = 20, 40
local TILE, ROW, COLUMNS = 104, 78, 8

-- Blizzard's glyph and the symbol baked for the same job.
local PAIRS = {
	{ "common-dropdown-icon-back", "chevron_left" },
	{ "common-dropdown-icon-next", "chevron_right" },
	{ "common-button-list-plus", "add" },
	{ "common-dropdown-icon-checkmark-yellow", "check" },
	{ "common-icon-yellowx", "close" },
}

local function Symbol(UI, parent, name, size, finish)
	local opts = { symbol = name, size = size, border = false, finish = finish }
	if finish == "plain" then opts.color = "text" end
	return UI:Icon(parent, opts)
end

local function Compare(UI, page, top)
	local heading = UI:Heading(page, { text = "Blizzard, then baked, at game size", level = 3 })
	heading:SetPoint("TOPLEFT", 0, -top)
	for index, pair in ipairs(PAIRS) do
		local x = (index - 1) * TILE
		local blizzard = page:CreateTexture(nil, "ARTWORK")
		local info = C_Texture.GetAtlasInfo(pair[1])
		blizzard:SetAtlas(pair[1])
		blizzard:SetSize(info.width, info.height)
		blizzard:SetPoint("CENTER", page, "TOPLEFT", x + 20, -top - 40)
		local baked = Symbol(UI, page, pair[2], SMALL)
		baked:SetPoint("CENTER", page, "TOPLEFT", x + 52, -top - 40)
	end
end

local function Build(UI, page)
	local heading = UI:Heading(page, { text = "Symbols", level = 1 })
	heading:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Paragraph(page, {
		width = 820,
		text = "Material Symbols Rounded 700, baked by scripts/bake-symbols.lua. Each tile: gold at 20 and 40 "
			.. "pixels, then plain in the text colour.",
	})
	intro:SetPoint("TOPLEFT", heading:GetFrame(), "BOTTOMLEFT", 0, -6)

	Compare(UI, page, 64)

	local top = 140
	for index, name in ipairs(FUI.Atlas.symbols.order) do
		local x = ((index - 1) % COLUMNS) * TILE
		local y = top + math.floor((index - 1) / COLUMNS) * ROW
		local middle = -y - LARGE / 2
		Symbol(UI, page, name, SMALL):SetPoint("CENTER", page, "TOPLEFT", x + 14, middle)
		Symbol(UI, page, name, LARGE):SetPoint("CENTER", page, "TOPLEFT", x + 50, middle)
		Symbol(UI, page, name, SMALL, "plain"):SetPoint("CENTER", page, "TOPLEFT", x + 86, middle)
		local label = UI:Text(page, { text = name, style = "small", justify = "CENTER", width = TILE })
		label:SetPoint("TOP", page, "TOPLEFT", x + 50, -y - LARGE - 4)
	end
end

ns.Gallery:AddPage("symbols", "Symbols", Build)

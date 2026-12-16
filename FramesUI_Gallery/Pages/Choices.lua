local _, ns = ...

--[[
ChoiceGroups as UNIT-43's first setup uses them: six preset cards in three
columns, each with a preview the page draws itself, and rows of buttons
that wrap. Under them, one card per state.
]]
local PRESETS = {
	{ value = "classic", title = "Classic", description = "One column of wide bars.", badges = { "Default" }, columns = 1, rows = 3 },
	{ value = "wide", title = "Wide", description = "Two columns for a party.", columns = 2, rows = 3 },
	{ value = "square", title = "Square", description = "Small squares for healers.", badges = { "New" }, columns = 3, rows = 3 },
	{ value = "micro", title = "Micro", description = "A whole raid at a glance.", badges = { "New" }, columns = 5, rows = 4 },
	{ value = "compact", title = "Compact", description = "Four frames, nothing else.", columns = 2, rows = 2 },
	{
		value = "raid40", title = "Raid 40", description = "Needs a bigger screen.", badges = { { text = "Soon", color = "accentMuted" } },
		columns = 8, rows = 5, disabled = true,
	},
}

local ELEMENTS = {
	"Health", "Power", "Name", "Level", "Auras", "Cast bar", "Portrait", "Threat", "Role icon", "Raid marker", "Range fade",
}

local GROWTH = { { value = "up", label = "Up" }, { value = "down", label = "Down" }, { value = "left", label = "Left" }, { value = "right", label = "Right" } }

local TILE_GAP = 3

-- The preview: a grid of frame tiles, each a dark backing and a health bar.
-- The consumer owns it: drawn in onBind, hidden in onUnbind.
local function LayoutPreview(UI, content)
	local preset = content.preset
	local tiles = content.tiles
	for _, tile in ipairs(tiles) do
		tile.back:Hide()
		tile.bar:Hide()
	end
	if not preset then return end
	local width, height = content:GetWidth(), content:GetHeight()
	local tileWidth = (width - (preset.columns - 1) * TILE_GAP) / preset.columns
	local tileHeight = (height - (preset.rows - 1) * TILE_GAP) / preset.rows
	for index = 1, preset.columns * preset.rows do
		local tile = tiles[index]
		if not tile then
			tile = { back = content:CreateTexture(nil, "ARTWORK"), bar = content:CreateTexture(nil, "OVERLAY") }
			tile.back:SetColorTexture(1, 1, 1, 1)
			tile.bar:SetColorTexture(1, 1, 1, 1)
			tiles[index] = tile
		end
		local column, row = (index - 1) % preset.columns, math.floor((index - 1) / preset.columns)
		local x, y = column * (tileWidth + TILE_GAP), row * (tileHeight + TILE_GAP)
		-- Health from 40 to 100 percent, the same on every draw.
		local health = 0.4 + 0.6 * (((index * 37) % 10) / 9)
		tile.back:ClearAllPoints()
		tile.back:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
		tile.back:SetSize(tileWidth, tileHeight)
		tile.back:SetVertexColor(UI:ColorRGBA("sunken"))
		tile.bar:ClearAllPoints()
		tile.bar:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
		tile.bar:SetSize(tileWidth * health, tileHeight)
		tile.bar:SetVertexColor(UI:ColorRGBA("success"))
		tile.back:Show()
		tile.bar:Show()
	end
end

local function BindPreview(UI, card, preset)
	local content = card:GetContent()
	if not content.tiles then
		content.tiles = {}
		content:HookScript("OnSizeChanged", function() LayoutPreview(UI, content) end)
	end
	content.preset = preset
	LayoutPreview(UI, content)
end

local function UnbindPreview(UI, card)
	local content = card:GetContent()
	content.preset = nil
	LayoutPreview(UI, content)
end

local function Section(UI, parent, text, x, y)
	local heading = UI:Heading(parent, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT", x, -y)
	return heading
end

local function Presets(UI, page)
	Section(UI, page, "Presets: six cards in three columns", 0, 0)
	local chosen = UI:Text(page, { style = "small" })
	chosen:SetPoint("TOPLEFT", 280, -3)
	local group = UI:ChoiceGroup(page, {
		control = "card", options = PRESETS, value = "square", columns = 3, width = 600, spacing = 12,
		card = { contentHeight = 56 },
		onBind = function(_, card, preset) BindPreview(UI, card, preset) end,
		onUnbind = function(_, card) UnbindPreview(UI, card) end,
		onChange = function(_, value) chosen:SetText("Chosen: " .. value) end,
	})
	group:SetPoint("TOPLEFT", 0, -26)
	chosen:SetText("Chosen: " .. group:GetValue())
	ns.Gallery.presetGroup = group
	return group
end

-- A plain SelectionCard in every state, forced as on the Components page.
local function States(UI, page, y)
	Section(UI, page, "SelectionCard states", 0, y)
	for index, state in ipairs({ "normal", "hover", "pressed", "selected", "disabled" }) do
		local card = UI:SelectionCard(page, { title = state, width = 112, contentHeight = 0, badges = index == 4 and { "2" } or nil })
		card:SetPoint("TOPLEFT", (index - 1) * 122, -(y + 26))
		if state == "disabled" then
			card:SetEnabled(false)
		elseif state ~= "normal" then
			card:SetState(state, true)
		end
	end
end

local function Buttons(UI, page, x)
	Section(UI, page, "Buttons that wrap (multiple)", x, 0)
	local elements = {}
	for index, label in ipairs(ELEMENTS) do elements[index] = { value = label:lower(), label = label } end
	local shown = UI:ChoiceGroup(page, {
		options = elements, multiple = true, values = { health = true, name = true, auras = true },
		width = 400, spacing = 6, button = { size = "sm" },
	})
	shown:SetPoint("TOPLEFT", x, -26)
	ns.Gallery.elementGroup = shown

	local y = 26 + shown:GetHeight() + 20
	Section(UI, page, "Four columns (single)", x, y)
	local growth = UI:ChoiceGroup(page, { options = GROWTH, value = "down", columns = 4, width = 400, spacing = 6 })
	growth:SetPoint("TOPLEFT", x, -(y + 26))
end

local function Build(UI, page)
	local presets = Presets(UI, page)
	States(UI, page, 26 + presets:GetHeight() + 24)
	Buttons(UI, page, 636)
end

ns.Gallery:AddPage("choices", "Choices", Build)

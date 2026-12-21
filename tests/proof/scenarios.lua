local Helpers = require("helpers")

-- The mock's screen is 1080 pixels tall (tests/helpers.lua), so at this
-- scale one proof pixel is one screen pixel, and the border's texels land on
-- whole pixels as in the client.
local SCALE = 1080 / 768

-- A gallery page on a dark backdrop, in a theme preset.
local function Page(key, preset)
	return function()
		local ns = Helpers.LoadGallery()
		if preset then ns.Gallery:SetPreset(preset) end
		ns.Gallery:Show(key)
		return ns.Gallery.window:GetFrame()
	end
end

local function ItemMatches()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("fields")
	local search = ns.Gallery.itemSearch
	search.edit:RunScript("OnEditFocusGained")
	search:SetText("Copper")
	search.edit:RunScript("OnTextChanged", true)
	return ns.Gallery.window:GetFrame()
end

-- The Components page with the multiple-choice Select open.
local function SelectOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("components")
	local select = ns.Gallery.selects[2]
	select:Open()
	-- The list belongs to UIParent; a snapshot only draws its region's own
	-- frames, so it moves under the window for the picture.
	local window = ns.Gallery.window:GetFrame()
	select.catcher:SetParent(window)
	return window
end

-- The Windows page with its long Select open, scrolled to the chosen row.
local function LongSelectOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("windows")
	local select = ns.Gallery.longSelect
	select:Open()
	local window = ns.Gallery.window:GetFrame()
	select.catcher:SetParent(window)
	return window
end

-- The Windows page with its modal open over it.
local function ModalOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("windows")
	local modal = ns.Gallery.modal
	modal:Open()
	-- The modal belongs to UIParent; it moves over the window for the picture.
	local window = ns.Gallery.window:GetFrame()
	local frame = modal:GetFrame()
	frame:SetParent(window)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", window, "CENTER")
	frame:SetFrameLevel(window:GetFrameLevel() + 100)
	return window
end

-- The Windows page dimmed by the scrim modal's scrim, the modal over it.
local function ScrimModalOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("windows")
	local modal = ns.Gallery.scrimModal
	modal:Open()
	-- Both belong to UIParent; they move over the window for the picture.
	local window = ns.Gallery.window:GetFrame()
	modal.scrim:SetParent(window)
	modal.scrim:ClearAllPoints()
	modal.scrim:SetAllPoints(window)
	modal.scrim:SetFrameLevel(window:GetFrameLevel() + 90)
	local frame = modal:GetFrame()
	frame:SetParent(window)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", window, "CENTER")
	frame:SetFrameLevel(window:GetFrameLevel() + 100)
	return window
end

-- The Settings page with its sidebar scrolled down to a chosen row.
local function SettingsScrolled()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("settings")
	ns.Gallery.settingsNav:Select("Profiles/Export")
	return ns.Gallery.window:GetFrame()
end

-- The Settings page's sidebar mid-scroll: the Frames header pinned to the
-- top, the Bars header pushing it out.
local function SettingsPinned()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("settings")
	ns.Gallery.settingsNav.area:ScrollTo(305, true)
	return ns.Gallery.window:GetFrame()
end

-- The Settings page's sidebar alone, pinned header under the box's corner:
-- the box's lines must draw over it.
local function NavInBox()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("settings")
	ns.Gallery.settingsNav.area:ScrollTo(150, true)
	return ns.Gallery.settingsNav:GetFrame():GetParent()
end

-- The Settings page with the scoped SearchBox's list open.
local function ScopeOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("settings")
	local scope = ns.Gallery.scopedSearch.scope
	scope:Open()
	local window = ns.Gallery.window:GetFrame()
	scope.catcher:SetParent(window)
	return window
end

-- The Settings page with a media Select's list open (1: fonts, 2: textures).
local function MediaOpen(index)
	return function()
		local ns = Helpers.LoadGallery()
		ns.Gallery:Show("settings")
		local select = ns.Gallery.mediaSelects[index]
		select:Open()
		local window = ns.Gallery.window:GetFrame()
		select.catcher:SetParent(window)
		return window
	end
end

-- The Layout page with its details pane hidden.
local function LayoutHidden()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("layout")
	ns.Gallery.detailsToggle:GetFrame():RunScript("OnClick", "LeftButton")
	return ns.Gallery.window:GetFrame()
end

-- The Layout page's details pane with its tabs, the second one chosen.
local function PaneTabs()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("layout")
	ns.Gallery.paneTabs.tabs[2]:RunScript("OnClick", "LeftButton")
	return ns.Gallery.window:GetFrame()
end

-- One side tab example of the Sketch page, in a theme preset.
local function SideTab(state, preset)
	return function()
		local ns = Helpers.LoadGallery()
		if preset then ns.Gallery:SetPreset(preset) end
		ns.Gallery:Show("sketch")
		return ns.Gallery.sideTabs[state]
	end
end

local function MenuProof(menu, window)
	local base = window:GetFrameLevel() + 200
	menu.frame:SetFrameLevel(base)
	for depth, level in ipairs(menu.levels) do
		level:SetFrameLevel(base + depth * 20)
		level.box:Apply()
		for _, menuRow in ipairs(level.rows) do menuRow:SetFrameLevel(base + depth * 20 + 1) end
	end
	return window
end

-- The Quests page with a quest's menu open at the cursor, its submenu out.
local function QuestMenuOpen()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("quests")
	local log = ns.Gallery.questLog
	local item = log:GetItems()[3]
	local row = log:GetRow(item)
	Helpers.Mock.cursor.x, Helpers.Mock.cursor.y = 460, 520
	row:GetScript("OnClick")(row, "RightButton")
	local menu = ns.UI.menu
	local window = ns.Gallery.window:GetFrame()
	-- The menu belongs to UIParent; it moves under the window for the
	-- picture, above the window's frames (the proof draws no strata).
	menu.frame:SetParent(window)
	menu.levels[1]:ClearAllPoints()
	menu.levels[1]:SetPoint("TOPLEFT", window, "TOPLEFT", 560, -440)
	menu.levels[1].rows[4]:RunScript("OnEnter")
	return MenuProof(menu, window)
end

local function TableMenu(id, action, choice)
	return function()
		local ns = Helpers.LoadGallery()
		ns.Gallery:Show("tables")
		local window = ns.Gallery.window:GetFrame()
		local grid = id == "role" and ns.Gallery.roster or ns.Gallery.market
		if id == "role" then grid:SetFilter(id, { Tank = true, Healer = true }) end
		if action == "Columns" then grid:SetVisible("quantity", false) end
		grid.headers[id]:RunScript("OnClick", "RightButton")
		local menu = ns.UI.menu
		menu.frame:SetParent(window)
		for _, row in ipairs(menu.levels[1].rows) do
			if row.item.text == action then row:RunScript("OnEnter") end
		end
		if choice then
			menu.levels[2].rows[choice]:RunScript("OnClick", "LeftButton")
			-- The renderer ignores FULLSCREEN_DIALOG. Preserve relative levels
			-- while drawing the editor above the table border.
			local function Raise(frame)
				local children = { frame:GetChildren() }
				frame:SetFrameLevel(frame:GetFrameLevel() + 200)
				for _, child in ipairs(children) do Raise(child) end
			end
			Raise(grid.editor)
			return window
		end
		return MenuProof(menu, window)
	end
end

-- The Quests page with its log scrolled and a zone folded, the chain zoomed out.
local function QuestsMoved()
	local ns = Helpers.LoadGallery()
	ns.Gallery:Show("quests")
	local log = ns.Gallery.questLog
	log:SetCollapsed(log:GetItems()[1], true)
	log.area:ScrollTo(60, true)
	ns.Gallery.chain:SetZoom(0.6, true)
	return ns.Gallery.window:GetFrame()
end

local function Diamonds()
	local UI = Helpers.LoadLibrary():New("Host")
	local host = CreateFrame("Frame", nil, UIParent)
	host:SetSize(240, 104)
	host:SetPoint("CENTER")
	for row, fill in ipairs({ "surface", "text" }) do
		local background = host:CreateTexture(nil, "BACKGROUND")
		background:SetSize(240, 52)
		background:SetPoint("TOPLEFT", host, "TOPLEFT", 0, (1 - row) * 52)
		background:SetColorTexture(UI:ColorRGBA(fill))
		for column, color in ipairs({ "accent", "success", "category", "danger" }) do
			local mark = UI:Diamond(host, { color = color })
			mark:SetPoint("CENTER", background, "LEFT", column * 60 - 30, 0)
		end
	end
	return host
end

local function RowBeams()
	local FUI = Helpers.LoadLibrary()
	FUI.motion = false
	local UI = FUI:New("Beams")
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(656, 160)
	frame:SetPoint("CENTER")
	local background = frame:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(UI:ColorRGBA("background"))
	for col, edge in ipairs({ "left", "right", "top", "bottom" }) do
		for index, state in ipairs({ "Hover", "Selected", "Both" }) do
			local nav = UI:NavList(frame, {
				width = 150, height = 40, rowHeight = 40, beamEdge = edge,
				items = { { id = "old" } }, value = index > 1 and "new" or nil,
			})
			nav:SetPoint("TOPLEFT", frame, "TOPLEFT", 10 + (col - 1) * 162, -10 - (index - 1) * 50)
			nav:SetItems({ { id = "new", text = state .. " / " .. edge } })
			local row = nav.rows[1]
			if index ~= 2 then row:GetScript("OnEnter")(row) end
		end
	end
	return frame
end

local function BeamComparison()
	local FUI = Helpers.LoadLibrary()
	local UI = FUI:New("BeamComparison")
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(656, 310)
	frame:SetPoint("CENTER")
	local background = frame:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(UI:ColorRGBA("background"))
	for col, edge in ipairs({ "left", "right", "top", "bottom" }) do
		for index = 1, 6 do
			local selected = index % 3 ~= 1
			local state = ({ "Hover", "Selected", "Both" })[(index - 1) % 3 + 1]
			local style = index > 3 and "strong" or nil
			local nav = UI:NavList(frame, {
				width = 150, height = 40, rowHeight = 40, beamEdge = edge, beamStyle = style,
				items = { { id = "old" } }, value = selected and "new" or nil,
			})
			nav:SetPoint("TOPLEFT", frame, "TOPLEFT", 10 + (col - 1) * 162, -10 - (index - 1) * 50)
			nav:SetItems({ { id = "new", text = state .. " / " .. (style or "normal") } })
			local row = nav.rows[1]
			if index % 3 ~= 2 then row:GetScript("OnEnter")(row) end
		end
	end
	return frame
end

-- Rows show the inner, outer and combined glow. Columns increase opacity.
local function GlowGrid(size)
	return function()
		local UI = Helpers.LoadLibrary():New("GlowGrid", { border = { size = size } })
		local root = CreateFrame("Frame", nil, UIParent)
		root:SetSize(480, 420)
		root:SetPoint("CENTER", UIParent)
		for row, side in ipairs({ "inner", "outer", "both" }) do
			for column, opacity in ipairs({ 0.25, 0.55, 1 }) do
				local x, y = 24 + (column - 1) * 160, -16 - (row - 1) * 140
				local button = UI:Button(root, { width = 112, height = 44, text = side .. " " .. opacity })
				button:SetPoint("TOPLEFT", root, "TOPLEFT", x, y)
				button:SetGlow(true, "accent", side, opacity)
				local tab = CreateFrame("Frame", nil, root)
				tab:SetSize(112, 52)
				tab:SetPoint("TOPLEFT", root, "TOPLEFT", x, y - 64)
				local box = UI:Box(tab, {
					corners = { bl = "joinChamfer", br = "joinChamfer" }, open = { bottom = true },
				})
				box:SetGlow(true, "accent", side, opacity)
				for _, edge in ipairs({ "left", "right" }) do
					local left = edge == "left"
					local point = left and "BOTTOMLEFT" or "BOTTOMRIGHT"
					local rail = UI:Rail(tab, {
						axis = "h", ends = "none",
						from = { tab, point, left and -18 or 0, box:GetMetrics() },
						to = { tab, point, left and 0 or 18, box:GetMetrics() },
					})
					rail:SetGlow(true, "accent", side, opacity)
				end
			end
		end
		return root
	end
end

-- UnitFrame's default white wash sits above health. Use a fixture so the
-- comparison does not require the separate unit-frames addon.
local function HoverComparison(beams)
	local UI = Helpers.LoadLibrary():New("HoverProof")
	local root = CreateFrame("Frame", nil, UIParent)
	root:SetSize(beams and 860 or 660, 340)
	root:SetPoint("CENTER")
	local function Text(parent, text, x, y)
		local label = parent:CreateFontString(nil, "OVERLAY")
		label:SetFont(UI:Font("label"))
		label:SetText(text)
		label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	end
	local styles = beams and { "wash", "top", "bottom", "topBottom" } or { "wash", "edge", "wide" }
	local titles = beams and { "Current wash", "Top", "Bottom", "Top and bottom" } or { "Current wash", "Soft edge", "Wide fade" }
	for column, style in ipairs(styles) do
		local x = 65 + (column - 1) * 200
		Text(root, titles[column], x, 6)
		for row, intensity in ipairs(beams and { 0.22, 0.45, 0.65 } or { 0.2, 0.4, 0.6 }) do
			local y = 30 + (row - 1) * 103
			if column == 1 then Text(root, string.format("%.0f%%", intensity * 100), 8, y + 34) end
			local halo = style ~= "wash" and { style = style, intensity = intensity }
			if halo and beams then halo = { beamEdge = style, intensity = intensity } end
			local button = UI:Button(root, {
				width = 180, height = 34, text = "Accept", symbol = "check", hoverHalo = halo,
			})
			button:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y)
			button:GetFrame():RunScript("OnEnter")

			local unit = CreateFrame("Button", nil, root)
			unit:SetSize(180, 44)
			unit:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y - 43)
			local box = UI:Box(unit, { hoverHalo = halo, instant = true })
			box:SetGlow(true, { 1, 0.08, 0.02, 1 })
			local health = unit:CreateTexture(nil, "ARTWORK")
			health:SetPoint("TOPLEFT", box.fill, "TOPLEFT")
			health:SetPoint("BOTTOMLEFT", box.fill, "BOTTOMLEFT")
			health:SetWidth(124)
			health:SetColorTexture(0.08, 0.44, 0.32, 1)
			Text(unit, "Aethala", 12, 14)
			Text(unit, "72%", 130, 14)
			if halo then
				box:SetHoverHalo(true)
			else
				local wash = unit:CreateTexture(nil, "OVERLAY")
				wash:SetAllPoints(box.fill)
				wash:SetColorTexture(1, 1, 1, 0.12)
			end
		end
	end
	return root
end

-- Compact borders on aura-button-like frames: the icon, and a cover above it
-- that holds the border. Columns are sizes; rows are plain, glowing and
-- dispel-tinted (tint = false, coloured once), and a non-square one.
local COMPACT_SIZES = { 12, 16, 20, 24, 40 }
local function CompactBorders()
	local UI = Helpers.LoadLibrary():New("CompactBorders")
	local cell = UI:BorderSize(UIParent)
	local root = CreateFrame("Frame", nil, UIParent)
	root:SetSize(300, 240)
	root:SetPoint("CENTER")
	local background = root:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(UI:ColorRGBA("background"))
	local rows = {
		{},
		{ glow = "accent" },
		{ tint = false, color = { 0.64, 0.21, 0.93, 1 }, glow = { 0.64, 0.21, 0.93, 1 } },
	}
	local function Aura(x, y, width, height, opts)
		local button = CreateFrame("Button", nil, root)
		button:SetSize(width, height)
		button:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y)
		local inset = UI.theme.border.inset * cell / 14
		local icon = button:CreateTexture(nil, "BACKGROUND")
		icon:SetPoint("TOPLEFT", inset, -inset)
		icon:SetPoint("BOTTOMRIGHT", -inset, inset)
		icon:SetTexture(134400)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local cover = CreateFrame("Frame", nil, button)
		cover:SetAllPoints()
		cover:SetFrameLevel(button:GetFrameLevel() + 2)
		opts.anchor, opts.width, opts.height, opts.borderSize = button, width, height, cell
		UI:CompactBorder(cover, opts)
	end
	for row, base in ipairs(rows) do
		local x = 16
		for _, size in ipairs(COMPACT_SIZES) do
			local opts = {}
			for key, value in pairs(base) do opts[key] = value end
			Aura(x, 16 + (row - 1) * 60, size, size, opts)
			x = x + size + 20
		end
	end
	Aura(16, 196, 40, 24, { glow = "accent" })
	Aura(76, 196, 24, 16, {})
	return root
end

-- Glow reach steps 1x, 2x and 3x on unit-frame boxes, at one and two
-- pixels per texel; each frame is tall enough for 3x.
local function GlowReach()
	local FUI = Helpers.LoadLibrary()
	local UI = FUI:New("GlowReach")
	local root = CreateFrame("Frame", nil, UIParent)
	root:SetSize(620, 260)
	root:SetPoint("CENTER")
	local background = root:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(UI:ColorRGBA("background"))
	for row, size in ipairs({ 14, 20 }) do
		local themed = FUI:New("GlowReach" .. size, { border = { size = size } })
		for column, reach in ipairs({ 1, 2, 3 }) do
			local unit = CreateFrame("Button", nil, root)
			unit:SetSize(150, row == 1 and 56 or 110)
			unit:SetPoint("TOPLEFT", root, "TOPLEFT", 40 + (column - 1) * 200, row == 1 and -30 or -110)
			local box = themed:Box(unit, { instant = true, glowReach = reach })
			box:SetGlow(true, { 1, 0.08, 0.02, 1 })
		end
	end
	return root
end

local function HeaderHalos()
	local UI = Helpers.LoadGallery().UI
	local list = UI:VirtualList(UIParent, {
		width = 280, height = 108,
		rowTypes = { section = UI:NavHeaderRow({ height = 36, collapsible = false }) },
		items = {
			{ type = "section", text = "Redridge Mountains", haloSide = "center" },
			{ type = "section", text = "Redridge Mountains" },
			{ type = "section", text = "Redridge Mountains", haloSide = "right" },
		},
	})
	list:GetFrame():SetPoint("CENTER", UIParent, "CENTER")
	return list:GetFrame()
end

return {
	{ name = "diamonds", build = Diamonds, options = { pad = 0, scale = SCALE } },
	{ name = "beam-comparison", build = BeamComparison, options = { pad = 0, scale = SCALE } },
	{ name = "row-beams", build = RowBeams, options = { pad = 0, scale = SCALE } },
	{ name = "gallery-glow", build = Page("glow"), options = { pad = 24, scale = SCALE } },
	{ name = "rail-glow", build = GlowGrid(12), options = { pad = 8, scale = SCALE } },
	{ name = "rail-glow-large", build = GlowGrid(20), options = { pad = 8, scale = SCALE } },
	{ name = "hover-comparison", build = function() return HoverComparison(false) end, options = { pad = 12, scale = SCALE } },
	{ name = "hover-beams", build = function() return HoverComparison(true) end, options = { pad = 12, scale = SCALE } },
	{ name = "header-halos", build = HeaderHalos, options = { pad = 12, scale = 2 * SCALE } },
	{ name = "compact-borders", build = CompactBorders, options = { pad = 8, scale = 2 * SCALE } },
	{ name = "glow-reach", build = GlowReach, options = { pad = 8, scale = SCALE } },

	{ name = "gallery-select-open", build = SelectOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-pieces", build = Page("pieces"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-compare", build = Page("compare"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-components", build = Page("components", "grey"), options = { pad = 24, scale = SCALE } },
	{ name = "item-matches", build = ItemMatches, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-fields", build = Page("fields"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-choices", build = Page("choices", "grey"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-choices-gold", build = Page("choices", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-choices-bagsmith", build = Page("choices", "bagsmith"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-windows", build = Page("windows", "grey"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-windows-gold", build = Page("windows", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-long-select-open", build = LongSelectOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-modal", build = ModalOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-modal-scrim", build = ScrimModalOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-actions", build = Page("actions"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-layout", build = Page("layout"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-layout-gold", build = Page("layout", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-layout-hidden", build = LayoutHidden, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-layout-tabs", build = PaneTabs, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-sketch", build = Page("sketch"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-sketch-gold", build = Page("sketch", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-symbols", build = Page("symbols"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-symbols-gold", build = Page("symbols", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-components-gold", build = Page("components", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-components-bagsmith", build = Page("components", "bagsmith"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-windows-bagsmith", build = Page("windows", "bagsmith"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings", build = Page("settings", "grey"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-gold", build = Page("settings", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-bagsmith", build = Page("settings", "bagsmith"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-scrolled", build = SettingsScrolled, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-pinned", build = SettingsPinned, options = { pad = 24, scale = SCALE } },
	-- Four proof pixels per screen pixel, to see the corner over the header.
	{ name = "navlist-in-box", build = NavInBox, options = { pad = 12, scale = 4 * SCALE } },
	{ name = "gallery-settings-scope-open", build = ScopeOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-fonts-open", build = MediaOpen(1), options = { pad = 24, scale = SCALE } },
	{ name = "table-filters", build = TableMenu("item", "Filter"), options = { pad = 24, scale = SCALE } },
	{ name = "table-columns", build = TableMenu("item", "Columns"), options = { pad = 24, scale = SCALE } },
	{ name = "table-text", build = TableMenu("item", "Filter", 2), options = { pad = 24, scale = SCALE } },
	{ name = "table-price", build = TableMenu("price", "Filter", 2), options = { pad = 24, scale = SCALE } },
	{ name = "table-roles", build = TableMenu("role", "Filter"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-tables", build = Page("tables"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-quests", build = Page("quests"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-quests-gold", build = Page("quests", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-quests-menu-open", build = QuestMenuOpen, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-quests-moved", build = QuestsMoved, options = { pad = 24, scale = SCALE } },
	{ name = "gallery-settings-textures-open", build = MediaOpen(2), options = { pad = 24, scale = SCALE } },
	-- Four proof pixels per screen pixel, to check the join texel by texel.
	{ name = "side-tab-open", build = SideTab("open"), options = { pad = 24, scale = 4 * SCALE } },
	{ name = "side-tab-closed", build = SideTab("closed"), options = { pad = 24, scale = 4 * SCALE } },
	{ name = "side-tab-open-bagsmith", build = SideTab("open", "bagsmith"), options = { pad = 24, scale = 4 * SCALE } },
	{ name = "side-tab-closed-bagsmith", build = SideTab("closed", "bagsmith"), options = { pad = 24, scale = 4 * SCALE } },
}

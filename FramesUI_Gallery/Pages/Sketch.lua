local _, ns = ...
local FUI = LibStub("FramesUI-1.0")

--[[
The design sketch the library started from, built with its pieces: loose
rails with T junctions on the left, and a window on the right whose active
tab grows out of the header rail, a segment button sitting on that rail,
a divider with soft ends, and two buttons.
]]
local RAIL_Y = 64

-- "├" and "┴": a rail that ends on another rail in a T junction.
local function Junctions(UI, page)
	local free = CreateFrame("Frame", nil, page)
	free:SetSize(150, 12)
	free:SetPoint("TOPLEFT", 150, -40)
	UI:Rail(free, { axis = "h", from = { free, "TOPLEFT" }, to = { free, "TOPRIGHT" }, ends = "cap", shadow = "inner" })

	local branch = CreateFrame("Frame", nil, page)
	branch:SetSize(170, 170)
	branch:SetPoint("TOPLEFT", 0, -140)
	UI:Rail(branch, { axis = "v", from = { branch, "TOPLEFT" }, to = { branch, "BOTTOMLEFT" }, ends = "cap", shadow = "inner" })
	UI:Rail(branch, {
		axis = "h", from = { branch, "TOPLEFT", 0, -85 }, to = { branch, "TOPRIGHT", 0, -85 },
		ends = { "tee", "cap" }, shadow = "inner",
	})

	local stand = CreateFrame("Frame", nil, page)
	stand:SetSize(170, 170)
	stand:SetPoint("TOPLEFT", 200, -140)
	UI:Rail(stand, {
		axis = "h", from = { stand, "BOTTOMLEFT", 0, 12 }, to = { stand, "BOTTOMRIGHT", 0, 12 },
		ends = "cap", shadow = "inner",
	})
	UI:Rail(stand, {
		axis = "v", from = { stand, "TOPLEFT", 85, 0 }, to = { stand, "BOTTOMLEFT", 85, 0 },
		ends = { "cap", "tee" }, bases = { 3, 3 }, shadow = "inner",
	})
end

local function Window(UI, page)
	local size = UI:BorderSize(page)
	local window = CreateFrame("Frame", nil, page)
	window:SetSize(470, 300)
	window:SetPoint("TOPRIGHT", 0, -20)
	UI:Box(window, { fill = "panel", shadow = "outer", shine = true })

	-- The active tab: a box with an open bottom whose walls turn into the
	-- header rail. Its bottom row of pieces is the rail's row.
	local tab = CreateFrame("Frame", nil, window)
	tab:SetPoint("TOPLEFT", window, "TOPLEFT", 16, -16)
	tab:SetSize(150, RAIL_Y + size - 16)
	local tabBox = UI:Box(tab, {
		corners = { tl = "chamfer", tr = "chamfer", bl = "joinChamfer", br = "joinChamfer" },
		open = { bottom = true }, fill = "panel", shadow = "inner", shine = true,
	})
	-- Chosen: light runs inside its walls and top, down to their foot.
	tabBox:SetLight(true, "accent")
	local tabText = UI:Text(tab, { text = "Overview", style = "h3" })
	tabText:SetPoint("CENTER", tab, "CENTER", 0, size / 2 - 2)
	UI:Rail(window, {
		axis = "h", from = { window, "TOPLEFT", 0, -RAIL_Y }, to = { tab, "BOTTOMLEFT", 0, size },
		ends = { "tee", "none" }, shadow = "inner",
	})
	UI:Rail(window, {
		axis = "h", from = { tab, "BOTTOMRIGHT", 0, size }, to = { window, "TOPRIGHT", 0, -RAIL_Y },
		ends = { "none", "tee" }, shadow = "inner",
	})

	-- A segment button on the rail.
	local segments = UI:SegmentButton(window, {
		size = "lg", value = "second",
		options = { { value = "first", label = "A" }, { value = "second", label = "Second" } },
	})
	segments:SetPoint("BOTTOMLEFT", window, "TOPLEFT", 186, -RAIL_Y)

	local body = UI:Paragraph(window, {
		width = 420,
		text = "The tab's walls run into the header rail through chamfered inverted corners, the rail meets the window's "
			.. "walls in T junctions, and the divider below fades out at both ends.",
	})
	body:SetPoint("TOPLEFT", window, "TOPLEFT", 22, -(RAIL_Y + size + 16))
	local divider = UI:Divider(window, { ends = "fade" })
	divider:SetPoint("TOPLEFT", window, "TOPLEFT", 40, -168)
	divider:SetPoint("TOPRIGHT", window, "TOPRIGHT", -40, -168)
	local option = UI:Checkbox(window, { label = "Remember this choice", checked = true })
	option:SetPoint("TOPLEFT", window, "TOPLEFT", 22, -196)

	local confirm = UI:Button(window, { text = "Confirm", variant = "primary", width = 110 })
	confirm:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 16)
	local cancel = UI:Button(window, { text = "Cancel", width = 110 })
	cancel:SetPoint("RIGHT", confirm:GetFrame(), "LEFT", -10, 0)
end

-- A toast card with the close button on its corner.
local function Toast(UI, page)
	local toast = UI:Panel(page, { width = 300, height = 76, closable = true, padding = "md" })
	toast:SetPoint("BOTTOMLEFT", 0, 20)
	local card = toast:GetFrame()
	local icon = UI:Icon(card, { texture = "Interface\\Icons\\INV_Misc_GroupLooking", size = 40 })
	icon:SetPoint("LEFT", card, "LEFT", 14, 0)
	local title = UI:Text(card, { text = "Wintersong Holdings", style = "h3", color = "accentHover" })
	title:SetPoint("TOPLEFT", icon:GetFrame(), "TOPRIGHT", 12, 2)
	local name = UI:Text(card, { text = "Marcop White", style = "body", color = "accentHover" })
	name:SetPoint("TOPLEFT", title:GetFrame(), "BOTTOMLEFT", 0, -3)
	local status = UI:Text(card, { text = "has come |cff40ff40online|r.", style = "muted" })
	status:SetPoint("TOPLEFT", name:GetFrame(), "BOTTOMLEFT", 0, -3)
end

local TAB_WIDTH, TAB_HEIGHT = 22, 64
-- A side tab's shapes: joined to the drawer's right wall, or alone against
-- the screen's left edge.
local OPEN = { corners = { tl = "through", bl = "joinChamfer" }, open = { left = true } }
local CLOSED = { corners = { tl = "through", bl = "through" }, open = { left = true } }

--[[
A drawer with a side tab, as unit-frames' group tools: open, the tab stands
on the drawer's right wall, overlapping its wall column, and the wall
starts under it; closed, the tab sits alone against the screen's edge.
holder: a frame the example fills, the screen's left edge at its left.
]]
local function SideTab(UI, holder, open)
	local size = UI:BorderSize(holder)
	local screen = holder:CreateTexture(nil, "BACKGROUND")
	screen:SetAllPoints()
	screen:SetColorTexture(1, 1, 1, 1)
	ns.Gallery.Themed(function() screen:SetVertexColor(UI:ColorRGBA("background")) end)
	-- Open, the tab's first column is the drawer's wall column.
	local width = open and TAB_WIDTH + size or TAB_WIDTH
	local tab = UI:Button(holder, {
		width = width, height = TAB_HEIGHT, variant = "tab", shadow = "outer", halo = "both", inset = false,
	})
	local frame = tab:GetFrame()
	if open then
		-- The drawer above the tab: its fill covers the tab's shadow inside,
		-- and the tab's lines still draw above it on the tab's overlay.
		local layer = CreateFrame("Frame", nil, holder)
		layer:SetAllPoints()
		layer:SetFrameLevel(frame:GetFrameLevel() + 2)
		-- On whole pixels, so the drawer's top line and the tab's meet on one.
		local drawer = UI:Panel(layer, {
			width = FUI.Pixel.Snap(holder, 170), height = 132, corners = { tr = false },
			edgeStart = { right = TAB_HEIGHT },
		})
		drawer:SetPoint("TOPLEFT")
		frame:SetPoint("TOPLEFT", drawer:GetFrame(), "TOPRIGHT", -size, 0)
		tab.box:SetShape(OPEN)
		-- Chosen: light inside, whichever way the tab faces.
		tab.box:SetLight(true, "accent")
	else
		frame:SetPoint("TOPLEFT")
		tab.box:SetShape(CLOSED)
	end
	return tab
end

-- The side tab both ways, each with its caption.
local function SideTabs(UI, page)
	local examples = {}
	for index, open in ipairs({ true, false }) do
		local holder = CreateFrame("Frame", nil, page)
		holder:SetSize(open and 230 or 120, 150)
		holder:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", open and -150 or 0, 24)
		SideTab(UI, holder, open)
		local caption = UI:Text(page, { text = open and "Side tab, open" or "Side tab, closed", style = "small" })
		caption:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -4)
		examples[index] = holder
	end
	ns.Gallery.sideTabs = { open = examples[1], closed = examples[2] }
end

local function Build(UI, page)
	Toast(UI, page)
	SideTabs(UI, page)
	local heading = UI:Heading(page, { text = "The sketch", level = 1 })
	heading:SetPoint("TOPLEFT", 0, 0)
	Junctions(UI, page)
	Window(UI, page)
end

ns.Gallery:AddPage("sketch", "Sketch", Build)

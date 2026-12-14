local _, ns = ...

--[[
The design sketch the library started from, built with its pieces: loose
rails with T junctions on the left, and a window on the right whose active
tab grows out of the header rail, a segmented control sitting on that rail,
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
	UI:Box(tab, {
		corners = { tl = "chamfer", tr = "chamfer", bl = "joinChamfer", br = "joinChamfer" },
		open = { bottom = true }, fill = "panel", shadow = "inner", shine = true, joinShine = true,
	})
	local tabText = UI:Text(tab, { text = "Overview", style = "h3" })
	tabText:SetPoint("CENTER", tab, "CENTER", 0, size / 2 - 2)
	UI:Rail(window, {
		axis = "h", from = { window, "TOPLEFT", 0, -RAIL_Y }, to = { tab, "BOTTOMLEFT", 0, size },
		ends = { "tee", "none" }, shadow = "inner", shine = true,
	})
	UI:Rail(window, {
		axis = "h", from = { tab, "BOTTOMRIGHT", 0, size }, to = { window, "TOPRIGHT", 0, -RAIL_Y },
		ends = { "none", "tee" }, shadow = "inner", shine = true,
	})

	-- A segmented control on the rail: a box split by a rail with tees.
	local segments = CreateFrame("Frame", nil, window)
	segments:SetSize(150, 32)
	segments:SetPoint("BOTTOMLEFT", window, "TOPLEFT", 186, -RAIL_Y)
	UI:Box(segments, { fill = "surface", shadow = "inner", shine = true })
	UI:Rail(segments, {
		axis = "v", from = { segments, "TOPLEFT", 44, 0 }, to = { segments, "BOTTOMLEFT", 44, 0 },
		ends = "tee", bases = { 3, 12 },
	})
	local first = UI:Text(segments, { text = "A", style = "label", justify = "CENTER", width = 44 })
	first:SetPoint("LEFT", segments, "LEFT", 2, 0)
	local second = UI:Text(segments, { text = "Second", style = "label", justify = "CENTER", width = 100 })
	second:SetPoint("LEFT", segments, "LEFT", 48, 0)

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

local function Build(UI, page)
	Toast(UI, page)
	local heading = UI:Heading(page, { text = "The sketch", level = 1 })
	heading:SetPoint("TOPLEFT", 0, 0)
	Junctions(UI, page)
	Window(UI, page)
end

ns.Gallery:AddPage("sketch", "Sketch", Build)

local _, ns = ...

--[[
FramesUI boxes beside the tooltip backdrop the addons use today
(BackdropTemplate, UI-Tooltip-Border, insets 3) at edge sizes 12, 14 and
16. The FramesUI box draws the same line and halo with one grey, on whole
pixels.
]]
local SIZES = { 12, 14, 16 }
local BOX_WIDTH, BOX_HEIGHT, COLUMN, ROW = 150, 76, 186, 118

local function Backdrop(UI, parent, size)
	local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	frame:SetSize(BOX_WIDTH, BOX_HEIGHT)
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = size,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	ns.Gallery.Themed(function()
		frame:SetBackdropColor(UI:ColorRGBA("panel"))
		frame:SetBackdropBorderColor(UI:ColorRGBA("border"))
	end)
	return frame
end

local function LibBox(UI, parent, size, opts)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(BOX_WIDTH, BOX_HEIGHT)
	opts.size = size
	opts.shadow = opts.shadow or false
	UI:Box(frame, opts)
	return frame
end

local function Build(UI, page)
	local heading = UI:Heading(page, { text = "Tooltip border, side by side", level = 1 })
	heading:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Paragraph(page, {
		width = 820,
		text = "Column 1 is BackdropTemplate with UI-Tooltip-Border, as the addons draw it today. Column 2 is a "
			.. "FramesUI box of the same nominal size with the shiny top: the same line and halo, on whole "
			.. "pixels. Columns 3 and 4 add what the backdrop cannot draw.",
	})
	intro:SetPoint("TOPLEFT", heading:GetFrame(), "BOTTOMLEFT", 0, -6)

	local captions = { "BackdropTemplate", "FramesUI box", "Sharp corners", "Shiny rail, tees, shadow" }
	for index, caption in ipairs(captions) do
		local text = UI:Text(page, { text = caption, style = "h3" })
		text:SetPoint("TOPLEFT", 90 + (index - 1) * COLUMN, -72)
	end
	for row, size in ipairs(SIZES) do
		local top = -96 - (row - 1) * ROW
		local label = UI:Text(page, { text = "edgeSize " .. size, style = "label" })
		label:SetPoint("TOPLEFT", 0, top - BOX_HEIGHT / 2 + 6)
		Backdrop(UI, page, size):SetPoint("TOPLEFT", 90, top)
		LibBox(UI, page, size, { corners = "chamfer", shine = true }):SetPoint("TOPLEFT", 90 + COLUMN, top)
		LibBox(UI, page, size, { corners = "sharp", shine = true }):SetPoint("TOPLEFT", 90 + 2 * COLUMN, top)
		local headed = LibBox(UI, page, size, { corners = "chamfer", shine = true, shadow = "outer" })
		headed:SetPoint("TOPLEFT", 90 + 3 * COLUMN, top)
		UI:Rail(headed, {
			axis = "h", from = { headed, "TOPLEFT", 0, -24 }, to = { headed, "TOPRIGHT", 0, -24 },
			ends = "tee", shadow = "inner", size = size, shine = true,
		})
		UI:Rail(headed, {
			axis = "v", from = { headed, "TOPLEFT", 60, -24 }, to = { headed, "BOTTOMLEFT", 60, 0 },
			ends = { "tee", "tee" }, bases = { 3, 12 }, shadow = "inner", size = size,
		})
	end
end

ns.Gallery:AddPage("compare", "Compare", Build)

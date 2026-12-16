local _, ns = ...

--[[
A window split into panes the user resizes: characters on the left, notes
in the middle, and on the right a details pane with tabs over a log, split again.
Drag a rail to resize its neighbours; a double click puts them back.
]]
local WIDTH, HEIGHT = 860, 500

local CHARACTERS = {
	"Thrall", "Jaina", "Sylvanas", "Anduin", "Varian", "Tyrande", "Malfurion", "Cairne", "Vol'jin", "Gelbin",
}

local NOTES = "Farm Arcanite at the Burning Steppes, then sell the bars on Tuesday after the reset. "
	.. "Keep twenty for the guild bank and check the price of Thorium first. "
	.. "Post the rest in stacks of five, and cancel anything undercut by more than a silver."

local function Title(UI, pane, text)
	local heading = UI:Heading(pane, { text = text, level = 3 })
	heading:SetPoint("TOPLEFT")
	return heading
end

--[[
Tabs over the details pane: a frame out to the lines around the pane
(where a box's lines would be) takes them, and their rail tees into the
rail on the left and the window's wall on the right.
]]
local TAB_HEADER = 32

local function DetailTabs(UI, side)
	local pane = side:FindPane("info")
	local lead, trail = side:Edges()
	local host = CreateFrame("Frame", nil, pane)
	host:SetPoint("TOPLEFT", pane, "TOPLEFT", -lead, lead)
	host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", trail, -trail)
	local pages = {}
	local function Page(key)
		local frame = CreateFrame("Frame", nil, host)
		frame:SetPoint("TOPLEFT", host, "TOPLEFT", 16, -(TAB_HEADER + 16))
		frame:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -16, 16)
		pages[key] = frame
		return frame
	end
	UI:Paragraph(Page("details"), { text = "Level 60 shaman, Orgrimmar.", width = 180 }):SetPoint("TOPLEFT")
	UI:List(Page("stats"), { style = "bullet", items = { "Gold: 412", "Bags: 4 of 4" }, width = 180 }):SetPoint("TOPLEFT")
	local function Show(value)
		for key, frame in pairs(pages) do frame:SetShown(key == value) end
	end
	ns.Gallery.paneTabs = UI:Tabs(host, {
		header = TAB_HEADER, left = 12, size = "sm", value = "details",
		tabs = { { value = "details", label = "Details" }, { value = "stats", label = "Stats" } },
		onChange = function(_, value) Show(value) end,
	})
	Show("details")
end

local function Build(UI, page)
	local window = UI:Panel(page, {
		width = WIDTH, height = HEIGHT, title = "Characters", movable = true, resizable = true,
	})
	window:SetPoint("TOPLEFT")
	-- Over the window below its header: the rails meet its header rail and walls.
	local frame, header = window:GetFrame(), 32
	local split = UI:SplitPanel(frame, {
		border = false, width = WIDTH, height = HEIGHT - header,
		panes = {
			{ key = "list", size = 180, min = 120, max = 280 },
			{ key = "notes", min = 220 },
			{ key = "details", size = 240, min = 160, max = 360 },
		},
	})
	split:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -header)
	split:SetPoint("BOTTOMRIGHT")
	window.opts.onResize = function(_, width, height) split:SetSize(width, height - header) end
	ns.Gallery.split = split

	local list = split:GetPane("list")
	local heading = Title(UI, list, "Characters")
	UI:List(list, { style = "bullet", items = CHARACTERS, width = 150 })
		:SetPoint("TOPLEFT", heading:GetFrame(), "BOTTOMLEFT", 0, -8)

	local notes = split:GetPane("notes")
	Title(UI, notes, "Notes")
	UI:Paragraph(notes, { text = NOTES, width = 300 }):SetPoint("TOPLEFT", 0, -24)
	-- Hides the details pane and its rail; the notes take the room.
	local details = UI:Toggle(notes, {
		label = "Details pane", value = true,
		onChange = function(_, shown) split:SetPaneShown("details", shown) end,
	})
	details:SetPoint("TOPLEFT", 0, -120)
	ns.Gallery.detailsToggle = details

	local side = split:Split("details", {
		orientation = "vertical",
		-- The log keeps its size: the rail above it has no grip and doesn't drag.
		panes = { { key = "info", min = 80 }, { key = "log", size = 140, min = 80, fixed = true } },
	})
	DetailTabs(UI, side)
	-- The window stops shrinking where the panes reach their mins.
	split:Bound(frame)
	Title(UI, side:GetPane("log"), "Log")
	UI:List(side:GetPane("log"), { style = "number", items = { "Posted 20 bars", "Sold 4", "Cancelled 2" }, width = 180 })
		:SetPoint("TOPLEFT", 0, -24)
end

ns.Gallery:AddPage("layout", "Layout", Build)

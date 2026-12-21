local _, ns = ...

local BUTTON, ROW = 32, 96

-- A button and an open tab share the same glow strengths. The tab is as
-- tall as Tabs makes one beside a button of that height: the button's lines
-- are 5 texels less than its height apart, and the tab runs down to the
-- bottom of the rail's row.
local function Example(UI, parent, x, y, inner, outer)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	local button = UI:Button(holder, { width = 145, height = BUTTON, text = "Button", instant = true })
	button:SetPoint("TOPLEFT", 20, -3)
	button:GetFrame():EnableMouse(false)

	local tab = CreateFrame("Frame", nil, holder)
	local size, texel = UI:BorderSize(holder)
	local height = BUTTON - 5 * texel + size
	holder:SetSize(200, BUTTON + height + 14)
	tab:SetSize(145, height)
	tab:SetPoint("TOPLEFT", 20, -(BUTTON + 11))
	local box = UI:Box(tab, {
		corners = { bl = "joinChamfer", br = "joinChamfer" }, open = { bottom = true },
		fill = "panel", shine = true, instant = true,
	})
	local rails = {}
	for index, left in ipairs({ true, false }) do
		local point = left and "BOTTOMLEFT" or "BOTTOMRIGHT"
		rails[index] = UI:Rail(tab, {
			axis = "h", ends = "none", instant = true,
			from = { tab, point, left and -18 or 0, size },
			to = { tab, point, left and 0 or 18, size },
		})
	end
	local label = UI:Text(tab, { text = "Open tab", style = "small" })
	-- Centred between the top line and the rail, as Tabs places its labels.
	label:SetPoint("CENTER", tab, "CENTER", 0, (size - 7 * texel) / 2)

	local function Update(newInner, newOuter)
		inner, outer = newInner, newOuter
		button:SetGlowMix(true, "accent", inner, outer)
		box:SetGlowMix(true, "accent", inner, outer)
		for _, rail in ipairs(rails) do rail:SetGlowMix(true, "accent", inner, outer) end
	end
	-- Button states are reapplied on theme changes before this callback.
	ns.Gallery.Themed(function() Update(inner, outer) end)
	return Update
end

local function Build(UI, page)
	local title = UI:Heading(page, { text = "Rail glow", level = 1 })
	title:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Text(page, { text = "Inner and outer opacity", style = "muted" })
	intro:SetPoint("TOPLEFT", title:GetFrame(), "BOTTOMLEFT", 0, -6)
	local values = { 0, 0.25, 1 }
	for column, outer in ipairs(values) do
		local text = UI:Text(page, { text = "Outer " .. outer, style = "h3" })
		text:SetPoint("TOPLEFT", 108 + (column - 1) * 205, -70)
	end
	for row, inner in ipairs(values) do
		local text = UI:Text(page, { text = "Inner " .. inner, style = "h3" })
		text:SetPoint("TOPLEFT", 0, -105 - (row - 1) * ROW)
		for column, outer in ipairs(values) do
			Example(UI, page, 90 + (column - 1) * 205, -96 - (row - 1) * ROW, inner, outer)
		end
	end

	local heading = UI:Text(page, { text = "Custom", style = "h3" })
	heading:SetPoint("TOPLEFT", 770, -70)
	local inner, outer = 0.25, 1
	local update = Example(UI, page, 750, -210, inner, outer)
	local first = UI:Slider(page, {
		label = "Inner", min = 0, max = 1, step = 0.05, value = inner, width = 210, format = "%.2f",
		onChange = function(_, value) inner = value; update(inner, outer) end,
	})
	first:SetPoint("TOPLEFT", 770, -100)
	local second = UI:Slider(page, {
		label = "Outer", min = 0, max = 1, step = 0.05, value = outer, width = 210, format = "%.2f",
		onChange = function(_, value) outer = value; update(inner, outer) end,
	})
	second:SetPoint("TOPLEFT", 770, -155)
	ns.Gallery.glowSliders = { first, second }
end

ns.Gallery:AddPage("glow", "Glow", Build)

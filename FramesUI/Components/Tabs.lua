local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Tabs on a Panel's header rail. The chosen tab has an open bottom: its walls
turn into the header rail, so it opens into the panel. The others sit just
above the rail as closed boxes.

	local tabs = UI:Tabs(panel, {
		tabs = { { value = "items", label = "Items" }, { value = "gold", label = "Gold" } },
		value = "items",
		right = 160,                             -- from the panel's right edge, or left = 16
		onChange = function(tabs, value) end,
	})
	tabs:SetValue("gold"); tabs:GetValue()

The panel needs a header (a title or header = height). The tabs take over
its header rail: it runs from each wall to the chosen tab. Colours:
theme.tab (the chosen tab's border is the rail's).
]]
local Pixel = FUI.Pixel

local Tabs = FUI.Widget:Extend("Tabs")

local PADDING, MIN_WIDTH, GAP, TOP = 14, 56, 4, 6

function Tabs:OnCreate(panel, opts)
	assert(panel.header, "FramesUI: Tabs need a panel with a header")
	self.panel = panel
	local host = panel:GetFrame()
	local frame = CreateFrame("Frame", nil, host)
	self.frame = frame
	self.tabs = {}
	for index, spec in ipairs(opts.tabs or {}) do self.tabs[index] = self:CreateTab(spec) end
	self.value = opts.value or (opts.tabs and opts.tabs[1] and opts.tabs[1].value)
	-- The header rail in two parts, from each wall to the chosen tab.
	panel.rail:SetShown(false)
	local header = panel.headerHeight
	self.leftEnd, self.rightEnd = { host, "BOTTOMLEFT", 0, 0 }, { host, "BOTTOMRIGHT", 0, 0 }
	self.leftRail = self.context:Rail(host, {
		axis = "h", from = { host, "TOPLEFT", 0, -header }, to = self.leftEnd,
		ends = { "tee", "none" }, shadow = "inner", border = panel.opts.border,
	})
	self.rightRail = self.context:Rail(host, {
		axis = "h", from = self.rightEnd, to = { host, "TOPRIGHT", 0, -header },
		ends = { "none", "tee" }, shadow = "inner", border = panel.opts.border,
	})
end

-- A tab: a closed box while not chosen, and a box whose bottom joins the
-- rail while chosen.
function Tabs:CreateTab(spec)
	local tab = CreateFrame("Button", nil, self.frame)
	tab.spec = spec
	tab:RegisterForClicks("LeftButtonUp")
	tab.closed = self.context:Box(tab, { fill = "background", shadow = false, halo = "outer", shine = true })
	tab.open = self.context:Box(tab, {
		corners = { tl = "chamfer", tr = "chamfer", bl = "joinChamfer", br = "joinChamfer" },
		open = { bottom = true }, fill = self.panel.opts.fill or "panel", shadow = "inner", shine = true,
	})
	tab.text = tab:CreateFontString(nil, "OVERLAY")
	tab.text:SetWordWrap(false)
	tab.text:SetFont(self.context:Font("body"))
	tab.text:SetText(spec.label or tostring(spec.value))
	tab:SetScript("OnEnter", function() tab.hover = true; self:ApplyState() end)
	tab:SetScript("OnLeave", function() tab.hover = false; self:ApplyState() end)
	tab:SetScript("OnClick", function()
		if not self.state.disabled then self:Pick(spec.value) end
	end)
	return tab
end

function Tabs:OnApply(theme)
	local panel, host = self.panel, self.panel:GetFrame()
	local size, texel = FUI.Pieces.Metrics(host, theme.border.size)
	local header = panel.headerHeight
	-- From under the panel's top line to the bottom of the rail's row.
	local height = header + size - TOP
	local x = 0
	for _, tab in ipairs(self.tabs) do
		tab.text:SetFont(self.context:Font("body"))
		local width = Pixel.Snap(host, math.max(MIN_WIDTH, FUI.Widget.TextWidth(tab.text) + 2 * PADDING))
		tab:ClearAllPoints()
		tab:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, 0)
		tab.width = width
		x = x + width + GAP
	end
	self.frame:SetSize(math.max(0, x - GAP), height)
	self.frame:ClearAllPoints()
	if self.opts.right then
		self.frame:SetPoint("TOPRIGHT", host, "TOPRIGHT", -self.opts.right, -TOP)
	else
		self.frame:SetPoint("TOPLEFT", host, "TOPLEFT", self.opts.left or 16, -TOP)
	end
	self.size, self.texel, self.height = size, texel, height
	self:Layout()
end

-- Heights and boxes for the chosen tab, and the rail up to its walls.
function Tabs:Layout()
	local size, texel, height = self.size, self.texel, self.height
	-- The rail's line is its row's fourth texel; a closed tab's bottom line
	-- (its cell's thirteenth) sits three texels above it.
	local closedHeight = height - size + texel
	local chosen
	for _, tab in ipairs(self.tabs) do
		local open = tab.spec.value == self.value
		tab:SetSize(tab.width, open and height or closedHeight)
		tab.closed:SetShown(not open)
		tab.open:SetShown(open)
		tab.text:ClearAllPoints()
		-- Centred between the tab's top line and the rail's line.
		local bottom = open and size - 3 * texel or 2 * texel
		tab.text:SetPoint("CENTER", tab, "CENTER", 0, (bottom - 4 * texel) / 2)
		if open then chosen = tab end
	end
	-- Without a chosen tab the panel's own rail runs whole.
	self.panel.rail:SetShown(chosen == nil)
	if chosen then
		self.leftEnd[1], self.leftEnd[3], self.leftEnd[4] = chosen, 0, size
		self.rightEnd[1], self.rightEnd[3], self.rightEnd[4] = chosen, 0, size
	end
	self.leftRail:SetShown(chosen ~= nil)
	self.rightRail:SetShown(chosen ~= nil)
	self:ApplyState()
end

function Tabs:ApplyState()
	local styles = self.context.theme.tab
	for _, tab in ipairs(self.tabs) do
		local name = (tab.spec.value == self.value and "selected") or (tab.hover and "hover") or "normal"
		if self.state.disabled then name = "disabled" end
		local style = styles[name]
		tab.closed:SetColors(style.fill, style.border)
		tab.open:SetColors(self.panel.opts.fill or "panel", self.panel.opts.border or "border")
		tab.text:SetTextColor(self.context:ColorRGBA(style.text))
	end
end

function Tabs:Pick(value)
	local changed = value ~= self.value
	self:SetValue(value)
	if changed and self.opts.onChange then self.opts.onChange(self, value) end
end

function Tabs:GetValue()
	return self.value
end

-- Chooses a tab without calling onChange.
function Tabs:SetValue(value)
	self.value = value
	if self.height then self:Layout() end
end

function Tabs:OnRelease()
	for _, tab in ipairs(self.tabs) do
		tab.closed:Release()
		tab.open:Release()
	end
	self.leftRail:Release()
	self.rightRail:Release()
	self.panel.rail:SetShown(true)
	self.opts.onChange = nil
end

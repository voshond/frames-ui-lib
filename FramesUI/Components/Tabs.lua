local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Tabs on a Panel's header rail. The chosen tab has an open bottom: its walls
turn into the header rail, so it opens into the panel. The others stand on
the rail: their walls meet it in T junctions. Each tab fits its label.

	local tabs = UI:Tabs(panel, {
		tabs = { { value = "items", label = "Items" }, { value = "gold", label = "Gold" } },
		value = "items",
		right = 160,                             -- from the panel's right edge, or left = 16
		size = "md",                             -- as tall as a button of this size (theme.controls)
		onChange = function(tabs, value) end,
	})
	tabs:SetValue("gold"); tabs:GetValue()

The panel needs a header (a title or header = height). The tabs take over
its header rail: it runs from each wall to the chosen tab. Colours:
theme.tab (the chosen tab's border is the rail's; light inside it:
theme.tab.selected.light).

On a frame that is not a Panel (a SplitPanel pane, say), give the header's
height: the tabs draw the header rail themselves.

	local tabs = UI:Tabs(frame, {
		header = 32,                             -- the rail's cell starts this far below frame's top
		border = nil, fill = "panel",            -- as a Panel's opts.border and opts.fill
		tabs = { ... }, value = "quests", left = 12, size = "sm",
	})

frame's edges sit where a box's lines would be, as for SplitPanel
border = false: on a split pane, anchor it at TOPLEFT (-lead, lead) and
size it pane + lead + trail (SplitPanel:Edges). The walls must already be
there: the rail ends in tees on them. Without a chosen tab it runs whole
from wall to wall.
]]
local Pixel = FUI.Pixel

local Tabs = FUI.Widget:Extend("Tabs")

local PADDING, GAP = 12, 4

function Tabs:OnCreate(target, opts)
	if opts.header or not target.GetFrame then
		-- On a plain frame: no panel rail to take over.
		assert(opts.header, "FramesUI: Tabs on a frame need opts.header")
		self.host, self.header = target, opts.header
		self.fill, self.border = opts.fill or "panel", opts.border
	else
		assert(target.header, "FramesUI: Tabs need a panel with a header")
		self.host, self.header = target:GetFrame(), target.headerHeight
		self.fill, self.border = target.opts.fill or "panel", target.opts.border
		self.panelRail = target.rail
		self.panelRail:SetShown(false)
	end
	local host, header = self.host, self.header
	local frame = CreateFrame("Frame", nil, host)
	self.frame = frame
	self.tabs = {}
	for index, spec in ipairs(opts.tabs or {}) do self.tabs[index] = self:CreateTab(spec) end
	self.value = opts.value or (opts.tabs and opts.tabs[1] and opts.tabs[1].value)
	-- The header rail in two parts, from each wall to the chosen tab.
	self.leftEnd, self.rightEnd = { host, "BOTTOMLEFT", 0, 0 }, { host, "BOTTOMRIGHT", 0, 0 }
	self.leftRail = self.context:Rail(host, {
		axis = "h", from = { host, "TOPLEFT", 0, -header }, to = self.leftEnd,
		ends = { "tee", "none" }, shadow = "inner", border = self.border,
	})
	self.rightRail = self.context:Rail(host, {
		axis = "h", from = self.rightEnd, to = { host, "TOPRIGHT", 0, -header },
		ends = { "none", "tee" }, shadow = "inner", border = self.border,
	})
	-- Labels in a font loaded for the first time measure a frame late
	-- (OnApply measures them again on the next frame too).
	host:HookScript("OnShow", function()
		if not self.released then self:Apply() end
	end)
end

-- A tab: walls that stand on the rail in T junctions while not chosen,
-- and walls that turn into the rail while chosen.
function Tabs:CreateTab(spec)
	local tab = CreateFrame("Button", nil, self.frame)
	tab.spec = spec
	tab:RegisterForClicks("LeftButtonUp")
	tab.closed = self.context:Box(tab, {
		corners = { tl = "chamfer", tr = "chamfer", bl = false, br = false },
		open = { bottom = true }, fill = "background", shadow = false, halo = "outer", shine = true,
	})
	local border = self.border
	tab.tees = {
		self.context:Piece(tab, { name = "tee.h3.n", at = { tab, "BOTTOMLEFT", 0, 0 }, shadow = "inner", border = border }),
		self.context:Piece(tab, { name = "tee.h3.n", at = { tab, "BOTTOMRIGHT", 0, 0 }, shadow = "inner", border = border }),
	}
	tab.open = self.context:Box(tab, {
		corners = { tl = "chamfer", tr = "chamfer", bl = "joinChamfer", br = "joinChamfer" },
		open = { bottom = true }, fill = self.fill, shadow = "inner", shine = true,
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
	local host, header = self.host, self.header
	local size, texel = FUI.Pieces.Metrics(host, theme.border.size)
	-- From under the panel's top line to the bottom of the rail's row.
	--[[
	As tall as a button above the rail: a button's lines are its cell's
	fourth and thirteenth texels, 5 texels less than its height apart, and
	a tab runs down to the bottom of the rail's row.
	]]
	local button = theme.controls[self.opts.size or "md"]
	local height = Pixel.Snap(host, button - 5 * texel) + size
	local x, unmeasured = 0, false
	for _, tab in ipairs(self.tabs) do
		tab.text:SetFont(self.context:Font("body"))
		unmeasured = unmeasured or FUI.Widget.Unmeasured(tab.text)
		local width = Pixel.Snap(host, FUI.Widget.TextWidth(tab.text) + 2 * PADDING)
		tab:ClearAllPoints()
		tab:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, 0)
		tab.width = width
		x = x + width + GAP
	end
	self.frame:SetSize(math.max(0, x - GAP), height)
	self.frame:ClearAllPoints()
	-- Standing on the rail's row.
	local bottom = -(header + size)
	if self.opts.right then
		self.frame:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -self.opts.right, bottom)
	else
		self.frame:SetPoint("BOTTOMLEFT", host, "TOPLEFT", self.opts.left or 16, bottom)
	end
	self.size, self.texel, self.height = size, texel, height
	self:Layout()
	self:MeasureLater(unmeasured)
end

-- Heights and boxes for the chosen tab, and the rail up to its walls.
function Tabs:Layout()
	local size, texel, height = self.size, self.texel, self.height
	local chosen
	for _, tab in ipairs(self.tabs) do
		local open = tab.spec.value == self.value
		-- Every tab reaches down to the rail's row.
		tab:SetSize(tab.width, height)
		tab.closed:SetShown(not open)
		tab.open:SetShown(open)
		-- A tee's stem is its cell's fourth texel: under the left wall's line,
		-- and five texels in from the right edge for the right wall's (the
		-- cell's thirteenth).
		local left, right = tab.tees[1], tab.tees[2]
		left.opts.at[3], left.opts.at[4] = 0, size
		right.opts.at[3], right.opts.at[4] = -5 * texel, size
		for _, tee in ipairs(tab.tees) do
			tee:Apply()
			tee:SetShown(not open)
		end
		-- Centred between the tab's top line and the rail's line.
		tab.text:ClearAllPoints()
		tab.text:SetPoint("CENTER", tab, "CENTER", 0, (size - 7 * texel) / 2)
		if open then chosen = tab end
	end
	if chosen then
		self.leftEnd[1], self.leftEnd[2], self.leftEnd[3], self.leftEnd[4] = chosen, "BOTTOMLEFT", 0, size
		self.rightEnd[1], self.rightEnd[3], self.rightEnd[4] = chosen, 0, size
		self.leftRail.opts.ends[2] = "none"
	elseif not self.panelRail then
		-- Without a chosen tab the left rail runs whole, wall to wall.
		self.leftEnd[1], self.leftEnd[2], self.leftEnd[3], self.leftEnd[4] = self.host, "TOPRIGHT", 0, -self.header
		self.leftRail.opts.ends[2] = "tee"
	end
	-- Without a chosen tab a panel's own rail runs whole.
	if self.panelRail then self.panelRail:SetShown(chosen == nil) end
	self.leftRail:SetShown(chosen ~= nil or not self.panelRail)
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
		tab.open:SetColors(self.fill, self.border or "border")
		-- Light inside the chosen tab's walls and top, down to their foot.
		local light = not self.state.disabled and styles.selected.light or nil
		tab.open:SetLight(light ~= nil, light)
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
		for _, tee in ipairs(tab.tees) do tee:Release() end
	end
	self.leftRail:Release()
	self.rightRail:Release()
	if self.panelRail then self.panelRail:SetShown(true) end
	self.opts.onChange = nil
end

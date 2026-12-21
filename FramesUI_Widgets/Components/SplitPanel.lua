local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Panes side by side in a bordered box, split by rails the user drags.

	local split = UI:SplitPanel(parent, {
		orientation = "horizontal",            -- or "vertical": panes from top to bottom
		width = 600, height = 300,
		panes = {
			{ key = "nav", size = 180, min = 120, max = 300 },
			{ key = "main", min = 240 },       -- no size: takes the space left over
			{ key = "info", size = 220, min = 160 },
			-- fixed: no rail beside it drags; only SetSizes (or showing and
			-- hiding panes) changes it, as for a header the host measures.
			-- { key = "head", size = 40, fixed = true },
			-- padding: this pane's own, over the split's ({ key = "map", padding = 0 }).
		},
		padding = "md",                        -- inside each pane (spacing token or number)
		border = true,                         -- false: no box of its own (see below)
		railEnds = "tee",                      -- the rails' ends: "tee", "cap", "fade" or "none"
		onResize = function(split, sizes) end, -- { nav = 180, info = 220 } after a drag
	})
	local nav = split:GetPane("nav")           -- a frame inside the pane's padding
	local side = split:Split("info", { orientation = "vertical", panes = { ... } })
	split:SetSizes(saved)                      -- sizes from onResize, for SavedVariables
	split:Bound(window:GetFrame())             -- the window can't shrink below the panes' mins
	split:SetPaneShown("info", false)          -- hide a pane and its rail; IsPaneShown(key)

Each rail meets the box's walls in T junctions. It lights up under the
mouse and takes the accent colour while dragged, and a pill on its middle
(the baked scroll_thumb symbol) marks the grip. A drag moves the two panes beside the rail, each
within its min and max: a width in a horizontal split, a height in a
vertical one (40 by default). The pane without a size takes what the others
leave (the last pane when all have one), so resizing the box only resizes
it. A double click on a rail puts the default sizes back, on the slide
spring. Colours: theme.split.

With border = false the split draws no box, and its rails tee into lines
that are already there: anchor it where a box's lines would be. Over a
Panel, that is the panel's frame below its header (TOPLEFT at 0,
-header): the rails meet the header rail and the walls. Split(key, opts)
splits a pane that way, its rails meeting the outer split's. Where no
line is there to meet (a host frame drawn without FramesUI's border),
railEnds = "cap", "fade" or "none" ends the rails on their own.

A caller's frame goes in a pane as any content: parent it to
GetPane(key) and anchor it to all of its points (a map, with padding = 0
on that pane). For a resizable window: onResize gives the panes' sizes
after a drag (to save), SetSizes(saved) restores them, and Bound(window)
keeps the window from shrinking below the panes' mins; a ResizeGrip on
the window sizes it (call Bound after making the grip, which sets the
window's bounds of its own).

A pane with fixed = true keeps its size: the rails beside it don't drag,
show no grip, don't light up and ignore double clicks, other panes never
squeeze it, Reset leaves it, and onResize leaves it out. SetSizes sets it.

SetPaneShown(key, false) hides a pane and the rail beside it, and the panes
left share its room. While the pane without a size is hidden, the last
shown pane takes the space left over. Sizes stay as they were (GetSizes and
onResize keep every pane's), and GetMinSize and Bound count the shown panes.
]]
local Motion = FUI.Motion
local Pixel = FUI.Pixel

local SplitPanel = FUI.Widget:Extend("SplitPanel")

local MIN_PANE, HIT, GRIP_LENGTH = 40, 8, 24
-- How far above the rails' overlay the dividers sit: their grips draw over
-- the rails, however high the overlay rises over the panes' content.
local HIT_LEVELS = 2

function SplitPanel:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.horizontal = opts.orientation ~= "vertical"
	self.box = self.context:Box(frame, { fill = opts.fill or false, shadow = false })
	self.box:SetShown(opts.border ~= false)
	self.panes = {}
	self.defaults, self.sizes = {}, {}
	for index, spec in ipairs(opts.panes or {}) do
		local pane = CreateFrame("Frame", nil, frame)
		pane.content = CreateFrame("Frame", nil, pane)
		pane.spec = spec
		pane.key = spec.key or index
		self.panes[index] = pane
		if not spec.size and not self.flex then self.flex = index end
		-- A second pane without a size starts at its min.
		local size = spec.size or spec.min or MIN_PANE
		self.defaults["p" .. index], self.sizes[index] = size, size
	end
	self.flex = self.flex or #self.panes
	self.defaults["p" .. self.flex], self.sizes[self.flex] = nil, nil
	self.dividers = {}
	for index = 1, #self.panes - 1 do self.dividers[index] = self:CreateDivider(index) end
	self.write = function(values)
		for key, size in pairs(values) do self.sizes[tonumber(key:sub(2))] = size end
		self:Layout()
	end
	frame:HookScript("OnSizeChanged", function() self:Layout() end)
end

-- The rail between pane `index` and the next, and the button that drags it.
function SplitPanel:CreateDivider(index)
	local frame = self.frame
	-- On the rails' overlay, so the grip stays above its rail when the
	-- overlay rises over the panes' content.
	local divider = CreateFrame("Button", nil, FUI.Pieces.Overlay(frame))
	divider.anchor = { frame, "TOPLEFT", 0, 0 }
	divider.rail = self.context:Rail(frame, {
		axis = self.horizontal and "v" or "h",
		from = divider.anchor,
		to = self.horizontal and { frame, "BOTTOMLEFT", 0, 0 } or { frame, "TOPRIGHT", 0, 0 },
		ends = self.opts.railEnds or "tee", bases = { 3, 12 },
	})
	-- The grip: the baked scroll_thumb pill, along the rail.
	divider.grip = divider:CreateTexture(nil, "ARTWORK")
	FUI.Pieces.SetPill(divider.grip, not self.horizontal)
	divider:RegisterForClicks("LeftButtonUp")
	divider:SetScript("OnEnter", function()
		if not divider.locked then divider.hover = true; self:ApplyState() end
	end)
	divider:SetScript("OnLeave", function() divider.hover = false; self:ApplyState() end)
	divider:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" and not divider.locked then self:StartDrag(index) end
	end)
	divider:SetScript("OnMouseUp", function() self:StopDrag() end)
	divider:SetScript("OnDoubleClick", function()
		if not divider.locked then self:Reset() end
	end)
	return divider
end

function SplitPanel:OnApply(theme)
	if self.opts.width and self.opts.height then self.frame:SetSize(self.opts.width, self.opts.height) end
	self:Layout()
end

function SplitPanel:ApplyState()
	local styles = self.context.theme.split
	for index, divider in ipairs(self.dividers) do
		local token = (self.dragging == index and styles.dragging) or (divider.hover and not divider.locked and styles.hover)
			or styles.normal
		divider.rail:SetColor(token)
		local grip = divider.grip
		Motion.Color(self.context, grip, "grip", self.context:Color(token), function(r, g, b, a)
			grip:SetVertexColor(r, g, b, a)
		end)
	end
end

--[[
From the box's outer edges to inside its lines: the top and left lines are
a cell's fourth texel, the bottom and right ones its thirteenth (bases 3
and 12), so the lead is four texels and the trail two.
]]
function SplitPanel:Edges()
	local _, texel = self.box:GetMetrics()
	return 4 * texel, 2 * texel
end

-- The panes' room along the split: inside the walls, less the rails' lines.
function SplitPanel:Room()
	local _, texel = self.box:GetMetrics()
	local lead, trail = self:Edges()
	local frame = self.frame
	local length = (self.horizontal and frame:GetWidth() or frame:GetHeight()) or 0
	return length - lead - trail - math.max(0, #self:Shown() - 1) * texel
end

-- The indexes of the shown panes, in order.
function SplitPanel:Shown()
	local shown = {}
	for index, pane in ipairs(self.panes) do
		if not pane.hidden then shown[#shown + 1] = index end
	end
	return shown
end

-- The pane that takes the space left over: the one without a size, or
-- while it is hidden the last shown pane.
function SplitPanel:Flex()
	if not self.panes[self.flex].hidden then return self.flex end
	local shown = self:Shown()
	return shown[#shown]
end

function SplitPanel:SetPaneShown(key, shown)
	local pane = assert(self:FindPane(key), "FramesUI: no pane " .. tostring(key))
	shown = shown ~= false
	if pane.hidden == not shown then return end
	pane.hidden = not shown
	pane:SetShown(shown)
	self:Layout()
	self:Rebound()
end

function SplitPanel:IsPaneShown(key)
	local pane = self:FindPane(key)
	return pane ~= nil and not pane.hidden
end

-- A pane's min and max along the split. A pane split again is at least
-- as long as its inner split's min.
function SplitPanel:Bounds(index)
	local pane = self.panes[index]
	local low = pane.spec.min or MIN_PANE
	if pane.split then
		local lead, trail = self:Edges()
		local width, height = pane.split:GetMinSize()
		low = math.max(low, (self.horizontal and width or height) - lead - trail)
	end
	return low, pane.spec.max or math.huge
end

-- The smallest width and height the split takes: every pane at its min,
-- with the walls and the rails' lines.
function SplitPanel:GetMinSize()
	local _, texel = self.box:GetMetrics()
	local lead, trail = self:Edges()
	local shown = self:Shown()
	local along, across = math.max(0, #shown - 1) * texel, 0
	for _, index in ipairs(shown) do
		local pane = self.panes[index]
		along = along + (self:Bounds(index))
		if pane.split then
			local width, height = pane.split:GetMinSize()
			across = math.max(across, (self.horizontal and height or width) - lead - trail)
		end
	end
	along, across = along + lead + trail, across + lead + trail
	if self.horizontal then return along, across end
	return across, along
end

--[[
Keeps `target`, the resizable frame around the split (a Panel's frame),
from being sized smaller than the split's min plus what the target has
around the split. The target's own bounds when first bound stay the least
it takes, and max bounds stay. It follows the shown panes: hiding or
showing one bounds the target again.
]]
function SplitPanel:Bound(target)
	if self.boundTarget ~= target then
		self.boundTarget = target
		self.boundBase = { target:GetResizeBounds() }
	end
	local width, height = self:GetMinSize()
	local frame = self.frame
	width = width + (target:GetWidth() or 0) - (frame:GetWidth() or 0)
	height = height + (target:GetHeight() or 0) - (frame:GetHeight() or 0)
	local base = self.boundBase
	target:SetResizeBounds(math.max(base[1] or 0, width), math.max(base[2] or 0, height), base[3], base[4])
end

-- After a pane shows or hides: the split's min changed, up to the outer split.
function SplitPanel:Rebound()
	local split = self
	while split.outer do split = split.outer end
	if split.boundTarget then split:Bound(split.boundTarget) end
end

-- Every shown pane's length: the fixed ones as set, the flex pane the rest.
-- When the rest is under the flex pane's min, fixed panes give way, the
-- nearest first. Hidden panes have none.
function SplitPanel:Lengths()
	local room, lengths, used = self:Room(), {}, 0
	local flex = self:Flex()
	if not flex then return lengths end
	for _, index in ipairs(self:Shown()) do
		if index ~= flex then
			lengths[index] = self.sizes[index]
			used = used + lengths[index]
		end
	end
	local flexMin = self:Bounds(flex)
	local short = flexMin - (room - used)
	for distance = 1, #self.panes do
		for _, index in ipairs({ flex - distance, flex + distance }) do
			if short > 0 and lengths[index] and not self.panes[index].spec.fixed then
				local give = math.min(short, lengths[index] - (self:Bounds(index)))
				if give > 0 then
					lengths[index] = lengths[index] - give
					used, short = used - give, short - give
				end
			end
		end
	end
	lengths[flex] = math.max(0, room - used)
	return lengths
end

function SplitPanel:Layout()
	if self.released or #self.panes == 0 then return end
	local frame = self.frame
	local size, texel = self.box:GetMetrics()
	local lead, trail = self:Edges()
	local across = ((self.horizontal and frame:GetHeight() or frame:GetWidth()) or 0) - lead - trail
	local lengths = self:Lengths()
	local shown = self:Shown()
	local at = lead
	for position, index in ipairs(shown) do
		local pane = self.panes[index]
		local length = lengths[index]
		pane:ClearAllPoints()
		if self.horizontal then
			pane:SetPoint("TOPLEFT", frame, "TOPLEFT", Pixel.Snap(frame, at), -lead)
			pane:SetSize(Pixel.Snap(frame, length), across)
		else
			pane:SetPoint("TOPLEFT", frame, "TOPLEFT", lead, -Pixel.Snap(frame, at))
			pane:SetSize(across, Pixel.Snap(frame, length))
		end
		if pane.split then
			-- Out to the lines around the pane, where its own box's lines would be.
			pane.split:SetSize(pane:GetWidth() + lead + trail, pane:GetHeight() + lead + trail)
		end
		local padding = self.context:Spacing(pane.spec.padding or self.opts.padding or "md")
		pane.content:ClearAllPoints()
		pane.content:SetPoint("TOPLEFT", pane, "TOPLEFT", padding, -padding)
		pane.content:SetSize(math.max(0, pane:GetWidth() - 2 * padding), math.max(0, pane:GetHeight() - 2 * padding))
		at = at + length
		-- Rail `position` parts this pane from the next shown one.
		local divider = shown[position + 1] and self.dividers[position]
		if divider then
			divider.a, divider.b = index, shown[position + 1]
			-- Beside a fixed pane the rail stays put: no mouse, no grip.
			divider.locked = self.panes[index].spec.fixed == true or self.panes[divider.b].spec.fixed == true
			if divider.locked then divider.hover = false end
			divider:EnableMouse(not divider.locked)
			divider.grip:SetShown(not divider.locked)
			-- The rail's line is its cell's fourth texel: it lands right after the pane.
			local line = Pixel.Snap(frame, at)
			self:PlaceDivider(divider, line - 3 * texel, line + texel / 2, size)
			divider:Show()
			divider.rail:SetShown(true)
			at = at + texel
		end
	end
	for position = math.max(1, #shown), #self.dividers do
		self.dividers[position]:Hide()
		self.dividers[position].rail:SetShown(false)
	end
end

-- Puts a divider's rail cell at `cell`, its button and grip centred on `middle`.
function SplitPanel:PlaceDivider(divider, cell, middle, size)
	local frame = self.frame
	local _, texel = self.box:GetMetrics()
	local lead, trail = self:Edges()
	local grip = Pixel.Snap(frame, GRIP_LENGTH * FUI.Pieces.PILL_ASPECT)
	divider:ClearAllPoints()
	divider:SetFrameLevel(divider:GetParent():GetFrameLevel() + HIT_LEVELS)
	divider.grip:ClearAllPoints()
	divider.grip:SetPoint("CENTER", divider, "CENTER", 0, 0)
	if self.horizontal then
		divider.anchor[3], divider.anchor[4] = cell, 0
		divider.rail.opts.to[3] = cell
		divider:SetPoint("TOPLEFT", frame, "TOPLEFT", middle - HIT / 2, -lead)
		divider:SetSize(HIT, ((frame:GetHeight()) or 0) - lead - trail)
		divider.grip:SetSize(grip, GRIP_LENGTH)
	else
		divider.anchor[3], divider.anchor[4] = 0, -cell
		divider.rail.opts.to[4] = -cell
		divider:SetPoint("TOPLEFT", frame, "TOPLEFT", lead, -(middle - HIT / 2))
		divider:SetSize(((frame:GetWidth()) or 0) - lead - trail, HIT)
		divider.grip:SetSize(GRIP_LENGTH, grip)
	end
	divider.rail:Apply()
end

-- Dragging rail `index`: the panes on both sides follow the cursor.
function SplitPanel:StartDrag(index)
	local divider = self.dividers[index]
	local first, second = divider.a or index, divider.b or index + 1
	local flex = self:Flex()
	local lengths = self:Lengths()
	local a, b = lengths[first], lengths[second]
	local minA, maxA = self:Bounds(first)
	local minB, maxB = self:Bounds(second)
	local total = a + b
	local low, high = math.max(minA, total - maxB), math.min(maxA, total - minB)
	local scale = self.frame:GetEffectiveScale()
	local startX, startY = GetCursorPosition()
	self.dragging = index
	self.dragged = { first, second }
	self.before = self:GetSizes()
	self:ApplyState()
	divider:SetScript("OnUpdate", function()
		local x, y = GetCursorPosition()
		local delta = (self.horizontal and x - startX or startY - y) / scale
		local length = math.max(low, math.min(high, a + delta))
		local sizes = {}
		if first ~= flex then sizes[first] = length end
		if second ~= flex then sizes[second] = total - length end
		self:Resize(sizes, true)
	end)
end

function SplitPanel:StopDrag()
	local index = self.dragging
	if not index then return end
	self.dragging = nil
	self.dividers[index]:SetScript("OnUpdate", nil)
	-- The two panes beside the rail land on whole pixels; the others keep
	-- their sizes (a pane standing in for a hidden flex pane among them).
	local sizes = {}
	for _, pane in ipairs(self.dragged) do
		if self.sizes[pane] and pane ~= self:Flex() then sizes[pane] = Pixel.Snap(self.frame, self.sizes[pane]) end
	end
	self:Resize(sizes, true)
	self:ApplyState()
	for key, size in pairs(self:GetSizes()) do
		if self.before[key] ~= size then return self:Changed() end
	end
end

-- Sets fixed panes' sizes ({ [index] = size }), on the slide spring unless instant.
function SplitPanel:Resize(sizes, instant)
	local values = {}
	for index, size in pairs(self.sizes) do values["p" .. index] = sizes[index] or size end
	Motion.Values(self.context, self.frame, "split", values, self.write, {
		spring = self.context.theme.motion.slide, instant = instant,
	})
end

-- onResize with the sizes the user can change: fixed panes left out.
function SplitPanel:Changed()
	if not self.opts.onResize then return end
	local sizes = self:GetSizes()
	for _, pane in ipairs(self.panes) do
		if pane.spec.fixed then sizes[pane.key] = nil end
	end
	self.opts.onResize(self, sizes)
end

-- The fixed panes' sizes by key.
function SplitPanel:GetSizes()
	local sizes = {}
	for index, size in pairs(self.sizes) do sizes[self.panes[index].key] = size end
	return sizes
end

-- Sizes by key, as GetSizes and onResize give them; without onResize.
function SplitPanel:SetSizes(sizes, animate)
	local byIndex = {}
	for index, pane in ipairs(self.panes) do
		local size = sizes and sizes[pane.key]
		if size and self.sizes[index] then
			local low, high = self:Bounds(index)
			byIndex[index] = math.max(low, math.min(high, size))
		end
	end
	self:Resize(byIndex, not animate)
end

-- The default sizes, on the spring.
function SplitPanel:Reset()
	local sizes = {}
	for key, size in pairs(self.defaults) do
		local index = tonumber(key:sub(2))
		if not self.panes[index].spec.fixed then sizes[index] = size end
	end
	self:Resize(sizes)
	self:Changed()
end

function SplitPanel:FindPane(key)
	for index, pane in ipairs(self.panes) do
		if pane.key == key or index == key then return pane end
	end
end

function SplitPanel:GetPane(key)
	local pane = self:FindPane(key)
	return pane and pane.content
end

-- Splits pane `key` again: a SplitPanel without a box of its own (opts as
-- for UI:SplitPanel), whose rails meet the lines around the pane.
function SplitPanel:Split(key, opts)
	local pane = assert(self:FindPane(key), "FramesUI: no pane " .. tostring(key))
	opts.border = false
	local split = self.context:SplitPanel(pane, opts)
	local lead = self:Edges()
	split:SetPoint("TOPLEFT", pane, "TOPLEFT", -lead, lead)
	pane.content:Hide()
	pane.split = split
	split.outer = self
	self:Layout()
	return split
end

function SplitPanel:OnRelease()
	self:StopDrag()
	self.box:Release()
	for _, divider in ipairs(self.dividers) do divider.rail:Release() end
	for _, pane in ipairs(self.panes) do
		if pane.split then pane.split:Release() end
	end
	self.opts.onResize = nil
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A frame whose content scrolls. The mouse wheel moves it, and a bar on the
right shows where it is while the content is taller than the area.

	local area = UI:ScrollArea(parent, { width = 260, height = 180 })
	local list = UI:List(area:GetContent(), { items = items, width = 240 })
	area:Fit(list)                        -- the content is as tall as the list
	area:SetContentHeight(420)            -- or a height of your own
	area:ScrollTo(0); area:ScrollIntoView(top, height)

opts: width, height, step (how far one wheel notch goes; three lines of
body text), bar (false: no bar), content (a frame of your own to scroll,
such as an EditBox; it gets the area's width and keeps its own height),
padding (spacing token or number: room around the content, inside what
scrolls; the bar stays flush on the area's top, right and bottom edges, so
an area that fills a pane takes the pane's padding here), onScroll (function(area, offset), at every step of a scroll: for content
that draws only what is in view).

The bar is built like Blizzard's minimal scroll bar: a darker, padded
gutter with an arrow at each end that scrolls a wheel step, a rail between
them, and a thumb on the rail, three-sliced from the baked "scroll_thumb"
symbol so its round ends keep their shape at any length. The content is as
wide as the area, less the bar while it shows, and less the padding:
GetContent is the frame inside it, GetContentHeight the whole height that
scrolls, padding included. Wheel steps, arrows and
clicks on the gutter ease where motion is on; dragging the thumb follows
the cursor. The area draws no border: a scroll frame clips
what it holds, a border's overlay with it, so put a Box on a frame around
the area instead. Colours: theme.scroll.
]]
local Motion = FUI.Motion
local Pieces = FUI.Pieces
local Pixel = FUI.Pixel

local ScrollArea = FUI.Widget:Extend("ScrollArea")

-- GUTTER: the bar's width, and its arrows' side. PAD: the gutter's room
-- above and below its arrows. GAP: between the content and the gutter, and
-- between an arrow and the rail.
local GUTTER, PAD, GAP, THUMB_WIDTH, MIN_THUMB, WHEEL_LINES = 14, 2, 2, 6, 16, 3
-- The bar sits over the content, so it takes the mouse first.
local BAR_LEVELS = 5
-- The thumb sits above the rail's overlay (10 levels up).
local THUMB_LEVELS = 12
-- How far past its sides the thin thumb takes the mouse.
local THUMB_REACH = 4

function ScrollArea:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	local scroll = CreateFrame("ScrollFrame", nil, frame)
	self.scroll = scroll
	-- A scroll frame clips already; said outright, the proofs clip it too.
	scroll:SetClipsChildren(true)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(_, delta) self:Wheel(delta) end)
	self.content = opts.content or CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(self.content)
	-- What GetContent hands out: the content itself, or a frame inside its
	-- padding.
	self.body = (opts.padding and not opts.content) and CreateFrame("Frame", nil, self.content) or self.content
	self.content:HookScript("OnSizeChanged", function() self:Layout() end)
	frame:HookScript("OnSizeChanged", function() self:Layout() end)
	self.offset = 0
	self.write = function(v) self:WriteOffset(v.offset) end
	self:CreateBar()
end

-- The bar: a gutter that pages on a click, arrows, a rail between them
-- (the track), and a thumb on the rail that drags.
function ScrollArea:CreateBar()
	local bar = CreateFrame("Button", nil, self.frame)
	self.bar = bar
	bar:RegisterForClicks("LeftButtonUp")
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel", function(_, delta) self:Wheel(delta) end)
	bar:SetScript("OnClick", function() self:Page() end)
	bar.fill = bar:CreateTexture(nil, "BACKGROUND")
	bar.fill:SetAllPoints()
	bar.fill:SetColorTexture(1, 1, 1, 1)
	self.up = self:Stepper("keyboard_arrow_up", 1)
	self.down = self:Stepper("keyboard_arrow_down", -1)
	self.track = CreateFrame("Frame", nil, bar)
	-- The rail's line is its cell's fourth texel: Layout moves it under the
	-- thumb's middle.
	self.railFrom, self.railTo = { self.track, "TOPLEFT", 0, 0 }, { self.track, "BOTTOMLEFT", 0, 0 }
	self.rail = self.context:Rail(bar, { axis = "v", from = self.railFrom, to = self.railTo, ends = "cap" })
	local thumb = CreateFrame("Frame", nil, bar)
	self.thumb = thumb
	thumb:EnableMouse(true)
	thumb:SetHitRectInsets(-THUMB_REACH, -THUMB_REACH, 0, 0)
	thumb.top = thumb:CreateTexture(nil, "ARTWORK")
	thumb.middle = thumb:CreateTexture(nil, "ARTWORK")
	thumb.bottom = thumb:CreateTexture(nil, "ARTWORK")
	Pieces.SetThumb(thumb.top, thumb.middle, thumb.bottom)
	thumb:SetScript("OnEnter", function() self:SetState("hover", true) end)
	thumb:SetScript("OnLeave", function() self:SetState("hover", false) end)
	thumb:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then self:StartDrag() end
	end)
	thumb:SetScript("OnMouseUp", function() self:StopDrag() end)
	bar:Hide()
end

-- An arrow at an end of the bar: a click scrolls one wheel step.
function ScrollArea:Stepper(symbol, delta)
	local button = CreateFrame("Button", nil, self.bar)
	button:RegisterForClicks("LeftButtonUp")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	Pieces.SetSymbol(button.icon, symbol, "plain")
	button:SetScript("OnEnter", function() button.hover = true; self:StyleSteppers() end)
	button:SetScript("OnLeave", function() button.hover, button.pressed = false, false; self:StyleSteppers() end)
	button:SetScript("OnMouseDown", function() button.pressed = true; self:StyleSteppers() end)
	button:SetScript("OnMouseUp", function() button.pressed = false; self:StyleSteppers() end)
	button:SetScript("OnClick", function() self:Wheel(delta) end)
	return button
end

function ScrollArea:OnApply(theme)
	if self.opts.width and self.opts.height then self.frame:SetSize(self.opts.width, self.opts.height) end
	self:Layout()
end

function ScrollArea:ApplyState()
	local styles = self.context.theme.scroll
	local active = self.state.hover or self.state.pressed
	local r, g, b, a = self.context:ColorRGBA(active and styles.thumbHover or styles.thumb)
	local thumb = self.thumb
	for _, texture in ipairs({ thumb.top, thumb.middle, thumb.bottom }) do texture:SetVertexColor(r, g, b, a) end
	self.bar.fill:SetVertexColor(self.context:ColorRGBA(styles.gutter))
	self.rail:SetColor(styles.rail)
	-- The theme may have changed: colour the arrows again.
	self.up.token, self.down.token = nil, nil
	self:StyleSteppers()
end

-- An arrow is disabled at its end of the range.
function ScrollArea:StyleSteppers(range)
	local styles = self.context.theme.scroll.stepper
	range = range or self:GetRange()
	for _, button in ipairs({ self.up, self.down }) do
		local atEnd = (button == self.up and self.offset <= 0) or (button == self.down and self.offset >= range)
		local name = (atEnd and "disabled") or (button.pressed and "pressed") or (button.hover and "hover") or "normal"
		-- Scroll steps call this; a colour that stays costs nothing.
		local token = styles[name]
		if button.token ~= token then
			button.token = token
			button.icon:SetVertexColor(self.context:ColorRGBA(token))
		end
	end
end

-- Sizes the scroll frame and the content to the area, and the bar to the
-- content. Runs again when either changes size.
function ScrollArea:Layout()
	if self.released or self.laying then return end
	self.laying = true
	local frame = self.frame
	local width, height = frame:GetWidth() or 0, frame:GetHeight() or 0
	local padded = self.body ~= self.content
	local pad = self:Padding()
	if padded then
		self.body:ClearAllPoints()
		self.body:SetPoint("TOPLEFT", self.content, "TOPLEFT", pad, -pad)
		self.body:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", -pad, -pad)
		self.content:SetHeight((self.body:GetHeight() or 0) + 2 * pad)
	end
	local scrolls = self.opts.bar ~= false and self:GetContentHeight() > height
	-- Padding already keeps the content off the bar.
	local gutter = GUTTER
	local view = math.max(0, width - (scrolls and gutter + (padded and 0 or GAP) or 0))
	self.scroll:ClearAllPoints()
	self.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	self.scroll:SetSize(view, height)
	-- Scroll steps read these instead of asking the client.
	self.viewHeight = height
	self.content:SetWidth(view)
	local bar = self.bar
	bar:ClearAllPoints()
	bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	bar:SetSize(gutter, height)
	bar:SetFrameLevel(frame:GetFrameLevel() + BAR_LEVELS)
	bar:SetShown(scrolls)
	self.up:ClearAllPoints()
	self.up:SetPoint("TOP", bar, "TOP", 0, -PAD)
	self.up:SetSize(gutter, gutter)
	self.down:ClearAllPoints()
	self.down:SetPoint("BOTTOM", bar, "BOTTOM", 0, PAD)
	self.down:SetSize(gutter, gutter)
	local track = self.track
	track:ClearAllPoints()
	track:SetPoint("TOP", bar, "TOP", 0, -(PAD + gutter + GAP))
	self.trackHeight = math.max(0, height - 2 * (PAD + gutter + GAP))
	track:SetSize(gutter, self.trackHeight)
	self:CentreThumb(gutter)
	self.thumb:SetFrameLevel(bar:GetFrameLevel() + THUMB_LEVELS)
	self.laying = false
	-- The content may have shrunk under the offset.
	self:ScrollTo(self.offset, true)
end

--[[
The thumb and the rail's line on whole pixels, the line in the thumb's
middle: the thumb is a whole number of pixels wide, with as many on either
side of the line, so the two can't sit half a pixel apart.
]]
function ScrollArea:CentreThumb(gutter)
	local bar = self.bar
	local _, texel = self.rail:GetMetrics()
	local unit = Pixel.Unit(bar)
	local width = Pixel.Snap(bar, THUMB_WIDTH)
	if math.floor((width - texel) / unit + 0.5) % 2 == 1 then width = width + unit end
	local left = Pixel.Snap(bar, (gutter - width) / 2)
	if width ~= self.thumbWidth or left ~= self.thumbLeft then
		self.thumbWidth, self.thumbLeft = width, left
		-- PlaceThumb slices it again.
		self.thumb.height = nil
		self.thumb:ClearAllPoints()
	end
	local line = left + (width - texel) / 2 - 3 * texel
	self.railFrom[3], self.railTo[3] = line, line
	self.rail:Apply()
end

-- The padding around the content, in UI units (0 without the option).
function ScrollArea:Padding()
	if self.body == self.content then return 0 end
	return self.context:Spacing(self.opts.padding)
end

function ScrollArea:GetContent()
	return self.body
end

-- The whole height that scrolls, padding included.
function ScrollArea:GetContentHeight()
	return self.content:GetHeight() or 0
end

-- Sets the content's height (inside its padding).
function ScrollArea:SetContentHeight(height)
	if self.body ~= self.content then
		self.body:SetHeight(height)
		height = height + 2 * self:Padding()
	end
	self.content:SetHeight(height)
	self:Layout()
end

-- Makes the content as tall as `widget`, at its top left, now and whenever
-- the widget's height changes.
function ScrollArea:Fit(widget)
	local frame = widget:GetFrame()
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, 0)
	frame:HookScript("OnSizeChanged", function(_, _, height)
		if not self.released then self:SetContentHeight(height) end
	end)
	self:SetContentHeight(frame:GetHeight() or 0)
end

-- How far the content scrolls: 0 when it fits.
function ScrollArea:GetRange()
	return math.max(0, self:GetContentHeight() - (self.viewHeight or self.scroll:GetHeight() or 0))
end

function ScrollArea:GetScroll()
	return self.offset
end

function ScrollArea:Go(offset, instant)
	self.offset = math.max(0, offset)
	Motion.Values(self.context, self.scroll, "scroll", { offset = self.offset }, self.write, { instant = instant })
end

-- Scrolls to `offset` from the top, within the range. instant: no easing.
function ScrollArea:ScrollTo(offset, instant)
	self:Go(math.min(offset, self:GetRange()), instant)
end

--[[
Scrolls just enough to show `height` units from `top` of the content. Not
clamped to the range: an EditBox grows a frame after its new line, and the
area clamps once it has.
]]
function ScrollArea:ScrollIntoView(top, height, instant)
	local view = self.scroll:GetHeight() or 0
	top = top + self:Padding()
	if top < self.offset then
		self:Go(top, instant)
	elseif top + height > self.offset + view then
		self:Go(top + height - view, instant)
	end
end

function ScrollArea:Step()
	if self.opts.step then return self.opts.step end
	local _, size = self.context:Font("body")
	return WHEEL_LINES * size
end

function ScrollArea:Wheel(delta)
	self:ScrollTo(self.offset - delta * self:Step())
end

-- A click on the track: a page towards the cursor.
function ScrollArea:Page()
	local _, y = GetCursorPosition()
	y = y / self.bar:GetEffectiveScale()
	local view = self.scroll:GetHeight() or 0
	local top = self.thumb:GetTop()
	self:ScrollTo(self.offset + (top and y > top and -view or view))
end

function ScrollArea:WriteOffset(offset)
	offset = math.max(0, offset)
	self.scroll:SetVerticalScroll(offset)
	local content = self:GetContentHeight()
	local range = math.max(0, content - (self.viewHeight or 0))
	self:PlaceThumb(offset, content, range)
	self:StyleSteppers(range)
	if self.opts.onScroll then self.opts.onScroll(self, offset) end
end

-- The thumb: as tall as the view's share of the content, as far down the
-- rail as the offset is through the range. Its ends keep their shape; the
-- middle stretches between them.
function ScrollArea:PlaceThumb(offset, content, range)
	local track = self.trackHeight or 0
	if content <= 0 then return end
	local thumbHeight = math.min(track, math.max(MIN_THUMB, track * (self.viewHeight or 0) / content))
	local ratio = range > 0 and math.min(1, offset / range) or 0
	self.thumbTravel = track - thumbHeight
	local thumb = self.thumb
	-- Its one point moves on every scroll step; its slices only when its
	-- height changes.
	local width = self.thumbWidth or THUMB_WIDTH
	thumb:SetPoint("TOPLEFT", self.track, "TOPLEFT", self.thumbLeft or 0, -self.thumbTravel * ratio)
	if thumb.height == thumbHeight then return end
	thumb.height = thumbHeight
	thumb:SetSize(width, thumbHeight)
	local cap = math.min(thumbHeight / 2, width * Pieces.THUMB_END)
	thumb.top:ClearAllPoints()
	thumb.top:SetPoint("TOPLEFT", thumb, "TOPLEFT")
	thumb.top:SetSize(width, cap)
	thumb.bottom:ClearAllPoints()
	thumb.bottom:SetPoint("BOTTOMLEFT", thumb, "BOTTOMLEFT")
	thumb.bottom:SetSize(width, cap)
	thumb.middle:ClearAllPoints()
	thumb.middle:SetPoint("TOPLEFT", thumb.top, "BOTTOMLEFT")
	thumb.middle:SetPoint("BOTTOMRIGHT", thumb.bottom, "TOPRIGHT")
end

-- Dragging the thumb: the content follows the cursor, at once.
function ScrollArea:StartDrag()
	local scale = self.bar:GetEffectiveScale()
	local _, startY = GetCursorPosition()
	local startOffset = self.offset
	self:SetState("pressed", true)
	self.thumb:SetScript("OnUpdate", function()
		local _, y = GetCursorPosition()
		local travel = self.thumbTravel or 0
		if travel <= 0 then return end
		self:ScrollTo(startOffset + (startY - y) / scale * self:GetRange() / travel, true)
	end)
end

function ScrollArea:StopDrag()
	self.thumb:SetScript("OnUpdate", nil)
	self:SetState("pressed", false)
end

function ScrollArea:OnRelease()
	self:StopDrag()
	self.rail:Release()
	self.opts.onScroll = nil
end

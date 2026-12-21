local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A bar that shows how far something is: quest objectives, reputation, a
cast. It takes no mouse.

	local bar = UI:ProgressBar(parent, {
		width = 160,
		value = 3, max = 8,              -- max 1 by default
		color = "accent",                -- the filled part: a token or { r, g, b, a }
		segments = 8,                    -- dividers at every eighth (one per objective)
		milestones = { 4, { value = 6, color = "success" } },   -- marks at values
		text = true,                     -- "3 / 8" on the bar, or a string, or function(value, max)
	})
	bar:SetValue(5); bar:SetValue(5, 10); bar:GetValue()   -- 5, 10
	bar:SetColor("success"); bar:SetText("Done")
	bar:SetSegments(5); bar:SetMilestones({ 0.5 })

The track is the Slider's: a box with the background fill and a shiny
line (theme.progress.track; shine = false: a plain one), and the fill a texture inside it, as wide as
the box's fill times value / max (none at 0). The fill has the grain of
Blizzard's raid frame health bar (theme.progress.texture), tinted. It is no StatusBar. By
default the box is thin (18 texels, a thin Box: about 13 units on a 1080p
screen); with text, or thin = false, it is as tall as the Slider's track
(two border cells), so the text fits inside. Where motion is on, the fill
eases to a new value.

segments draws a divider (theme.progress.divider) between equal parts, one
physical pixel wide, over the fill. milestones marks values: a number, or
{ value, color }; a mark is theme.progress.milestone until the value
reaches it, then theme.progress.reached (or its own color). The text style
is "small" (style = another). Colours: theme.progress.
]]
local Motion = FUI.Motion
local Pixel = FUI.Pixel

local ProgressBar = FUI.Widget:Extend("ProgressBar")

local WIDTH, THIN_TEXELS = 120, 18

function ProgressBar:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.thin = opts.thin
	if self.thin == nil then self.thin = not opts.text end
	self.box = self.context:Box(frame, {
		corners = opts.corners, fill = "background", shadow = false, halo = "outer", inset = not self.thin, thin = self.thin,
		shine = opts.shine ~= false,
	})
	self.fill = frame:CreateTexture(nil, "ARTWORK")
	-- Dividers and milestones, over the fill.
	self.marks = {}
	self.text = frame:CreateFontString(nil, "OVERLAY")
	self.text:SetPoint("CENTER")
	self.text:SetWordWrap(false)
	self.text:SetFont(self.context:Font(opts.style or "small"))
	self.value, self.max = opts.value or 0, opts.max or 1
	self.ratio = self:Ratio()
	self.write = function(v) self:WriteRatio(v.ratio) end
	frame:SetWidth(opts.width or WIDTH)
	frame:HookScript("OnSizeChanged", function()
		if self.released or self.applying then return end
		self:WriteRatio(self.shownRatio or self.ratio)
		self:PlaceMarks()
	end)
end

function ProgressBar:OnApply(theme)
	local size, texel = self.box:GetMetrics()
	self.frame:SetHeight(self.thin and THIN_TEXELS * texel or 2 * size)
	self.inset = self.box:GetInset(texel)
	local inner = self.box.fill
	FUI.Pieces.SetGrain(self.fill, theme.progress.texture)
	self.fill:ClearAllPoints()
	self.fill:SetPoint("TOPLEFT", inner, "TOPLEFT", 0, 0)
	self.fill:SetPoint("BOTTOMLEFT", inner, "BOTTOMLEFT", 0, 0)
	self.text:SetFont(self.context:Font(self.opts.style or "small"))
	self:UpdateText()
	self:WriteRatio(self.ratio)
	self:PlaceMarks()
end

function ProgressBar:ApplyState()
	local styles = self.context.theme.progress
	self.box:SetColors(self.opts.track or styles.track.fill, styles.track.border)
	self.fill:SetVertexColor(self.context:ColorRGBA(self.opts.color or styles.fill))
	self.text:SetTextColor(self.context:ColorRGBA(self.opts.textColor or styles.text))
	self:ColorMarks()
end

-- value / max within 0 and 1; 0 when max is not above 0.
function ProgressBar:Ratio()
	if not self.max or self.max <= 0 then return 0 end
	return math.max(0, math.min(1, (self.value or 0) / self.max))
end

-- The width of the box's fill, which the bar fills.
function ProgressBar:InnerWidth()
	return math.max(0, (self.frame:GetWidth() or 0) - 2 * (self.inset or 0))
end

function ProgressBar:WriteRatio(ratio)
	self.shownRatio = ratio
	local width = self:InnerWidth() * ratio
	if width <= 0 then
		self.fill:Hide()
		return
	end
	self.fill:SetWidth(width)
	self.fill:Show()
end

-- The dividers between segments, then the milestones: { at = 0..1, color }.
function ProgressBar:MarkSpecs()
	local specs = {}
	local segments = self.opts.segments or 0
	for index = 1, segments - 1 do specs[#specs + 1] = { at = index / segments, divider = true } end
	for _, milestone in ipairs(self.opts.milestones or {}) do
		local value = type(milestone) == "table" and milestone.value or milestone
		local at = self.max and self.max > 0 and math.max(0, math.min(1, value / self.max)) or 0
		specs[#specs + 1] = { at = at, value = value, color = type(milestone) == "table" and milestone.color or nil }
	end
	return specs
end

-- One physical pixel wide, on whole pixels, across the box's fill.
function ProgressBar:PlaceMarks()
	if not self.inset then return end
	local specs = self:MarkSpecs()
	local pixel = Pixel.Unit(self.frame)
	local inner, width = self.box.fill, self:InnerWidth()
	for index, spec in ipairs(specs) do
		local mark = self.marks[index]
		if not mark then
			mark = self.frame:CreateTexture(nil, "ARTWORK", nil, 2)
			mark:SetColorTexture(1, 1, 1, 1)
			self.marks[index] = mark
		end
		mark.spec = spec
		local x = Pixel.Snap(self.frame, width * spec.at) - pixel / 2
		mark:ClearAllPoints()
		mark:SetPoint("TOPLEFT", inner, "TOPLEFT", x, 0)
		mark:SetPoint("BOTTOMLEFT", inner, "BOTTOMLEFT", x, 0)
		mark:SetWidth(pixel)
		mark:Show()
	end
	for index = #specs + 1, #self.marks do
		self.marks[index].spec = nil
		self.marks[index]:Hide()
	end
	self:ColorMarks()
end

function ProgressBar:ColorMarks()
	local styles = self.context.theme.progress
	for _, mark in ipairs(self.marks) do
		local spec = mark.spec
		if spec then
			local token
			if spec.divider then
				token = styles.divider
			elseif (self.value or 0) >= spec.value then
				token = spec.color or styles.reached
			else
				token = styles.milestone
			end
			mark:SetVertexColor(self.context:ColorRGBA(token))
		end
	end
end

function ProgressBar:UpdateText()
	local text = self.opts.text
	if type(text) == "function" then
		text = text(self.value, self.max)
	elseif text == true then
		text = string.format("%s / %s", tostring(self.value), tostring(self.max))
	end
	self.text:SetText(text or "")
end

-- Sets the value, and the maximum when given. Does nothing when neither
-- changed, so a frame can call it on every event.
function ProgressBar:SetValue(value, max)
	max = max or self.max
	if value == self.value and max == self.max then return end
	local maxChanged = max ~= self.max
	self.value, self.max = value or 0, max
	self.ratio = self:Ratio()
	self:UpdateText()
	-- Milestones are values: a new max moves them.
	if maxChanged then self:PlaceMarks() else self:ColorMarks() end
	Motion.Values(self.context, self.frame, "progress", { ratio = self.ratio }, self.write, { lazy = true })
end

function ProgressBar:GetValue()
	return self.value, self.max
end

-- The fill's colour: a token or { r, g, b, a }; nil for the theme's.
function ProgressBar:SetColor(color)
	self.opts.color = color
	self:ApplyState()
end

-- The text on the bar: a string, true for "value / max", or a function.
-- A thin bar has no room for it: give the bar text when it is made.
function ProgressBar:SetText(text)
	self.opts.text = text
	self:UpdateText()
end

-- Dividers between `count` equal parts (nil or 1: none).
function ProgressBar:SetSegments(count)
	self.opts.segments = count
	self:PlaceMarks()
end

-- Marks at values: numbers or { value, color }.
function ProgressBar:SetMilestones(milestones)
	self.opts.milestones = milestones
	self:PlaceMarks()
end

function ProgressBar:OnRelease()
	self.box:Release()
end

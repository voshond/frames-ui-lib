local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A bar that shows how far something is: quest objectives, reputation, a
cast. It takes no mouse.

	local bar = UI:ProgressBar(parent, {
		width = 160, height = 10,
		value = 3, max = 8,              -- max 1 by default
		color = "accent",                -- the filled part: a token or { r, g, b, a }
		track = "sunken",                -- the empty part
		text = true,                     -- "3 / 8" on the bar, or a string, or function(value, max)
	})
	bar:SetValue(5); bar:SetValue(5, 10); bar:GetValue()   -- 5, 10
	bar:SetColor("success"); bar:SetText("Done")

It is two textures and a font string, no StatusBar: the fill is a texture
as wide as the bar times value / max, clamped to the bar. A value of 0
hides the fill. Where motion is on, the fill eases to a new value. The
text style is "small" (style = another). Colours: theme.progress.
]]
local Motion = FUI.Motion

local ProgressBar = FUI.Widget:Extend("ProgressBar")

local WIDTH, HEIGHT = 120, 12

function ProgressBar:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.track = frame:CreateTexture(nil, "BACKGROUND")
	self.track:SetAllPoints()
	self.track:SetColorTexture(1, 1, 1, 1)
	self.fill = frame:CreateTexture(nil, "ARTWORK")
	self.fill:SetColorTexture(1, 1, 1, 1)
	self.fill:SetPoint("TOPLEFT")
	self.fill:SetPoint("BOTTOMLEFT")
	self.text = frame:CreateFontString(nil, "OVERLAY")
	self.text:SetPoint("CENTER")
	self.text:SetWordWrap(false)
	self.value, self.max = opts.value or 0, opts.max or 1
	self.ratio = self:Ratio()
	self.write = function(v) self:WriteRatio(v.ratio) end
	frame:SetSize(opts.width or WIDTH, opts.height or HEIGHT)
	frame:HookScript("OnSizeChanged", function()
		if not self.released then self:WriteRatio(self.shownRatio or self.ratio) end
	end)
end

function ProgressBar:OnApply(theme)
	self.text:SetFont(self.context:Font(self.opts.style or "small"))
	self:UpdateText()
	self:WriteRatio(self.ratio)
end

function ProgressBar:ApplyState()
	local styles = self.context.theme.progress
	self.track:SetVertexColor(self.context:ColorRGBA(self.opts.track or styles.track))
	self.fill:SetVertexColor(self.context:ColorRGBA(self.opts.color or styles.fill))
	self.text:SetTextColor(self.context:ColorRGBA(self.opts.textColor or styles.text))
end

-- value / max within 0 and 1; 0 when max is not above 0.
function ProgressBar:Ratio()
	if not self.max or self.max <= 0 then return 0 end
	return math.max(0, math.min(1, (self.value or 0) / self.max))
end

function ProgressBar:WriteRatio(ratio)
	self.shownRatio = ratio
	local width = (self.frame:GetWidth() or 0) * ratio
	if width <= 0 then
		self.fill:Hide()
		return
	end
	self.fill:SetWidth(width)
	self.fill:Show()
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
	self.value, self.max = value or 0, max
	self.ratio = self:Ratio()
	self:UpdateText()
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
function ProgressBar:SetText(text)
	self.opts.text = text
	self:UpdateText()
end

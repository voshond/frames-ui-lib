local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A small label with a coloured fill: a level, a count, a step of a chain.

	local level = UI:Badge(parent, { text = "33", color = { 1, 0.5, 0.25, 1 } })
	local step = UI:Badge(parent, { text = "2/5", color = "accentMuted", textColor = "heading" })
	level:SetText("34"); level:SetColor(color, textColor)

color: the pill's fill, a token or { r, g, b, a } (theme.badge.fill by
default); textColor: its text (theme.badge.text). height: 16 by default;
it is as wide as its text and padding, at least as wide as tall. style:
the text style ("small"). It takes no mouse unless tooltip is given (see
Widget.ShowTooltip).

The shape is a rectangle with its corners cut by one physical pixel: a
body one pixel in from each side, and a column on each side one pixel
shorter at both ends. All three take a button's bevelled fill (lighter
at the top; cropped to match on the columns), tinted, so it stays crisp
and even at any width and in any colour.
]]
local Widget = FUI.Widget

local Badge = Widget:Extend("Badge")

local HEIGHT, PADDING = 16, 4

function Badge:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.left = frame:CreateTexture(nil, "BACKGROUND")
	self.middle = frame:CreateTexture(nil, "BACKGROUND")
	self.right = frame:CreateTexture(nil, "BACKGROUND")
	self.text = frame:CreateFontString(nil, "OVERLAY")
	self.text:SetPoint("CENTER")
	self.text:SetWordWrap(false)
	self.text:SetFont(self.context:Font(opts.style or "small"))
	self.text:SetText(opts.text or "")
	if opts.tooltip then Widget.AttachGameTooltip(frame, self) end
	frame:HookScript("OnShow", function()
		if not self.released then self:Apply() end
	end)
end

function Badge:GetTooltip()
	return self.opts.tooltip
end

function Badge:OnApply(theme)
	local height = self.opts.height or HEIGHT
	self.text:SetFont(self.context:Font(self.opts.style or "small"))
	-- The cut corners: one physical pixel, measured on every Apply (a
	-- parent's scale can change without telling).
	local pixel = FUI.Pixel.Unit(self.frame)
	local frame = self.frame
	self.middle:ClearAllPoints()
	self.middle:SetPoint("TOPLEFT", frame, "TOPLEFT", pixel, 0)
	self.middle:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pixel, 0)
	self.left:ClearAllPoints()
	self.left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -pixel)
	self.left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", pixel, pixel)
	self.right:ClearAllPoints()
	self.right:SetPoint("TOPLEFT", frame, "TOPRIGHT", -pixel, -pixel)
	self.right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, pixel)
	local crop = pixel / height
	FUI.Pieces.SetFill(self.middle)
	FUI.Pieces.SetFill(self.left, crop, 1 - crop)
	FUI.Pieces.SetFill(self.right, crop, 1 - crop)
	self:Resize()
end

-- As wide as its text: all a new text changes (list rows set it on every bind).
function Badge:Resize()
	local height = self.opts.height or HEIGHT
	local width = Widget.TextWidth(self.text)
	self.frame:SetSize(math.max(height, FUI.Pixel.Snap(self.frame, width + 2 * PADDING)), height)
	self:MeasureLater(Widget.Unmeasured(self.text))
end

function Badge:ApplyState()
	local styles = self.context.theme.badge
	local r, g, b, a = self.context:ColorRGBA(self.opts.color or styles.fill)
	for _, texture in ipairs({ self.left, self.middle, self.right }) do texture:SetVertexColor(r, g, b, a) end
	self.text:SetTextColor(self.context:ColorRGBA(self.opts.textColor or styles.text))
end

function Badge:SetText(text)
	text = text or ""
	if text == self.text:GetText() then return end
	self.opts.text = text
	self.text:SetText(text)
	self:Resize()
end

function Badge:GetText()
	return self.text:GetText()
end

-- The fill and text colours: tokens or { r, g, b, a }; nil keeps the theme's.
function Badge:SetColor(color, textColor)
	self.opts.color, self.opts.textColor = color, textColor
	self:ApplyState()
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A checkbox with a label; the whole row is clickable.

	UI:Checkbox(parent, {
		label = "Show minimap button",
		checked = true,
		onChange = function(checkbox, checked) end,
	})

The box lights up on hover, darkens while pressed and fills with the
accent when checked (theme.checkbox).
]]
local Motion = FUI.Motion
local State = FUI.State

local Checkbox = FUI.Widget:Extend("Checkbox")

local LABEL_GAP = 8

function Checkbox:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame:RegisterForClicks("LeftButtonUp")
	self.state.checked = opts.checked == true
	self.boxFrame = CreateFrame("Frame", nil, frame)
	self.box = self.context:Box(self.boxFrame, {
		corners = opts.corners, fill = "surface", shadow = false, shine = opts.shine, halo = opts.halo or "outer",
		inset = true,
	})
	self.wash = FUI.Highlight.Wash(self.box)
	self.check = self.boxFrame:CreateTexture(nil, "OVERLAY")
	FUI.Pieces.SetIcon(self.check, "check")
	self.check:SetPoint("CENTER")
	if opts.label then
		self.label = self.context:Text(frame, { text = opts.label, style = "label" })
	end
	State.Track(self, frame)
	frame:SetScript("OnClick", function()
		if not self.state.disabled then self:SetChecked(not self.state.checked) end
	end)
	FUI.Widget.AttachTooltip(frame, opts.tooltip, opts.tooltipText)
	if opts.disabled then frame:Disable() end
end

function Checkbox:OnApply(theme)
	local size = math.max(theme.controls.check, 2 * self.box:GetMetrics())
	self.boxFrame:SetSize(size, size)
	self.boxFrame:ClearAllPoints()
	self.boxFrame:SetPoint("LEFT", self.frame, "LEFT")
	-- The glyph fills 60% of its cell, so this leaves a margin inside the box.
	local glyph = size - 2 * self.box:GetInset()
	self.check:SetSize(glyph, glyph)
	FUI.Highlight.PlaceWash(self.wash, self.box)
	local width = size
	if self.label then
		self.label:ClearAllPoints()
		self.label:SetPoint("LEFT", self.boxFrame, "RIGHT", LABEL_GAP, 0)
		width = width + LABEL_GAP + self.label:GetStringWidth()
	end
	self.frame:SetSize(width, size)
end

function Checkbox:ApplyState()
	local styles = self.context.theme.checkbox
	local style = styles[self:GetStateName(styles)] or styles.normal
	self.box:SetColors(style.fill, style.border)
	FUI.Highlight.SetWash(self.context, self.wash, self.state.hover and not self.state.pressed and not self.state.disabled)
	self.check:SetShown(self.state.checked == true)
	Motion.Color(self.context, self.check, "check", self.context:Color(style.check), function(r, g, b, a)
		self.check:SetVertexColor(r, g, b, a)
	end)
	if self.label then self.label:SetState("disabled", self.state.disabled) end
end

-- silent skips onChange (for setting the value from saved settings).
function Checkbox:SetChecked(checked, silent)
	checked = checked == true
	if self.state.checked == checked then return end
	self:SetState("checked", checked)
	if not silent and self.opts.onChange then self.opts.onChange(self, checked) end
end

function Checkbox:GetChecked()
	return self.state.checked == true
end

function Checkbox:OnRelease()
	self.box:Release()
	if self.label then self.label:Release() end
	self.opts.onChange = nil
end

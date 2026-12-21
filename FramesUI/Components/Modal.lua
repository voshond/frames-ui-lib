local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A dialog: a panel with a title, a close button, its content, and a bottom
section with a primary and a secondary button on the right.

	local modal = UI:Modal(UIParent, {
		title = "Delete the profile?",
		text = "Its settings are deleted too.",   -- or frames in modal:GetContent()
		contentHeight = 80,                       -- the height of your own content
		width = 360,
		primary = { text = "Delete", onClick = function(modal, button) end },
		secondary = { text = "Cancel" },
		onClose = function(modal) end,
	})
	modal:Open()

A button's click closes the modal unless its onClick returns false.
Escape and the close button close it too; closable = false drops the close
button. The bottom section has no rail and no fill of its own: the
content's padding is the only gap above its buttons. The modal is in the
DIALOG strata, over other windows. Panel options (movable, padding,
height) work as on a Panel.

scrim = true dims the screen behind it and takes the clicks there; a
colour (a token or { r, g, b, a }) replaces the default black at 0.6.
scrimCloses = true closes the modal on a click on the scrim. The scrim
fades in and out with the modal.

Where motion is on, it rises into place as it fades in, and fades back
down when it closes. Opening it while it fades out turns it around.
]]
local Motion = FUI.Motion
local Pixel = FUI.Pixel
local Panel = FUI.Widgets.Panel

local Modal = Panel:Extend("Modal")

local WIDTH = 360
local BUTTONS = { "primary", "secondary" }
-- Where it comes from and goes to: a little below, faded out. Not a scale,
-- which would also scale a moved modal's offset from the screen's corner.
local AWAY = "below"
local SCRIM = { 0, 0, 0, 0.6 }

function Modal:OnCreate(parent, opts)
	if opts.closable == nil then opts.closable = true end
	opts.width = opts.width or WIDTH
	-- The panel's close button closes the modal; onClose hears about it.
	self.onClosed = opts.onClose
	opts.onClose = function() self:Close() end
	Panel.OnCreate(self, parent or UIParent, opts)
	local frame = self.frame
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:EnableKeyboard(true)
	frame:SetScript("OnKeyDown", function(_, key)
		local escape = key == "ESCAPE"
		frame:SetPropagateKeyboardInput(not escape)
		if escape then self:Close() end
	end)
	frame:SetPoint("CENTER")
	frame:Hide()
	-- Text in a hidden frame measures as one line; the height follows the
	-- wrapped text once it shows.
	frame:HookScript("OnShow", function()
		if not self.released then self:Apply() end
	end)

	if opts.scrim then self:CreateScrim(frame) end

	self.footer = CreateFrame("Frame", nil, frame)
	if opts.text then
		self.paragraph = self.context:Paragraph(self.content, { text = opts.text, style = "body" })
		self.paragraph:SetPoint("TOPLEFT")
	end
	self.buttons = {}
	for _, key in ipairs(BUTTONS) do
		local spec = opts[key]
		if spec then
			self.buttons[key] = self.context:Button(self.footer, {
				text = spec.text, width = spec.width, variant = key == "primary" and "primary" or "secondary",
				onClick = function(button)
					if spec.onClick and spec.onClick(self, button) == false then return end
					self:Close()
				end,
			})
		end
	end
end

-- A full-screen layer under the modal, in its strata: it dims what is
-- behind and keeps clicks from reaching it.
function Modal:CreateScrim(frame)
	local scrim = CreateFrame("Button", nil, UIParent)
	scrim:SetAllPoints(UIParent)
	scrim:SetFrameStrata("DIALOG")
	scrim:EnableMouse(true)
	scrim:RegisterForClicks("AnyUp")
	scrim:SetScript("OnClick", function()
		if self.opts.scrimCloses then self:Close() end
	end)
	scrim:Hide()
	self.scrim = scrim
	self.scrimFill = scrim:CreateTexture(nil, "BACKGROUND")
	self.scrimFill:SetAllPoints()
end

function Modal:OnApply(theme)
	local frame, opts = self.frame, self.opts
	if self.scrimFill then
		self.scrimFill:SetColorTexture(self.context:ColorRGBA(opts.scrim == true and SCRIM or opts.scrim))
	end
	local padding = self.context:Spacing(opts.padding or "lg")
	-- The buttons and the padding under them; the content's own padding is
	-- the gap above.
	local footerHeight = theme.controls.md + padding
	if self.paragraph then self.paragraph:SetWidth(opts.width - 2 * padding) end
	local contentHeight = opts.contentHeight
		or (self.paragraph and FUI.Widget.TextHeight(self.paragraph:GetFrame()))
		or 0
	-- The content starts under the header's rail, as on a Panel.
	local top = self.header and self.headerHeight + self.box:GetMetrics() or padding
	frame:SetSize(opts.width, opts.height or Pixel.Snap(frame, top + contentHeight + padding + footerHeight))
	Panel.OnApply(self, theme)
	self.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -padding, footerHeight + padding)

	local inset = self.box:GetInset()
	self.footer:ClearAllPoints()
	self.footer:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", inset, footerHeight)
	self.footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
	local anchor
	for _, key in ipairs(BUTTONS) do
		local button = self.buttons[key]
		if button then
			button:ClearAllPoints()
			if anchor then
				button:SetPoint("RIGHT", anchor:GetFrame(), "LEFT", -self.context:Spacing("md"), 0)
			else
				button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -padding, padding)
			end
			anchor = button
		end
	end
end

function Modal:Open()
	self.open = true
	if self.scrim then
		Motion.Show(self.scrim)
		self.scrim:Raise()
	end
	Motion.Show(self.frame, AWAY)
	self.frame:Raise()
	-- Over its scrim, whatever the other dialogs' levels left it at.
	local scrimLevel = self.scrim and self.scrim:GetFrameLevel()
	if scrimLevel and self.frame:GetFrameLevel() <= scrimLevel then self.frame:SetFrameLevel(scrimLevel + 1) end
end

function Modal:Close()
	if not self.open then return end
	self.open = false
	Motion.Hide(self.context, self.frame, AWAY)
	if self.scrim then Motion.Hide(self.context, self.scrim) end
	if self.onClosed then self.onClosed(self) end
end

-- False from the moment it starts to close.
function Modal:IsOpen()
	return self.open == true
end

function Modal:GetButton(key)
	return self.buttons[key]
end

function Modal:OnRelease()
	Panel.OnRelease(self)
	for _, button in pairs(self.buttons) do button:Release() end
	if self.paragraph then self.paragraph:Release() end
	if self.scrim then
		self.scrim:SetScript("OnClick", nil)
		self.scrim:Hide()
	end
	self.onClosed = nil
end

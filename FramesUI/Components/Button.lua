local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A push button in the tooltip border.

	UI:Button(parent, {
		text = "Post",
		variant = "primary",     -- "default", "primary" or "ghost"
		size = "md",             -- "sm", "md", "lg": the theme's control heights
		icon = 134400,           -- optional, a texture path or file ID, left of the text
		glyph = "chevron",       -- or a glyph of Art/Icons.tga, in the text's colour
		width = 120,             -- optional; otherwise it fits the text
		onClick = function(button, mouseButton) end,
		tooltip = "Posts the selected auctions", tooltipText = "...",
	})

States: hover, pressed, selected (SetSelected: a toggle or the current
page), disabled (SetEnabled). Colours come from theme.buttons[variant][state].
Hover adds unit-frames' mouseover wash; a state's glow token in the theme
adds a glow around the border (selected default and primary buttons).
]]
local Motion = FUI.Motion
local Pixel = FUI.Pixel
local State = FUI.State

local Button = FUI.Widget:Extend("Button")

local PADDING, ICON_GAP, MIN_WIDTH = 12, 6, 48

function Button:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame:RegisterForClicks("LeftButtonUp")
	self.box = self.context:Box(frame, {
		corners = opts.corners, fill = "surface", shadow = false,
		shine = opts.shine ~= false, halo = opts.halo or "outer",
	})
	self.wash = FUI.Highlight.Wash(self.box)
	if opts.glyph then
		self.icon = frame:CreateTexture(nil, "ARTWORK")
		FUI.Pieces.SetIcon(self.icon, opts.glyph)
	elseif opts.icon then
		self.icon = frame:CreateTexture(nil, "ARTWORK")
		self.icon:SetTexture(opts.icon)
		self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	self.text = frame:CreateFontString(nil, "OVERLAY")
	self.text:SetWordWrap(false)
	self.text:SetFont(self.context:Font("label"))
	self.text:SetText(opts.text or "")
	State.Track(self, frame)
	frame:SetScript("OnClick", function(_, mouseButton)
		if self.state.disabled then return end
		if self.opts.onClick then self.opts.onClick(self, mouseButton) end
	end)
	FUI.Widget.AttachTooltip(frame, opts.tooltip, opts.tooltipText)
	if opts.disabled then frame:Disable() end
	-- A font loaded for the first time measures its text a frame late.
	frame:HookScript("OnShow", function()
		if not self.released then self:Apply() end
	end)
end

function Button:GetVariant()
	return self.opts.variant or "default"
end

-- The theme's height for the size, and never less than two border sizes.
function Button:ControlHeight()
	local border = self.box:GetMetrics()
	return math.max(self.opts.height or self.context.theme.controls[self.opts.size or "md"], 2 * border)
end

function Button:OnApply(theme)
	local frame, height = self.frame, self:ControlHeight()
	self.text:SetFont(self.context:Font(self.opts.size == "sm" and "small" or "label"))
	local iconSize = height - 2 * (self.box:GetInset() + 4)
	local content = FUI.Widget.TextWidth(self.text)
	if self.icon then
		self.icon:SetSize(iconSize, iconSize)
		content = content + iconSize + ((self.opts.text or "") ~= "" and ICON_GAP or 0)
	end
	local width = self.opts.width or math.max(MIN_WIDTH, Pixel.Snap(frame, content + 2 * PADDING))
	frame:SetSize(width, height)
	FUI.Highlight.PlaceWash(self.wash, self.box)
	self:LayoutContent(0)
end

-- Centres icon and text, nudged down by `offset` while pressed.
function Button:LayoutContent(offset)
	self.text:ClearAllPoints()
	if self.icon then
		self.icon:ClearAllPoints()
		if (self.opts.text or "") == "" then
			self.icon:SetPoint("CENTER", self.frame, "CENTER", 0, -offset)
			return
		end
		local width = self.icon:GetWidth() + ICON_GAP + FUI.Widget.TextWidth(self.text)
		self.icon:SetPoint("LEFT", self.frame, "CENTER", -width / 2, -offset)
		self.text:SetPoint("LEFT", self.icon, "RIGHT", ICON_GAP, 0)
	else
		self.text:SetPoint("CENTER", self.frame, "CENTER", 0, -offset)
	end
end

function Button:ApplyState()
	local styles = self.context.theme.buttons[self:GetVariant()]
	local style = styles[self:GetStateName(styles)] or styles.normal
	self.box:SetColors(style.fill, style.border)
	local state = self.state
	FUI.Highlight.SetWash(self.context, self.wash, state.hover and not state.pressed and not state.disabled)
	self:SetGlow(style.glow ~= nil, style.glow)
	Motion.Color(self.context, self.text, "text", self.context:Color(style.text), function(r, g, b, a)
		self.text:SetTextColor(r, g, b, a)
	end)
	if self.opts.glyph then
		Motion.Color(self.context, self.icon, "glyph", self.context:Color(style.text), function(r, g, b, a)
			self.icon:SetVertexColor(r, g, b, a)
		end)
	elseif self.icon then
		self.icon:SetDesaturated(self.state.disabled == true)
		self.icon:SetAlpha(self.state.disabled and 0.5 or 1)
	end
	self:LayoutContent(self.state.pressed and 1 or 0)
end

function Button:SetText(text)
	self.opts.text = text
	self.text:SetText(text or "")
	self:Apply()
end

function Button:GetText()
	return self.opts.text
end

function Button:SetVariant(variant)
	self.opts.variant = variant
	self:ApplyState()
end

function Button:OnRelease()
	self.box:Release()
	self.opts.onClick = nil
end

--[[
A square button with only an icon.

	UI:IconButton(parent, { icon = "Interface\\Buttons\\UI-StopButton", tooltip = "Close", variant = "ghost" })

iconSize sets the icon's size inside the button; crop = false shows the
whole texture (button art rather than an item icon).
]]
local IconButton = Button:Extend("IconButton")

function IconButton:OnCreate(parent, opts)
	opts.text = nil
	Button.OnCreate(self, parent, opts)
	if opts.crop == false and self.icon and not opts.glyph then self.icon:SetTexCoord(0, 1, 0, 1) end
end

function IconButton:OnApply(theme)
	local height = self:ControlHeight()
	self.text:SetFont(self.context:Font("label"))
	self.frame:SetSize(height, height)
	FUI.Highlight.PlaceWash(self.wash, self.box)
	if self.icon then
		-- A glyph fills about 60% of its cell, so it gets the whole inside.
		local margin = self.opts.glyph and 0 or 2
		local size = self.opts.iconSize or (height - 2 * (self.box:GetInset() + margin))
		self.icon:SetSize(size, size)
	end
	self:LayoutContent(0)
end

--[[
The small close button of a card or window: a chamfered box with a cross,
as on Blizzard's toasts.

	local close = UI:CloseButton(panel:GetFrame(), { target = panel:GetFrame() })
	close:SetPoint("TOPRIGHT", -5, -5)

It hides `target`, or calls onClick instead. Panels make one with
closable = true.
]]
local CloseButton = IconButton:Extend("CloseButton")

function CloseButton:OnCreate(parent, opts)
	opts.glyph = opts.glyph or "close"
	opts.variant = opts.variant or "close"
	opts.size = opts.size or "xs"
	if not opts.onClick then
		local target = opts.target or parent
		opts.onClick = function() target:Hide() end
	end
	IconButton.OnCreate(self, parent, opts)
end

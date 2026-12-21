local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A push button in the tooltip border.

	UI:Button(parent, {
		text = "Post",
		hoverHalo = { beamEdge = "topBottom", intensity = 0.45 }, -- replaces the wash
		-- Use "left", "right", "top" or "bottom" for a single beam.
		-- For all edges use { style = "edge" or "wide", intensity = 0.2 }
		variant = "primary",     -- "primary" (solid), "secondary" (outlined, the default), "tertiary"
		                         -- (a hyperlink) or "tab" (a side tab, in its panel's colours)
		size = "md",             -- "sm", "md", "lg", "xl": the theme's control heights
		icon = 134400,           -- optional, a texture path or file ID, left of the text
		glyph = "chevron",       -- or a glyph of Art/Icons.tga, in the text's colour
		symbol = "settings",     -- or a baked symbol of Art/Symbols.tga; finish = "plain" takes the text's colour
		width = 120,             -- optional; otherwise it fits the text
		onClick = function(button, mouseButton) end,
		tooltip = "Posts the selected auctions", tooltipText = "...",
	})

corners and open shape its box (see Box; button.box:SetShape changes it),
shadow gives it one ("inner" or "outer"), as a side tab on a panel needs.
States: hover, pressed, selected (SetSelected: a toggle or the current
page), disabled (SetEnabled). The border casts a soft inner shadow
(inset = false turns it off); bevel = true shades the fill lighter at the
top. Colours come from theme.buttons[variant][state].
Hover adds unit-frames' mouseover wash; a state's glow token in the theme
adds a glow around the border (selected secondary and primary buttons).
A tertiary button draws no box: its accent label fits its width and is
underlined on hover. The older names still work: "default" is secondary,
"ghost" tertiary (an IconButton's "ghost" is "icon").
]]
local Motion = FUI.Motion
local Pixel = FUI.Pixel
local State = FUI.State

local Button = FUI.Widget:Extend("Button")

local PADDING, ICON_GAP, MIN_WIDTH = 12, 6, 48
-- Older variant names.
local ALIASES = { default = "secondary", ghost = "tertiary" }

-- A button's box options from its own (ButtonSkin shares them).
function Button.BoxOptions(opts)
	return {
		corners = opts.corners, open = opts.open, fill = "surface", shadow = opts.shadow or false,
		shine = opts.shine ~= false, halo = opts.halo or "outer",
		inset = opts.inset ~= false, bevel = opts.bevel, instant = opts.instant,
	}
end

function Button:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame:RegisterForClicks("LeftButtonUp")
	local boxOpts = Button.BoxOptions(opts)
	boxOpts.hoverHalo = opts.hoverHalo
	self.box = self.context:Box(frame, boxOpts)
	if opts.hoverHalo then
		frame:HookScript("OnHide", function()
			self.state.pressed = false
			self:SetState("hover", false)
		end)
	end
	self.wash = FUI.Highlight.Wash(self.box)
	-- Glyphs and plain symbols are white and take the text's colour.
	self.tinted = opts.glyph ~= nil or (opts.symbol ~= nil and opts.finish == "plain")
	if opts.glyph then
		self.icon = frame:CreateTexture(nil, "ARTWORK")
		FUI.Pieces.SetIcon(self.icon, opts.glyph)
	elseif opts.symbol then
		self.icon = frame:CreateTexture(nil, "ARTWORK")
		FUI.Pieces.SetSymbol(self.icon, opts.symbol, opts.finish)
	elseif opts.icon then
		self.icon = frame:CreateTexture(nil, "ARTWORK")
		self.icon:SetTexture(opts.icon)
		self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	self.text = frame:CreateFontString(nil, "OVERLAY")
	self.text:SetWordWrap(false)
	self.text:SetFont(self.context:Font("label"))
	self.text:SetText(opts.text or "")
	self:Upgrade()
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

-- Makes what the button lacks: the underline for a new button, and for one
-- an older copy built (Finish.lua). A tertiary button's line under its
-- label, one pixel tall (OnApply).
function Button:Upgrade()
	if self.underline then return end
	self.underline = self.frame:CreateTexture(nil, "OVERLAY")
	self.underline:SetColorTexture(1, 1, 1, 1)
	self.underline:SetPoint("TOPLEFT", self.text, "BOTTOMLEFT", 0, -1)
	self.underline:SetPoint("TOPRIGHT", self.text, "BOTTOMRIGHT", 0, -1)
	self.underline:Hide()
end

function Button:GetVariant()
	local variant = self.opts.variant or "secondary"
	return ALIASES[variant] or variant
end

-- The theme's styles for a button widget's variant. A theme an older copy
-- built has no newer names: its widgets fall back to the name they were given.
function Button.Styles(widget)
	local buttons = widget.context.theme.buttons
	return buttons[widget:GetVariant()] or buttons[widget.opts.variant or "default"] or buttons.default
end

-- Whether the variant draws no box.
function Button:IsBare()
	return Button.Styles(self).bare == true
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
	local padding = self:IsBare() and 0 or PADDING
	local width = self.opts.width or math.max(padding > 0 and MIN_WIDTH or 0, Pixel.Snap(frame, content + 2 * padding))
	frame:SetSize(width, height)
	self.underline:SetHeight(Pixel.Unit(frame))
	FUI.Highlight.PlaceWash(self.wash, self.box)
	self:LayoutContent(0)
	self:MeasureLater(FUI.Widget.Unmeasured(self.text))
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

--[[
Colours the box, wash, glow and label (a FontString, or nil) of a button
widget for its variant and state, and returns the style
(theme.buttons[variant][state]). ButtonSkin shares it.
]]
-- label or texture -> its colour writer, made once: a state change allocates nothing.
local textWriters, glyphWriters = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })

local function TextWriter(label)
	local write = textWriters[label]
	if not write then
		write = function(r, g, b, a) label:SetTextColor(r, g, b, a) end
		textWriters[label] = write
	end
	return write
end

local function GlyphWriter(icon)
	local write = glyphWriters[icon]
	if not write then
		write = function(r, g, b, a) icon:SetVertexColor(r, g, b, a) end
		glyphWriters[icon] = write
	end
	return write
end

function Button.ApplyStyle(widget, label)
	local styles = Button.Styles(widget)
	local style = styles[widget:GetStateName(styles)] or styles.normal
	local bare = styles.bare == true
	widget.box:SetShown(not bare)
	if not bare then widget.box:SetColors(style.fill, style.border) end
	local state = widget.state
	local hovered = state.hover and not state.pressed and not state.disabled and not bare
	if widget.box.opts.hoverHalo then
		widget.box:SetHoverHalo(hovered)
	else
		FUI.Highlight.SetWash(widget.context, widget.wash, hovered, nil, widget.opts.instant)
	end
	widget:SetGlow(not bare and style.glow ~= nil, style.glow)
	if label then
		Motion.Color(widget.context, label, "text", widget.context:Color(style.text), TextWriter(label))
	end
	return style
end

function Button:ApplyState()
	local style = Button.ApplyStyle(self, self.text)
	self.underline:SetShown(style.underline == true)
	if style.underline then
		Motion.Color(self.context, self.underline, "underline", self.context:Color(style.text), GlyphWriter(self.underline))
	end
	if self.tinted then
		Motion.Color(self.context, self.icon, "glyph", self.context:Color(style.text), GlyphWriter(self.icon))
	elseif self.icon then
		self.icon:SetDesaturated(self.state.disabled == true)
		-- An icon variant shades the icon; the others keep its own colours.
		if self:IsBare() then
			self.shaded = true
			Motion.Color(self.context, self.icon, "glyph", self.context:Color(style.text), GlyphWriter(self.icon))
		else
			if self.shaded then
				self.shaded = nil
				self.icon:SetVertexColor(1, 1, 1)
			end
			self.icon:SetAlpha(self.state.disabled and 0.5 or 1)
		end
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
	self:Apply()
end

function Button:OnRelease()
	self.box:Release()
	self.opts.onClick = nil
end

--[[
A square button with only an icon.

	UI:IconButton(parent, { symbol = "settings", finish = "plain", tooltip = "Settings", variant = "icon" })

iconSize sets the icon's size inside the button; crop = false shows the
whole texture (button art rather than an item icon). variant = "icon" draws
no box: only the icon's colour changes on hover (a glyph or plain symbol
takes the text token, other icons are shaded by it).
]]
local IconButton = Button:Extend("IconButton")

function IconButton:GetVariant()
	local variant = Button.GetVariant(self)
	return variant == "tertiary" and "icon" or variant
end

function IconButton:OnCreate(parent, opts)
	opts.text = nil
	Button.OnCreate(self, parent, opts)
	if opts.crop == false and self.icon and not opts.glyph and not opts.symbol then self.icon:SetTexCoord(0, 1, 0, 1) end
end

function IconButton:OnApply(theme)
	local height = self:ControlHeight()
	self.text:SetFont(self.context:Font("label"))
	self.frame:SetSize(height, height)
	FUI.Highlight.PlaceWash(self.wash, self.box)
	if self.icon then
		-- A glyph or symbol fills only part of its cell, so it gets the whole inside.
		local margin = (self.opts.glyph or self.opts.symbol) and 0 or 2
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

--[[
A close button cut into a card's top-right corner, as on Blizzard's toasts:
a rail down from the card's top edge turns into a rail across to its right
wall, and the square they fence off is the button, with the cross in it.
The card's own top edge and wall are the square's other two sides.

	UI:CornerClose(card, { target = card })

host is the card's frame, which has a Box (a Panel's frame does). The
square is the theme's xs control size. Panels make one with closable = true
when they have no header.
]]
local CornerClose = FUI.Widget:Extend("CornerClose")

function CornerClose:OnCreate(host, opts)
	self.host = host
	local frame = CreateFrame("Button", nil, host)
	self.frame = frame
	frame:RegisterForClicks("LeftButtonUp")
	local function Anchor() return { host, "TOPRIGHT", 0, 0 } end
	self.down = self.context:Rail(host, {
		axis = "v", from = Anchor(), to = Anchor(), ends = { "tee", "none" }, bases = { 3, 3 }, shadow = "inner",
	})
	self.across = self.context:Rail(host, {
		axis = "h", from = Anchor(), to = Anchor(), ends = { "none", "tee" }, bases = { 3, 12 }, shadow = "inner",
	})
	self.turn = self.context:Piece(host, { name = "turn.ne.chamfer", at = Anchor(), shadow = "inner" })
	-- The square's own grey, under the rails' lines (they draw above, on the
	-- card's overlay).
	self.fill = frame:CreateTexture(nil, "BACKGROUND")
	self.fill:SetColorTexture(1, 1, 1, 1)
	self.glyph = frame:CreateTexture(nil, "ARTWORK")
	FUI.Pieces.SetIcon(self.glyph, "close")
	self.glyph:SetPoint("CENTER")
	if not opts.onClick then
		local target = opts.target or host
		opts.onClick = function() target:Hide() end
	end
	State.Track(self, frame)
	frame:SetScript("OnClick", function(_, mouseButton)
		if not self.state.disabled and self.opts.onClick then self.opts.onClick(self, mouseButton) end
	end)
	FUI.Widget.AttachTooltip(frame, opts.tooltip, opts.tooltipText)
end

--[[
The square's inside is side x side. Its rails' lines sit 2.5 texels inside
their strips, so the rail down starts side + 5 texels left of the card's
right edge, and the rail across starts side below its top.
]]
function CornerClose:OnApply(theme)
	local host = self.host
	local size, texel = FUI.Pieces.Metrics(host, theme.border.size)
	local side = self.opts.size or theme.controls.xs
	local width, height = side + 5 * texel, side
	self.down.opts.from = { host, "TOPRIGHT", -width, 0 }
	self.down.opts.to = { host, "TOPRIGHT", -width, -height }
	self.across.opts.from = { host, "TOPRIGHT", -width + size, -height }
	self.across.opts.to = { host, "TOPRIGHT", 0, -height }
	self.turn.opts.at = { host, "TOPRIGHT", -width, -height }
	self.down:Apply()
	self.across:Apply()
	self.turn:Apply()
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", host, "TOPRIGHT", -width + 3 * texel, -3 * texel)
	self.frame:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -3 * texel, -height - 2 * texel)
	-- The fill reaches the lines' centres; the lines and their halo cover its edge.
	self.fill:ClearAllPoints()
	self.fill:SetPoint("TOPLEFT", host, "TOPRIGHT", -width + 2.5 * texel, -2.5 * texel)
	self.fill:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -2.5 * texel, -height - 2.5 * texel)
	self.glyph:SetSize(side, side)
end

function CornerClose:ApplyState()
	local styles = self.context.theme.buttons.close
	local style = styles[self:GetStateName(styles)] or styles.normal
	Motion.Color(self.context, self.glyph, "glyph", self.context:Color(style.text), GlyphWriter(self.glyph))
	Motion.Color(self.context, self.fill, "fill", self.context:Color(style.fill), GlyphWriter(self.fill))
end

function CornerClose:OnRelease()
	self.down:Release()
	self.across:Release()
	self.turn:Release()
	self.opts.onClick = nil
end

--[[
FramesUI's button look on a button another addon or Blizzard made, such as
a UIPanelButtonTemplate:

	local skin = UI:ButtonSkin(TradeFrameTradeButton, { variant = "primary" })
	skin:SetVariant("secondary")
	skin:Release()                 -- the stock look again

The button stays its owner's: its scripts, clicks, label, tooltip and other
regions (TradeFrameTradeButton's WarningIcon) are left alone. The skin hides
only the stock art, by alpha: the template's Left, Middle and Right and the
button's normal, pushed, disabled and highlight textures. Blizzard's
handlers keep swapping their files underneath.

Options: variant, corners, open, shadow, inset and bevel as on Button.
size or height sets the button's height to that control height; without
them it keeps its own (a box under two cells, as the template's 22, draws
thin). width sets its width. Both are blocked in combat on a protected
button.

States follow the button: hover and pressed from its mouse scripts, disabled
from IsEnabled, OnEnable and OnDisable, so the owner's SetEnabled restyles it.
The label keeps its font objects; the skin colours it with the variant's
text colour on every state change.

Hooks can't be removed, so each button gets them once: styling it again
(also after Release, also from another addon's context) restyles the same
skin with the new options, on the same box and wash.
]]
local ButtonSkin = FUI.Widget:Extend("ButtonSkin")

-- button -> its skin.
local skins = setmetatable({}, { __mode = "k" })
local STOCK_KEYS = { "Left", "Middle", "Right" }
local STOCK_GETTERS = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }

ButtonSkin.GetVariant = Button.GetVariant
ButtonSkin.ControlHeight = Button.ControlHeight

function ButtonSkin:SetVariant(variant)
	self.opts.variant = variant
	if not self.released then self:ApplyState() end
end

function ButtonSkin:New(context, button, opts)
	local skin = skins[button]
	if skin then
		skin:Restyle(context, opts)
		return skin
	end
	skin = FUI.Widget.New(self, context, button, opts)
	skins[button] = skin
	return skin
end

function ButtonSkin:OnCreate(button, opts)
	self.frame = button
	self.stock = {}
	self.box = self.context:Box(button, Button.BoxOptions(opts))
	self.wash = FUI.Highlight.Wash(self.box)
	local label = button:GetFontString()
	if label and label.GetTextColor then self.labelColor = { label:GetTextColor() } end
	self:ReadState()
	State.Track(self, button)
	button:HookScript("OnEnable", function() self:SetState("disabled", false) end)
	button:HookScript("OnDisable", function()
		self.state.pressed = false
		self:SetState("disabled", true)
	end)
	-- A mouse up missed while hidden leaves no pressed state behind.
	button:HookScript("OnShow", function()
		self.state.pressed = false
		if not self.released then self:Apply() end
	end)
	-- The owner resizes it: the box turns thin or back.
	button:HookScript("OnSizeChanged", function()
		if not self.released and not self.applying then self:Apply() end
	end)
end

-- Disabled from the button itself; hover and pressed start clear.
function ButtonSkin:ReadState()
	local button = self.frame
	self.state.hover, self.state.pressed = false, false
	self.state.disabled = button.IsEnabled ~= nil and not button:IsEnabled()
end

-- Hides a stock region by alpha, remembering the alpha it had.
local function HideStock(skin, region)
	if not region or not region.SetAlpha then return end
	if skin.stock[region] == nil then skin.stock[region] = region:GetAlpha() end
	region:SetAlpha(0)
end

function ButtonSkin:OnApply(theme)
	local button = self.frame
	if self.opts.size or self.opts.height then button:SetHeight(self:ControlHeight()) end
	if self.opts.width then button:SetWidth(self.opts.width) end
	local thin = (button:GetHeight() or 0) < 2 * self.box:GetMetrics()
	if thin ~= (self.box.opts.thin == true) then
		self.box.opts.thin = thin
		self.box:Apply()
	end
	FUI.Highlight.PlaceWash(self.wash, self.box)
	for _, key in ipairs(STOCK_KEYS) do HideStock(self, button[key]) end
	for _, getter in ipairs(STOCK_GETTERS) do
		if button[getter] then HideStock(self, button[getter](button)) end
	end
end

function ButtonSkin:ApplyState()
	Button.ApplyStyle(self, self.frame:GetFontString())
end

-- Styles the button again with new options, from `context`.
function ButtonSkin:Restyle(context, opts)
	local box = self.box
	if context ~= self.context then
		self.context:Unregister(self)
		self.context:Unregister(box)
		self.context, box.context = context, context
	end
	self.opts = opts or {}
	box.opts = Button.BoxOptions(self.opts)
	self.released = nil
	context:Register(box)
	context:Register(self)
	box:SetShown(true)
	box:Apply()
	self.wash:Show()
	self:ReadState()
	self:Apply()
end

-- The stock look again: the box and wash hide, the stock art and the
-- label's colour come back. The hooks stay and do nothing until restyled.
function ButtonSkin:Release()
	if self.released then return end
	self.released = true
	self.context:Unregister(self)
	self.context:Unregister(self.box)
	self.box:SetShown(false)
	self.wash:Hide()
	for region, alpha in pairs(self.stock) do region:SetAlpha(alpha) end
	self.stock = {}
	local label = self.frame:GetFontString()
	if label and self.labelColor then
		-- Instant, so a colour still moving stops here.
		Motion.Color(self.context, label, "text", self.labelColor, function(r, g, b, a)
			label:SetTextColor(r, g, b, a)
		end, true)
	end
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
An icon in a border: items, spells, currencies.

	local icon = UI:Icon(parent, { texture = 134400, size = 36, count = 20 })
	icon:SetBorderColor({ 0.64, 0.21, 0.93, 1 })   -- e.g. an item quality colour

corners: "chamfer" (default, the tooltip border's cut corners) or
"sharp"; border = false draws the icon alone. Icons of game things
(items, spells, quests) keep the chamfered border wherever they show: in
lists, menus and tooltips alike. The border needs two cells (about 20 UI
units at 1080p): smaller icons overlap their corners.

symbol shows a baked symbol of Art/Symbols.tga instead of a texture, in
finish "gold" (default) or "plain"; color tints it with a theme token (for
"plain"). The symbol's cell has a margin for its shadow, so its glyph is
about 0.8 of the size.

	local gear = UI:Icon(parent, { symbol = "settings", size = 20, border = false }) The border's lines go over the icon's edge, as on item buttons.
highlight = true lightens it under the mouse; icon:SetGlow(true, token)
marks it (a proc, a new item).

instant = true: the hover wash, colours and glow jump, never animate (as
Box's instant; for icons on unit frames).

overlay = false draws the border on the icon's own frame, with no overlay
frame (see Box): one frame less per icon, for rows of auras. Only for an
icon with no child frames: a cooldown swipe on it would cover the border.

tooltip shows GameTooltip on hover (see Widget.ShowTooltip):

	UI:Icon(parent, { texture = icon, tooltip = { hyperlink = link } })
	UI:Icon(parent, { texture = icon, tooltip = { itemID = 6948 }, tooltipAnchor = "ANCHOR_LEFT" })
	icon:SetTooltip(function(tooltip) tooltip:SetText("Hearthstone") end)
	icon:SetTooltip(nil)                       -- none
]]
local Icon = FUI.Widget:Extend("Icon")

local CROP = 0.07

-- compact = true: the chamfered look alone, cheap enough for list rows (see below).
function Icon:New(context, parent, opts)
	if opts and opts.compact then return Icon.Compact:New(context, parent, opts) end
	return FUI.Widget.New(self, context, parent, opts)
end

function Icon:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.texture = frame:CreateTexture(nil, "BACKGROUND")
	self.texture:SetDrawLayer("BACKGROUND", 0)
	if opts.symbol then
		self:SetSymbol(opts.symbol, opts.finish)
	else
		self:SetTexture(opts.texture)
	end
	if opts.border ~= false then
		self.box = self.context:Box(frame, {
			corners = opts.corners or "chamfer",
			fill = false,
			shadow = opts.shadow or false,
			border = opts.borderColor or "border",
			overlay = opts.overlay,
			instant = opts.instant,
		})
	end
	if opts.highlight and self.box then
		self.wash = FUI.Highlight.Wash(self.box)
		self.wash:SetDrawLayer("ARTWORK", 7)
		frame:EnableMouse(true)
		FUI.State.Track(self, frame)
	end
	-- Under the border's layers, which a flat border draws on this frame too.
	self.count = frame:CreateFontString(nil, "OVERLAY")
	self.count:SetDrawLayer("OVERLAY", -5)
	self.count:SetPoint("BOTTOMRIGHT", -4, 4)
	self.count:SetFont(self.context:Font("label"))
	self:SetCount(opts.count)
	if opts.tooltip then self:SetTooltip(opts.tooltip) end
end

-- A tooltip spec (see Widget.ShowTooltip), or nil for none. The first one
-- turns the mouse on.
function Icon:SetTooltip(spec)
	self.tooltip = spec
	if spec and not self.tooltipAttached then
		self.tooltipAttached = true
		FUI.Widget.AttachGameTooltip(self.frame, self)
	end
end

function Icon:GetTooltip()
	return self.tooltip
end

function Icon:OnApply(theme)
	local size = self.opts.size or 36
	self.frame:SetSize(size, size)
	local inset = self.box and self.box:GetInset() or 0
	self.texture:ClearAllPoints()
	self.texture:SetPoint("TOPLEFT", inset, -inset)
	self.texture:SetPoint("BOTTOMRIGHT", -inset, inset)
	if self.wash then FUI.Highlight.PlaceWash(self.wash, self.box) end
	self:ApplyCount()
end

-- The count's font: a third of the icon, outlined, in the heading colour.
function Icon:ApplyCount()
	local file, _, flags = self.context:Font("label")
	self.count:SetFont(file, math.max(10, math.floor((self.opts.size or 36) / 3)), flags == "" and "OUTLINE" or flags)
	self.count:SetTextColor(self.context:ColorRGBA("heading"))
end

--[[
A texture has one alpha: SetVertexColor's alpha and SetAlpha write the same
value, the last call wins (FUL-49 lab). opts.color's alpha and the disabled
dim therefore go into one vertex alpha; without opts.color, SetAlpha.
]]
local function DimTexture(icon)
	local dim = icon.state.disabled and 0.5 or 1
	if icon.opts.color then
		local r, g, b, a = icon.context:ColorRGBA(icon.opts.color)
		icon.texture:SetVertexColor(r, g, b, (a or 1) * dim)
	else
		icon.texture:SetAlpha(dim)
	end
end

function Icon:ApplyState()
	self.texture:SetDesaturated(self.state.disabled == true)
	DimTexture(self)
	if self.wash then FUI.Highlight.SetWash(self.context, self.wash, self.state.hover and not self.state.disabled, nil, self.opts.instant) end
end

function Icon:SetTexture(texture)
	self.texture:SetTexture(texture or 134400)
	self.texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
end

function Icon:SetSymbol(name, finish)
	FUI.Pieces.SetSymbol(self.texture, name, finish)
end

-- A count in the corner; nil or 1 shows none.
function Icon:SetCount(count)
	self.count:SetText((count and count ~= 1) and tostring(count) or "")
end

function Icon:SetBorderColor(token)
	if self.box then self.box:SetColors(nil, token) end
end

function Icon:OnRelease()
	self.tooltip = nil
	if self.box then self.box:Release() end
end

local CompactBorder = FUI.Widgets.CompactBorder
local TEXELS = 14

--[[
compact = true: the chamfered look alone, cheap enough for every row of a
list. It draws the icon, cropped and inset as an Icon's, and a
CompactBorder on its own frame: the four chamfered corners of an Icon's
border (Rails.tga pieces, halo on both sides), with no Box, overlay frame
or Motion tables. Each corner shows only its quarter of the icon, so up
to two border cells the corners meet without overlapping; a bigger icon
adds the four edges between them. It has no highlight, glow or other
corners; its border colour changes at once.

	local icon = UI:Icon(row, {
		compact = true,
		size = 16,
		borderSize = UI:BorderSize(list:GetFrame()),   -- measured once per list; else once per icon
		texture = 134400,
		count = 5,                                     -- the count's font string is made only when shown
		tooltip = { itemID = 6948 },
	})
	icon:SetBorderColor({ 0.64, 0.21, 0.93, 1 })
	icon.texture:SetDesaturated(true)               -- the icon's texture, to tint as you like

SetTexture, SetSymbol, SetCount, SetBorderColor, SetTooltip, SetEnabled
and the Widget methods work as on an Icon. size: at least 16 texels (about
11 units at 1080p), or the chamfer's cut is cropped away.

Client calls (the specs count them): making one costs CreateFrame and 30
calls (a full Icon about 100), one more without borderSize, 5 more with a
count, 3 more with a tooltip, 24 more over two cells. SetTexture costs 2,
SetBorderColor 4, SetCount 1 (5 the first time a count shows).
]]
local Compact = FUI.Class.Extend(Icon, "CompactIcon")
Icon.Compact = Compact

local function Enter(frame)
	local icon = frame.icon
	FUI.Widget.ShowTooltip(frame, icon.tooltip, icon, icon.opts.tooltipAnchor)
end

local function Leave(frame)
	if frame.icon.tooltip then GameTooltip:Hide() end
end

-- Like Widget:New, without Apply and RaiseAbove: OnCreate draws it all,
-- and it lifts no frames of its own.
function Compact:New(context, parent, opts)
	local icon = setmetatable({ context = context, opts = opts or {}, state = {} }, self)
	icon.state.disabled = icon.opts.disabled == true
	icon:OnCreate(parent, icon.opts)
	context:Register(icon)
	return icon
end

function Compact:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame.icon = self
	local size = opts.size or 36
	local cell = opts.borderSize or self.context:BorderSize(parent)
	frame:SetSize(size, size)
	local inset = self.context.theme.border.inset * cell / TEXELS
	self.texture = frame:CreateTexture(nil, "BACKGROUND")
	self.texture:SetPoint("TOPLEFT", inset, -inset)
	self.texture:SetPoint("BOTTOMRIGHT", -inset, inset)
	if opts.symbol then
		self:SetSymbol(opts.symbol, opts.finish)
	else
		self:SetTexture(opts.texture)
	end
	self.borderToken = opts.borderColor or "border"
	self.border = CompactBorder:New(self.context, frame, { size = size, borderSize = cell, color = self.borderToken })
	self.corners, self.edges = self.border.corners, self.border.edges
	self:ApplyTexture()
	self:SetCount(opts.count)
	if opts.tooltip then self:SetTooltip(opts.tooltip) end
end

-- A theme change: the count's font, then ApplyState.
function Compact:OnApply()
	if self.count then self:ApplyCount() end
end

function Compact:ApplyBorder()
	self.border:ApplyColor(self.borderToken)
end

function Compact:ApplyState()
	self:ApplyBorder()
	self:ApplyTexture()
end

-- Leaves the texture's tint alone unless it is or was disabled, or opts.color
-- tints it: the caller may tint it (icon.texture).
function Compact:ApplyTexture()
	if self.state.disabled or self.dimmed then
		self.dimmed = self.state.disabled
		self.texture:SetDesaturated(self.state.disabled == true)
		DimTexture(self)
	elseif self.opts.color then
		DimTexture(self)
	end
end

-- Under the corners, as an Icon's count is under its border.
function Compact:SetCount(count)
	local text = (count and count ~= 1) and tostring(count) or ""
	if not self.count then
		if text == "" then return end
		self.count = self.frame:CreateFontString(nil, "ARTWORK")
		self.count:SetPoint("BOTTOMRIGHT", -4, 4)
		self:ApplyCount()
	end
	self.count:SetText(text)
end

function Compact:SetBorderColor(token)
	if not token or token == self.borderToken then return end
	self.borderToken = token
	self:ApplyBorder()
end

-- As Icon:SetTooltip, with handlers shared by every compact icon.
function Compact:SetTooltip(spec)
	self.tooltip = spec
	if spec and not self.tooltipAttached then
		self.tooltipAttached = true
		self.frame:EnableMouse(true)
		self.frame:HookScript("OnEnter", Enter)
		self.frame:HookScript("OnLeave", Leave)
	end
end

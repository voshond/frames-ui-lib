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

--[[
The compact border on a caller's frame: an Icon.Compact's four chamfered
corners (and its edges above two cells), for a frame the library must not
size or measure, such as a native aura button. It makes no frame, never
calls SetSize on a frame, and never measures: the caller gives the size
and borderSize (UI:BorderSize, measured out of combat).

	local border = UI:CompactBorder(button.ufCover, {
		anchor = button,                 -- the region the pieces line up with (default: the holder)
		size = 24,                       -- or width = 24, height = 18
		borderSize = cell,               -- required: the border never measures
		color = "border",                -- the lines' first colour: a token or { r, g, b, a }
		tint = false,                    -- after setup the library never touches the pieces
		glow = "accent",                 -- optional glow pieces, blended ADD: a token, a colour or true
		fill = "panel",                  -- optional fill inside the inset
	})
	local lines, glows, fill = border:GetTextures()  -- e.g. for the engine's dispel tint
	border:Resize(32, 32)            -- a new size on the same pieces (and borderSize, after a scale change)

The holder holds the pieces: give it the frame that must draw them, such
as a cover above a cooldown swipe. Lines draw on its OVERLAY layer (or
opts.layer), glow on ARTWORK, the fill on BACKGROUND. Up to two cells the
four corners meet without overlapping; a side longer than two cells adds
its two edges.

tint = false hands the pieces to the caller (the engine's PreserveAsset
tint, say): the border sets their art, points and first colour once, and
afterwards never calls SetVertexColor, Show or Hide on them; ApplyColor,
SetColor, SetColorRGBA, SetGlowColor and SetShown then raise an error.
Toggle the holder instead. Otherwise those restyle it; it follows no theme
change on its own: its owner calls ApplyColor.
]]
local CompactBorder = FUI.Class:Extend("CompactBorder")
FUI.Widgets.CompactBorder = CompactBorder

local TEXELS = 14
-- Each corner: its piece, its point, and whether its quarter starts from
-- the cell's right and bottom texels.
local CORNERS = {
	{ "chamfer.tl", "TOPLEFT" },
	{ "chamfer.tr", "TOPRIGHT", true },
	{ "chamfer.bl", "BOTTOMLEFT", false, true },
	{ "chamfer.br", "BOTTOMRIGHT", true, true },
}
-- The edges, as a Box's: their strip, whether they run across, and their
-- points with offsets in cells.
local EDGES = {
	{ "top", true, "TOPLEFT", 1, 0, "TOPRIGHT", -1, -1 },
	{ "bottom", true, "BOTTOMLEFT", 1, 1, "BOTTOMRIGHT", -1, 0 },
	{ "left", false, "TOPLEFT", 0, -1, "BOTTOMLEFT", 1, 1 },
	{ "right", false, "TOPRIGHT", -1, -1, "BOTTOMRIGHT", 0, 1 },
}

-- A corner's glow: its quarter of the glow cell, with the glow's reach
-- outwards. Inwards the line goes on, so it stops where the quarter does:
-- an edge's glow or the next corner's carries on, as with a Box's clipped
-- shadow cells.
local function PlaceCornerGlow(piece, corner, anchor, left, top, texelsX, texelsY, texel)
	local reach = FUI.Atlas.pad
	local right, bottom = corner[3], corner[4]
	FUI.Pieces.SetShadowPart(piece, "glow", corner[1],
		right and left or -reach, right and TEXELS + reach or texelsX,
		bottom and top or -reach, bottom and TEXELS + reach or texelsY)
	piece:ClearAllPoints()
	piece:SetPoint(corner[2], anchor, corner[2], (right and reach or -reach) * texel, (bottom and -reach or reach) * texel)
	piece:SetSize((texelsX + reach) * texel, (texelsY + reach) * texel)
end

-- An edge the size has no room for draws nothing: both its points on one
-- spot, with no Hide, so a tint = false border can fold it too.
local function Fold(texture, anchor)
	texture:ClearAllPoints()
	texture:SetPoint("TOPLEFT", anchor, "TOPLEFT")
	texture:SetPoint("BOTTOMRIGHT", anchor, "TOPLEFT")
end

function CompactBorder:New(context, holder, opts)
	opts = opts or {}
	local cell = opts.borderSize
	assert(type(cell) == "number", "FramesUI: a compact border needs borderSize (UI:BorderSize, measured by the caller)")
	local width, height = opts.width or opts.size, opts.height or opts.size
	assert(type(width) == "number" and type(height) == "number", "FramesUI: a compact border needs size, or width and height")
	local border = setmetatable({
		context = context, holder = holder, opts = opts, tint = opts.tint ~= false,
		lines = {}, corners = {}, token = opts.color or "border", anchor = opts.anchor or holder,
		lineColor = {},
	}, self)
	if opts.glow then
		border.glows, border.glowColor = {}, {}
		border.glowOpacity = context.theme.glow.opacity
	end
	border.lineColor[1], border.lineColor[2], border.lineColor[3], border.lineColor[4] = context:ColorRGBA(border.token)
	if border.glows then
		local color = border.glowColor
		color[1], color[2], color[3] = context:ColorRGBA(opts.glow == true and "accent" or opts.glow)
	end
	border:Resize(width, height, cell)
	if opts.fill then
		local fill = holder:CreateTexture(nil, "BACKGROUND")
		fill:SetColorTexture(1, 1, 1, 1)
		fill:SetVertexColor(context:ColorRGBA(opts.fill))
		border.fill = fill
		border:PlaceFill()
	end
	return border
end

-- A new piece, coloured as the border's others are.
local function Line(border, layer)
	local texture = border.holder:CreateTexture(nil, layer)
	local color = border.lineColor
	texture:SetVertexColor(color[1], color[2], color[3], color[4])
	if border.shown == false then texture:Hide() end
	border.lines[#border.lines + 1] = texture
	return texture
end

local function Glow(border, index)
	local piece = border.holder:CreateTexture(nil, "ARTWORK")
	local color = border.glowColor
	piece:SetBlendMode("ADD")
	piece:SetVertexColor(color[1], color[2], color[3], border.glowOpacity)
	if border.shown == false then piece:Hide() end
	border.glows[index] = piece
	return piece
end

--[[
A new size, and a new borderSize when the scale changed (the same one when
left out), on the pieces the border has: the corners crop to their quarter
again, and the edges fold to nothing up to two cells. An edge is made the
first time a side grows past two cells and is kept: a tint = false border's
caller takes its pieces from GetTextures again after a resize. The same
size again makes no client call.
]]
function CompactBorder:Resize(width, height, borderSize)
	local cell = borderSize or self.cell
	if width == self.width and height == self.height and cell == self.cell then return end
	self.width, self.height, self.cell = width, height, cell
	local anchor, layer, texel = self.anchor, self.opts.layer or "OVERLAY", cell / TEXELS
	-- A corner's part of the frame along each axis, and its texels of the cell.
	local partX, partY = math.min(width / 2, cell), math.min(height / 2, cell)
	local texelsX, texelsY = partX / texel, partY / texel
	for index, corner in ipairs(CORNERS) do
		local texture = self.corners[index]
		if not texture then
			texture = Line(self, layer)
			self.corners[index] = texture
			if self.glows then Glow(self, index) end
		end
		local left = corner[3] and TEXELS - texelsX or 0
		local top = corner[4] and TEXELS - texelsY or 0
		FUI.Pieces.SetRailPart(texture, corner[1], left, left + texelsX, top, top + texelsY)
		texture:SetPoint(corner[2], anchor, corner[2])
		texture:SetSize(partX, partY)
		if self.glows then
			PlaceCornerGlow(self.glows[index], corner, anchor, left, top, texelsX, texelsY, texel)
		end
	end
	for index, edge in ipairs(EDGES) do
		local fits = (edge[2] and width or height) > 2 * cell
		local texture = self.edges and self.edges[index]
		local made = fits and not texture
		if made then
			self.edges = self.edges or {}
			texture = Line(self, layer)
			FUI.Pieces.SetStrip(texture, edge[1])
			self.edges[index] = texture
			if self.glows then
				FUI.Pieces.SetShadow(Glow(self, #self.glows + 1), "glow", FUI.Pieces.StripShadow(edge[1]))
				self.edgeGlows = self.edgeGlows or {}
				self.edgeGlows[index] = self.glows[#self.glows]
			end
		end
		local glow = self.edgeGlows and self.edgeGlows[index]
		if fits then
			if not made then texture:ClearAllPoints() end
			texture:SetPoint("TOPLEFT", anchor, edge[3], edge[4] * cell, edge[5] * cell)
			texture:SetPoint("BOTTOMRIGHT", anchor, edge[6], edge[7] * cell, edge[8] * cell)
			if glow then FUI.Pieces.PlaceShadow(glow, texture, texel) end
		elseif texture then
			Fold(texture, anchor)
			if glow then Fold(glow, anchor) end
		end
	end
	if self.fill then self:PlaceFill() end
end

function CompactBorder:PlaceFill()
	local inset = self.context.theme.border.inset * self.cell / TEXELS
	local fill, anchor = self.fill, self.anchor
	fill:ClearAllPoints()
	fill:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
	fill:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
end

-- The line pieces (corners, then edges), the glow pieces or nil, and the
-- fill or nil: the border's own tables, to read, not to change.
function CompactBorder:GetTextures()
	return self.lines, self.glows, self.fill
end

-- Kept (also a secret colour, never compared) for the edges a resize makes.
function CompactBorder:WriteColor(r, g, b, a)
	local color = self.lineColor
	color[1], color[2], color[3], color[4] = r, g, b, a
	for _, line in ipairs(self.lines) do line:SetVertexColor(r, g, b, a) end
end

local function CheckTint(border, method)
	if not border.tint then error("FramesUI: " .. method .. " on a tint = false compact border: toggle or tint its holder", 3) end
end

-- Writes the lines' colour token (this one, or the current one) again.
function CompactBorder:ApplyColor(token)
	CheckTint(self, "ApplyColor")
	if token then self.token = token end
	self:WriteColor(self.context:ColorRGBA(self.token or "border"))
end

function CompactBorder:SetColor(token)
	CheckTint(self, "SetColor")
	if not token or token == self.token then return end
	self:ApplyColor(token)
end

-- A raw colour, also a secret one: no token or comparison.
function CompactBorder:SetColorRGBA(r, g, b, a)
	CheckTint(self, "SetColorRGBA")
	self.token = nil
	self:WriteColor(r, g, b, a)
end

-- One alpha per texture (see Pieces' glow notes): the opacity goes in as
-- the vertex alpha instead of a, which may be secret.
function CompactBorder:WriteGlow(r, g, b)
	local color = self.glowColor
	color[1], color[2], color[3] = r, g, b
	for _, piece in ipairs(self.glows) do piece:SetVertexColor(r, g, b, self.glowOpacity) end
end

function CompactBorder:SetGlowColor(r, g, b)
	CheckTint(self, "SetGlowColor")
	if not self.glows then return end
	self:WriteGlow(r, g, b)
end

function CompactBorder:SetShown(shown)
	CheckTint(self, "SetShown")
	shown = shown ~= false
	if shown == (self.shown ~= false) then return end
	self.shown = shown
	for _, line in ipairs(self.lines) do line:SetShown(shown) end
	if self.glows then
		for _, piece in ipairs(self.glows) do piece:SetShown(shown) end
	end
	if self.fill then self.fill:SetShown(shown) end
end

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

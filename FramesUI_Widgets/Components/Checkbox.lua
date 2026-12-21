local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A checkbox with a label; the whole row is clickable.

	UI:Checkbox(parent, {
		label = "Show minimap button",
		description = "Also on the addon compartment.",   -- muted, under the label
		checked = true,
		onChange = function(checkbox, checked) end,
	})
	UI:Checkbox(row, { compact = true, checked = true, onChange = ... })   -- the box alone, for list rows

The box lights up on hover and darkens while pressed (theme.checkbox). The
tick is Blizzard's own, the addon list's checkmark-minimal. With width, the
label wraps beside the box and the row grows to fit it (check Lists); a
description stacks under the label (Widget:LayoutRow).
]]
local State = FUI.State

local Checkbox = FUI.Widget:Extend("Checkbox")

-- compact = true: the box alone, cheap enough for list rows (see below).
function Checkbox:New(context, parent, opts)
	if opts and opts.compact then return Checkbox.Compact:New(context, parent, opts) end
	return FUI.Widget.New(self, context, parent, opts)
end

local LABEL_GAP = 8
-- Lists line their numbers and bullets up with a check list's labels.
Checkbox.LABEL_GAP = LABEL_GAP
-- checkmark-minimal's tick sits right of and above its cell's centre, by a
-- tenth of the cell each way (measured from the client's art).
local TICK_OFFSET_X, TICK_OFFSET_Y = -0.1, -0.1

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
	self.check:SetAtlas("checkmark-minimal")
	if opts.label then
		self.label = self.context:Text(frame, {
			text = opts.label, style = "label", wrap = opts.width ~= nil, justifyV = opts.width and "TOP" or nil,
		})
	end
	self:CreateFormText(frame, false)
	State.Track(self, frame)
	frame:SetScript("OnClick", function()
		if not self.state.disabled then self:SetChecked(not self.state.checked) end
	end)
	FUI.Widget.AttachTooltip(frame, opts.tooltip, opts.tooltipText)
	self:FollowWidth()
	if opts.disabled then frame:Disable() end
end

-- The box's side: the theme's check size, and never under two border sizes.
function Checkbox.BoxSize(context, region)
	return math.max(context.theme.controls.check, 2 * (FUI.Pieces.Metrics(region, context.theme.border.size)))
end

function Checkbox:OnApply(theme)
	local size = Checkbox.BoxSize(self.context, self.boxFrame)
	self.boxFrame:SetSize(size, size)
	-- Inside the line, with a little room to the walls.
	local tick = size - 2 * (self.box:GetInset() + 1)
	self.check:SetSize(tick, tick)
	self.check:ClearAllPoints()
	self.check:SetPoint("CENTER", self.boxFrame, "CENTER", TICK_OFFSET_X * tick, TICK_OFFSET_Y * tick)
	FUI.Highlight.PlaceWash(self.wash, self.box)
	self:LayoutRow(self.boxFrame, LABEL_GAP)
end

function Checkbox:ApplyState()
	local styles = self.context.theme.checkbox
	local style = styles[self:GetStateName(styles)] or styles.normal
	self.box:SetColors(style.fill, self:ErrorBorder(style.border))
	FUI.Highlight.SetWash(self.context, self.wash, self.state.hover and not self.state.pressed and not self.state.disabled)
	self.check:SetShown(self.state.checked == true)
	self.check:SetAtlas(self.state.disabled and "checkmark-minimal-disabled" or "checkmark-minimal")
	self:ApplyFormState()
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
	self:ReleaseFormText()
	self.opts.onChange = nil
end

--[[
compact = true: the box alone, cheap enough for every row of a list. It
draws what a Checkbox's Box draws at its smallest (two cells): the four
chamfered corners with their outer halo (".solid" pieces of Rails.tga),
the fill (theme.checkbox) and the same Blizzard tick, as plain textures
on its own frame: no Box, overlay frame, shadows or wash. It has no
label, no inner shadow and no hover look (a row's wash shows); its line
keeps theme.checkbox.normal's colour when checked.

	local box = UI:Checkbox(row, {
		compact = true,
		size = UI:BorderSize(list:GetFrame()) * 2,   -- measured once per list; else once per box
		fill = false,                                -- no fill: four client calls less
		checked = true,
		onChange = function(checkbox, checked) end,
	})
	box:SetChecked(false, true)                      -- silent: no onChange

Client calls: making one costs CreateFrame and 35 calls (31 with fill =
false; one more without size). Checking or unchecking costs 1 (the
tick's SetShown), the same value again none; SetEnabled and a theme
change cost 6. size: its side, two border sizes (Context:BorderSize),
so its texels land on whole pixels.
]]
local Compact = FUI.Class.Extend(Checkbox, "CompactCheckbox")
Checkbox.Compact = Compact

local CORNERS = { { "tl", "TOPLEFT" }, { "tr", "TOPRIGHT" }, { "bl", "BOTTOMLEFT" }, { "br", "BOTTOMRIGHT" } }

local function Click(frame)
	local checkbox = frame.checkbox
	if not checkbox.state.disabled then checkbox:SetChecked(not checkbox.state.checked) end
end

-- Like Widget:New, without Apply and RaiseAbove: OnCreate draws it all,
-- and it lifts no frames of its own.
function Compact:New(context, parent, opts)
	local checkbox = setmetatable({ context = context, opts = opts or {}, state = {} }, self)
	checkbox.state.disabled = checkbox.opts.disabled == true
	checkbox.state.checked = checkbox.opts.checked == true
	checkbox:OnCreate(parent, checkbox.opts)
	context:Register(checkbox)
	return checkbox
end

function Compact:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame.checkbox = self
	local size = opts.size or 2 * self.context:BorderSize(parent)
	local cell, texel = size / 2, size / 28
	frame:SetSize(size, size)
	if opts.fill ~= false then
		local inset = self.context.theme.border.inset * texel
		self.fill = frame:CreateTexture(nil, "BACKGROUND")
		self.fill:SetPoint("TOPLEFT", inset, -inset)
		self.fill:SetPoint("BOTTOMRIGHT", -inset, inset)
	end
	self.corners = {}
	for index, corner in ipairs(CORNERS) do
		local texture = frame:CreateTexture(nil, "ARTWORK")
		FUI.Pieces.SetRail(texture, "chamfer." .. corner[1] .. ".solid")
		texture:SetPoint(corner[2])
		texture:SetSize(cell, cell)
		self.corners[index] = texture
	end
	-- Checkbox's tick: inside the line, with a little room to the walls.
	local tick = size - 2 * (self.context.theme.border.inset + 1) * texel
	self.check = frame:CreateTexture(nil, "OVERLAY")
	self.check:SetSize(tick, tick)
	self.check:SetPoint("CENTER", TICK_OFFSET_X * tick, TICK_OFFSET_Y * tick)
	self.check:SetShown(self.state.checked)
	self:ApplyState()
	frame:SetScript("OnClick", Click)
end

function Compact:OnApply() end

function Compact:ApplyState()
	local styles = self.context.theme.checkbox
	local style = self.state.disabled and styles.disabled or styles.normal
	if self.fill then self.fill:SetColorTexture(self.context:ColorRGBA(style.fill)) end
	local r, g, b, a = self.context:ColorRGBA(style.border)
	for _, corner in ipairs(self.corners) do corner:SetVertexColor(r, g, b, a) end
	self.check:SetAtlas(self.state.disabled and "checkmark-minimal-disabled" or "checkmark-minimal")
end

function Compact:SetChecked(checked, silent)
	checked = checked == true
	if self.state.checked == checked then return end
	self.state.checked = checked
	self.check:SetShown(checked)
	if not silent and self.opts.onChange then self.opts.onChange(self, checked) end
end

function Compact:SetEnabled(enabled)
	enabled = enabled ~= false
	if self.state.disabled == not enabled then return end
	self.state.disabled = not enabled
	self.frame:EnableMouse(enabled)
	self:ApplyState()
end

function Compact:OnRelease()
	self.opts.onChange = nil
end

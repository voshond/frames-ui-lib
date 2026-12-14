local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
An icon in a border: items, spells, currencies.

	local icon = UI:Icon(parent, { texture = 134400, size = 36, count = 20 })
	icon:SetBorderColor({ 0.64, 0.21, 0.93, 1 })   -- e.g. an item quality colour

corners: "sharp" (default) or "chamfer"; border = false draws the icon
alone. The border's lines go over the icon's edge, as on item buttons.
]]
local Icon = FUI.Widget:Extend("Icon")

local CROP = 0.07

function Icon:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.texture = frame:CreateTexture(nil, "BACKGROUND")
	self.texture:SetDrawLayer("BACKGROUND", 0)
	self:SetTexture(opts.texture)
	if opts.border ~= false then
		self.box = self.context:Box(frame, {
			corners = opts.corners or "sharp",
			fill = false,
			shadow = opts.shadow or false,
			border = opts.borderColor or "border",
		})
	end
	self.count = frame:CreateFontString(nil, "OVERLAY")
	self.count:SetPoint("BOTTOMRIGHT", -4, 4)
	self.count:SetFont(self.context:Font("label"))
	self:SetCount(opts.count)
end

function Icon:OnApply(theme)
	local size = self.opts.size or 36
	self.frame:SetSize(size, size)
	local inset = self.box and theme.border.inset or 0
	self.texture:ClearAllPoints()
	self.texture:SetPoint("TOPLEFT", inset, -inset)
	self.texture:SetPoint("BOTTOMRIGHT", -inset, inset)
	local file, _, flags = self.context:Font("label")
	self.count:SetFont(file, math.max(10, math.floor(size / 3)), flags == "" and "OUTLINE" or flags)
	self.count:SetTextColor(self.context:ColorRGBA("heading"))
end

function Icon:ApplyState()
	self.texture:SetDesaturated(self.state.disabled == true)
	self.texture:SetAlpha(self.state.disabled and 0.5 or 1)
end

function Icon:SetTexture(texture)
	self.texture:SetTexture(texture or 134400)
	self.texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
end

-- A count in the corner; nil or 1 shows none.
function Icon:SetCount(count)
	self.count:SetText((count and count ~= 1) and tostring(count) or "")
end

function Icon:SetBorderColor(token)
	if self.box then self.box:SetColors(nil, token) end
end

function Icon:OnRelease()
	if self.box then self.box:Release() end
end

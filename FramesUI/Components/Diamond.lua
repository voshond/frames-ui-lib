local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

-- A notification overlay. Anchor the body to its host. The halo extends
-- one body width on each side and takes no space in the host's layout.
-- local mark = UI:Diamond(row, { size = 10, color = "danger" })
-- mark:SetPoint("CENTER", row, "RIGHT")
-- mark:SetColor("success")
-- mark:SetShown(unread)
local Diamond = FUI.Widget:Extend("Diamond")

function Diamond:OnCreate(parent)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	self.body = frame:CreateTexture(nil, "ARTWORK")
	self.body:SetPoint("CENTER")
	self.body:SetTexture(FUI:Media("Diamond"))
	self.body:SetTexCoord(0, 0.5, 0, 1)
	self.core = frame:CreateTexture(nil, "OVERLAY")
	self.core:SetAllPoints(self.body)
	self.core:SetTexture(FUI:Media("Diamond"))
	self.core:SetTexCoord(0.5, 1, 0, 1)
	frame:HookScript("OnShow", function() self:Apply() end)
end

function Diamond:OnApply()
	local size = FUI.Pixel.Snap(self.frame, self.opts.size or 10)
	self.frame:SetSize(size, size)
	self.body:SetSize(size * 3, size * 3)
end

function Diamond:ApplyState()
	local r, g, b, a = self.context:ColorRGBA(self.opts.color or "accent")
	self.body:SetVertexColor(r, g, b, a)
	self.core:SetAlpha(a)
end

function Diamond:SetColor(color)
	self.opts.color = color
	self:ApplyState()
end

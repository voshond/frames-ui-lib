local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A checkbox cheap enough for every row of a list: the box alone, no label.

	local mark = UI:CheckMark(row, {
		checked = true,
		size = UI:CheckMarkSize(list:GetFrame()),   -- measured once per list; else once per mark
		fill = false,                               -- no fill of its own: four client calls less
		onChange = function(mark, checked) end,
	})
	mark:SetPoint("LEFT", 6, 0)
	mark:SetChecked(false, true)                    -- silent: no onChange
	UI:Checkbox(row, { compact = true, ... })       -- the same

It looks like a Checkbox at its smallest (theme.checkbox's fill and line,
normal, checked and disabled), drawn from one baked texture
(Art/Check.tga and Checked.tga, scripts/generate-art.lua) instead of a
Box: the tick is part of the checked texture, in the line's colour,
brighter. It has no hover look of its own (a row's wash shows); a click
on it toggles it and calls onChange, and doesn't reach the row.

Client calls: making one costs CreateFrame and 10 calls (6 with fill =
false; one more without size). Checking or unchecking costs 2 (the
texture and its colour), the same value again none. A theme change costs
3. It is square, 32 texels: the 28 texel box and 2 texels of room around
it, so a texel lands on whole pixels (CheckMarkSize).
]]
local CheckMark = FUI.Widget:Extend("CheckMark")

-- The side of a CheckMark on `region`, in its units.
function CheckMark.Size(context, region)
	local _, texel = FUI.Pieces.Metrics(region, context.theme.border.size)
	return FUI.Atlas.check.size * texel
end

function FUI.Context:CheckMarkSize(region)
	return CheckMark.Size(self, region)
end

local function Click(frame)
	local mark = frame.mark
	if not mark.state.disabled then mark:SetChecked(not mark.state.checked) end
end

-- Like Widget:New, without Apply and RaiseAbove: OnCreate draws it all,
-- and it lifts no frames of its own.
function CheckMark:New(context, parent, opts)
	local mark = setmetatable({ context = context, opts = opts or {}, state = {} }, self)
	mark.state.disabled = mark.opts.disabled == true
	mark.state.checked = mark.opts.checked == true
	mark:OnCreate(parent, mark.opts)
	context:Register(mark)
	return mark
end

function CheckMark:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame.mark = self
	local size = opts.size or CheckMark.Size(self.context, parent)
	frame:SetSize(size, size)
	if opts.fill ~= false then
		local inset = size * FUI.Atlas.check.fillInset / FUI.Atlas.check.size
		self.fill = frame:CreateTexture(nil, "BACKGROUND")
		self.fill:SetPoint("TOPLEFT", inset, -inset)
		self.fill:SetPoint("BOTTOMRIGHT", -inset, inset)
	end
	self.box = frame:CreateTexture(nil, "ARTWORK")
	self.box:SetAllPoints()
	self:ApplyState()
	frame:SetScript("OnClick", Click)
end

function CheckMark:Style()
	local styles = self.context.theme.checkbox
	return (self.state.disabled and styles.disabled) or (self.state.checked and styles.checked) or styles.normal
end

-- The box's texture (ticked or not) and its line's colour.
function CheckMark:ApplyBox(style)
	local check = FUI.Atlas.check
	self.box:SetTexture(FUI:Media(self.state.checked and check.checked or check.file), "CLAMP", "CLAMP", "NEAREST")
	self.box:SetVertexColor(self.context:ColorRGBA(style.border))
end

function CheckMark:ApplyState()
	local style = self:Style()
	if self.fill then self.fill:SetColorTexture(self.context:ColorRGBA(style.fill)) end
	self:ApplyBox(style)
end

-- silent skips onChange (for showing the caller's data).
function CheckMark:SetChecked(checked, silent)
	checked = checked == true
	if self.state.checked == checked then return end
	self.state.checked = checked
	self:ApplyBox(self:Style())
	if not silent and self.opts.onChange then self.opts.onChange(self, checked) end
end

function CheckMark:GetChecked()
	return self.state.checked == true
end

function CheckMark:SetEnabled(enabled)
	enabled = enabled ~= false
	if self.state.disabled == not enabled then return end
	self.state.disabled = not enabled
	self.frame:EnableMouse(enabled)
	self:ApplyState()
end

function CheckMark:OnRelease()
	self.opts.onChange = nil
end

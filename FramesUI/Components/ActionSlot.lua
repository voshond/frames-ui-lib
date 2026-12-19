local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A drop target for an action (a spell, a macro...): its icon in a chamfered
border, its name and a status line. The owner reads the cursor and
describes values; the slot only shows them and hands accepted values to
onChange. It never writes secure state.

	local slot = UI:ActionSlot(parent, {
		label = "Left click",
		tooltip = { title = "Left click", text = "Drop a spell or macro here." },
		accept = function() end,          -- -> value, or nil and a reason (nil, nil: nothing on the cursor)
		describe = function(value) end,   -- -> { icon, name, status, inactive }
		onChange = function(value) end,   -- -> true, or false and a reason; the cursor clears only on true
		empty = { action = "none" },      -- the value Clear commits; no Clear button without one
		extras = { { text = "Spellbook", tooltip = "...", onClick = fn, combatLocked = true } },
		onSelect = function(slot) end,    -- a click with nothing on the cursor
		width = 260,
	})
	slot:SetValue(saved)

A drop and a click while carrying an action take the same path. A rejected
or unsaved drop leaves the value and the cursor as they were, and shows
the reason in the status line in the danger colour; an inactive value
(info.inactive) shows its status in that colour and its icon greyed.

The label sits above the slot, the name and status beside it, and the
buttons (Clear, then the extras, right to left) on a row of their own, so
a narrow settings panel never squeezes the name. Extras with combatLocked
are disabled in combat.

compact = true draws one row: the icon (size, 20 by default) and the name,
with no label, status or buttons. The whole row takes drops and clicks
(a grid cell's line).
]]
local ActionSlot = FUI.Widget:Extend("ActionSlot")

local SLOT, COMPACT_SLOT, WIDTH = 36, 20, 240
local LABEL_GAP, TEXT_GAP, BUTTON_GAP = 4, 8, 6

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, item in pairs(value) do copy[key] = Copy(item) end
	return copy
end

local function Equals(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, item in pairs(a) do
		if not Equals(item, b[key]) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

function ActionSlot:OnCreate(parent, opts)
	local compact = opts.compact == true
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	if not compact then self:CreateFormText(frame, true, "formLabel") end

	-- The drop target: the slot, or the whole row when compact.
	local slot = CreateFrame("Button", nil, frame)
	slot:RegisterForClicks("LeftButtonUp")
	self.slot = slot
	self.well = slot:CreateTexture(nil, "BACKGROUND")
	self.well:SetDrawLayer("BACKGROUND", -1)
	self.icon = self.context:Icon(slot, { size = opts.size or (compact and COMPACT_SLOT or SLOT), texture = 134400 })
	self.icon:SetPoint("TOPLEFT")
	slot:SetScript("OnReceiveDrag", function() self:Receive(false) end)
	slot:SetScript("OnClick", function() self:Receive(true) end)
	FUI.State.Track(self, slot)
	if opts.tooltip then FUI.Widget.AttachGameTooltip(slot, self) end

	self.name = self.context:Text(frame, { style = compact and "body" or "label" })
	self.name:GetFrame():SetWordWrap(false)
	if not compact then
		self.status = self.context:Text(frame, { style = "small" })
		self.status:GetFrame():SetWordWrap(false)
	end

	self.buttons, self.locked = {}, {}
	if not compact then self:CreateButtons(frame, opts) end
	if #self.locked > 0 then
		-- PLAYER_REGEN_DISABLED fires before lockdown starts, so the events
		-- decide; the click guard covers the rest.
		frame:RegisterEvent("PLAYER_REGEN_DISABLED")
		frame:RegisterEvent("PLAYER_REGEN_ENABLED")
		frame:SetScript("OnEvent", function(_, event) self:SetCombatLocked(event == "PLAYER_REGEN_DISABLED") end)
		self.combatLocked = InCombatLockdown()
	end
	self:FollowWidth()
end

-- Clear, then the owner's extras.
function ActionSlot:CreateButtons(frame, opts)
	local function Add(text, tooltip, onClick)
		local button = self.context:Button(frame, { text = text, tooltip = tooltip, size = "sm", onClick = onClick })
		self.buttons[#self.buttons + 1] = button
		return button
	end
	if opts.empty ~= nil then
		self.clear = Add("Clear", "Removes this action. The spell or macro itself doesn't change.", function()
			self:Commit(Copy(self.opts.empty))
		end)
	end
	for _, extra in ipairs(opts.extras or {}) do
		local button = Add(extra.text, extra.tooltip, function()
			if extra.combatLocked and InCombatLockdown() then return end
			extra.onClick(self)
		end)
		if extra.combatLocked then self.locked[#self.locked + 1] = button end
	end
end

function ActionSlot:GetTooltip()
	return self.opts.tooltip
end

function ActionSlot:OnApply(theme)
	local frame, slot, opts = self.frame, self.slot, self.opts
	self:Render()
	local size = self.icon:GetWidth()
	local width = self:LayoutWidth(opts.compact and nil or WIDTH)
	self.well:ClearAllPoints()
	self.well:SetAllPoints(self.icon:GetFrame())
	local nameFrame = self.name:GetFrame()
	self.name:ClearAllPoints()
	if opts.compact then
		local _, fontSize = self.context:Font("body")
		local height = math.max(size, fontSize)
		self.icon:ClearAllPoints()
		self.icon:SetPoint("LEFT", slot, "LEFT", 0, 0)
		self.name:SetPoint("LEFT", self.icon:GetFrame(), "RIGHT", self.context:Spacing("sm"), 0)
		self.name:SetPoint("RIGHT", slot, "RIGHT", 0, 0)
		width = width or (size + self.context:Spacing("sm") + FUI.Widget.TextWidth(nameFrame))
		slot:ClearAllPoints()
		slot:SetAllPoints(frame)
		frame:SetSize(width, height)
		return
	end

	local top = 0
	if self.label then
		self.label:ClearAllPoints()
		self.label:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
		top = FUI.Widget.TextHeight(self.label:GetFrame()) + LABEL_GAP
	end
	slot:ClearAllPoints()
	slot:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -top)
	slot:SetSize(size, size)
	self.icon:ClearAllPoints()
	self.icon:SetPoint("TOPLEFT", slot, "TOPLEFT", 0, 0)
	-- The name on the slot's upper half, the status on its lower half.
	self.name:SetPoint("BOTTOMLEFT", slot, "RIGHT", TEXT_GAP, 1)
	self.name:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	self.status:ClearAllPoints()
	self.status:SetPoint("TOPLEFT", slot, "RIGHT", TEXT_GAP, -1)
	self.status:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	local height = top + size
	local anchor
	for _, button in ipairs(self.buttons) do
		button:ClearAllPoints()
		if anchor then
			button:SetPoint("RIGHT", anchor:GetFrame(), "LEFT", -BUTTON_GAP, 0)
		else
			button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -(height + BUTTON_GAP))
		end
		anchor = button
	end
	if anchor then height = height + BUTTON_GAP + anchor:GetHeight() end
	frame:SetSize(width, height)
end

function ActionSlot:ApplyState()
	local disabled = self.state.disabled == true
	self.well:SetColorTexture(self.context:ColorRGBA("sunken"))
	self.icon:SetBorderColor((self.state.hover and not disabled) and "accent" or "border")
	self.slot:EnableMouse(not disabled)
	self.icon.texture:SetDesaturated(self.inactive or disabled)
	for _, button in ipairs(self.buttons) do
		local locked = self.combatLocked and self:IsLocked(button)
		local enabled = not disabled and not locked and (button ~= self.clear or not self:IsEmpty())
		button:SetEnabled(enabled)
	end
	self:ApplyFormState()
end

function ActionSlot:IsLocked(button)
	for _, locked in ipairs(self.locked) do
		if locked == button then return true end
	end
	return false
end

function ActionSlot:IsEmpty()
	return self.value == nil or Equals(self.value, self.opts.empty)
end

function ActionSlot:SetCombatLocked(locked)
	self.combatLocked = locked == true
	if not self.released then self:ApplyState() end
end

-- The cursor's action into the slot (click: a click rather than a drop).
-- A click with nothing on the cursor selects the slot.
function ActionSlot:Receive(click)
	if self.released or self.state.disabled then return end
	local value, reason = self.opts.accept()
	if value == nil then
		if reason then
			self:ShowMessage(reason)
		elseif click and self.opts.onSelect then
			self.opts.onSelect(self)
		end
		return
	end
	if self:Commit(value) then ClearCursor() end
end

-- Hands a value to onChange; shows it when saved, else the reason.
function ActionSlot:Commit(value)
	local ok, reason = self.opts.onChange(value)
	if ok then
		self.message = nil
		self:SetValue(value)
		return true
	end
	self:ShowMessage(reason or "The action could not be saved.")
	return false
end

-- A message in the status line, in the danger colour, until the value changes.
function ActionSlot:ShowMessage(text)
	self.message = text
	if not self.released then self:Apply() end
end

function ActionSlot:GetMessage()
	return self.message
end

function ActionSlot:SetValue(value)
	if not Equals(value, self.value) then self.message = nil end
	self.value = Copy(value)
	if not self.released then self:Apply() end
end

function ActionSlot:GetValue()
	return self.value
end

-- Icon, name and status from describe; an empty slot shows only its well
-- and the placeholder.
function ActionSlot:Render()
	local info = self.value ~= nil and self.opts.describe(self.value) or {}
	local texture = self.icon.texture
	if info.icon then
		self.icon:SetTexture(info.icon)
	else
		texture:SetTexture(nil)
	end
	self.inactive = info.inactive == true
	self.name:SetText(info.name or self.opts.placeholder or "")
	self.name:SetColor(info.name == nil and "textMuted" or nil)
	if self.status then
		self.status:SetText(self.message or info.status or "")
		self.status:SetColor((self.message or self.inactive) and "danger" or nil)
	end
end

function ActionSlot:OnRelease()
	local frame = self.frame
	frame:UnregisterAllEvents()
	frame:SetScript("OnEvent", nil)
	self.slot:SetScript("OnReceiveDrag", nil)
	self.slot:SetScript("OnClick", nil)
	for _, button in ipairs(self.buttons) do button:Release() end
	self.icon:Release()
	self.name:Release()
	if self.status then self.status:Release() end
	self:ReleaseFormText()
	self.buttons, self.locked = {}, {}
end

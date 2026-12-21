local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
	local search = UI:ItemSearch(parent, {
		width = 260, items = { { id = 14047, name = "Runecloth", icon = 132903 } },
		onSelect = function(search, item) end,
	})
	search:SetItem(item); search:GetItem(); search:SetItem(nil)

Names search the supplied array in order. Numeric queries also use the client
cache. Click or press Enter to select. Editing a selection clears it and
calls onSelect with nil. SetItem is silent. Input's onChange reports edits.
]]
local Input = FUI.Widgets.Input
local ItemSearch = Input:Extend("ItemSearch")
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local LIMIT = 6

local function ItemIDLabel(item)
	return item and "ID: " .. item.id or ""
end

local function Texture(item)
	return item and (item.icon or C_Item.GetItemIconByID(item.id)) or QUESTION
end

function ItemSearch:OnCreate(parent, opts)
	if not opts.placeholder then opts.placeholder = "Item name or ID" end
	Input.OnCreate(self, parent, opts)
	local frame = self.control
	self.icon = self.context:Icon(frame, { texture = QUESTION })
	self.icon:SetPoint("LEFT", frame)
	self.itemRail = self:Segment("LEFT")
	self.idText = frame:CreateFontString(nil, "OVERLAY")
	self.rows, self.matches = {}, {}
	self.popup = CreateFrame("Frame", nil, frame)
	self.popup:Hide()
	self.popup:SetFrameStrata("FULLSCREEN_DIALOG")
	self.popup:SetPoint("TOPLEFT", frame, "BOTTOMLEFT")
	self.popup:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT")
	self.popup:EnableMouse(true)
	self.popupBox = self.context:Box(self.popup, { fill = "panel" })
	self.message = self.popup:CreateFontString(nil, "ARTWORK")
	self.message:SetPoint("CENTER")
	frame:SetScript("OnEvent", function(_, event, id, success)
		if event == "GLOBAL_MOUSE_DOWN" then
			if not frame:IsMouseOver() and not self.popup:IsMouseOver() then self:ClearFocus() end
			return
		end
		if event ~= "ITEM_DATA_LOAD_RESULT" or self.pending ~= id then return end
		self:CancelRequest()
		local name = success and C_Item.GetItemNameByID(id)
		if name then self.matches[1] = { id = id, name = name } end
		self:ShowMatches()
	end)
	frame:HookScript("OnHide", function() self:Close() end)
	self.edit:HookScript("OnEditFocusLost", function() self:Close() end)
	self.edit:HookScript("OnEditFocusGained", function()
		if not self.item then self:Search(self:GetText()) end
	end)
	if opts.item then self:SetItem(opts.item) end
end

function ItemSearch:Insets()
	local height = self.control:GetHeight()
	self.icon.opts.size = height
	self.icon:Apply()
	local _, texel = self.box:GetMetrics()
	self:PlaceSegment(self.itemRail, height - 2 * texel)
	self.idText:SetFont(self.context:Font("small"))
	self.idText:SetText(ItemIDLabel(self.item))
	return height, self.item and FUI.Widget.TextWidth(self.idText) + 6 or 0
end

function ItemSearch:OnApply(theme)
	Input.OnApply(self, theme)
	self.idText:ClearAllPoints()
	self.idText:SetPoint("LEFT", self.edit, "RIGHT", 6, 0)
	if self.popup:IsShown() then self:ShowMatches() end
end

function ItemSearch:ApplyState()
	Input.ApplyState(self)
	self.idText:SetTextColor(self.context:ColorRGBA(self.state.disabled and "textDisabled" or "textMuted"))
	self.icon:SetEnabled(not self.state.disabled)
end

function ItemSearch:CancelRequest()
	if self.pending then self.control:UnregisterEvent("ITEM_DATA_LOAD_RESULT") end
	self.pending = nil
end

function ItemSearch:Close()
	self:CancelRequest()
	self.popup:Hide()
	self.control:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	self.icon:SetTexture(Texture(self.item))
end

function ItemSearch:SetEnabled(enabled)
	if not enabled then self:Close() end
	Input.SetEnabled(self, enabled)
end

function ItemSearch:GetItem()
	return self.item
end

function ItemSearch:SetItem(item)
	self.item = item
	self:Close()
	self.setting = true
	self:SetText(item and item.name or "")
	self.setting = nil
	self:Apply()
end

function ItemSearch:Pick(item)
	self:SetItem(item)
	if self.opts.onSelect then self.opts.onSelect(self, item) end
end

function ItemSearch:OnTextChanged(text, userInput)
	if self.setting or (self.item and not userInput and text == self.item.name) then
		self.placeholder:SetShown(text == "")
		return
	end
	if self.item then
		self.item = nil
		self:Apply()
		if self.opts.onSelect then self.opts.onSelect(self, nil) end
	end
	self:Search(text)
	Input.OnTextChanged(self, text, userInput)
end

function ItemSearch:Search(text)
	self:Close()
	self.matches, self.index = {}, 1
	local query = text:match("^%s*(.-)%s*$"):lower()
	if query == "" or not self:HasFocus() or self.state.disabled then return end
	local id = query:match("^%d+$") and tonumber(query)
	for _, item in ipairs(self.opts.items or {}) do
		if id == item.id or (not id and item.name:lower():find(query, 1, true)) then
			table.insert(self.matches, item)
			if id or #self.matches == LIMIT then break end
		end
	end
	if id and id > 0 and id <= 2147483647 and #self.matches == 0 then
		local name = C_Item.GetItemNameByID(id)
		if name then
			self.matches[1] = { id = id, name = name }
		elseif C_Item.DoesItemExistByID and C_Item.DoesItemExistByID(id) then
			self.pending = id
			self.control:RegisterEvent("ITEM_DATA_LOAD_RESULT")
			C_Item.RequestLoadItemDataByID(id)
		end
	end
	self:ShowMatches()
end

function ItemSearch:Row(index)
	if self.rows[index] then return self.rows[index] end
	local row = CreateFrame("Button", nil, self.popup)
	self.rows[index] = row
	row.fill = row:CreateTexture(nil, "BACKGROUND")
	row.fill:SetAllPoints()
	row.icon = self.context:Icon(row, { size = 24 })
	row.icon:SetPoint("LEFT", 3, 0)
	row.id = row:CreateFontString(nil, "ARTWORK")
	row.id:SetPoint("RIGHT", -6, 0)
	row.nameText = row:CreateFontString(nil, "ARTWORK")
	row.nameText:SetJustifyH("LEFT")
	row.nameText:SetWordWrap(false)
	row.nameText:SetPoint("LEFT", row.icon:GetFrame(), "RIGHT", 6, 0)
	row.nameText:SetPoint("RIGHT", row.id, "LEFT", -6, 0)
	row:SetScript("OnEnter", function() self:Highlight(index) end)
	row:SetScript("OnClick", function()
		self:Pick(self.matches[index])
		self:ClearFocus()
	end)
	return row
end

function ItemSearch:Highlight(index)
	self.index = index
	for i, row in ipairs(self.rows) do row.fill:SetShown(i == index) end
	self.icon:SetTexture(Texture(self.matches[index]))
end

function ItemSearch:ShowMatches()
	local height = math.max(28, 2 * self.box:GetMetrics() + 4)
	local count = #self.matches
	self.popup:SetHeight(10 + math.max(1, count) * height)
	self.message:SetFont(self.context:Font("body"))
	self.message:SetTextColor(self.context:ColorRGBA("textMuted"))
	self.message:SetText(self.pending and "Loading item..." or "No items found")
	self.message:SetShown(count == 0)
	for i, item in ipairs(self.matches) do
		local row = self:Row(i)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 5, -5 - (i - 1) * height)
		row:SetPoint("TOPRIGHT", -5, -5 - (i - 1) * height)
		row:SetHeight(height)
		row.fill:SetColorTexture(self.context:ColorRGBA("surfaceHover"))
		row.icon.opts.size = height - 4
		row.icon:Apply()
		row.icon:SetTexture(Texture(item))
		row.nameText:SetFont(self.context:Font("body"))
		row.nameText:SetTextColor(self.context:ColorRGBA("text"))
		row.nameText:SetText(item.name)
		row.id:SetFont(self.context:Font("small"))
		row.id:SetTextColor(self.context:ColorRGBA("textMuted"))
		row.id:SetText(ItemIDLabel(item))
		row:Show()
	end
	for i = count + 1, #self.rows do self.rows[i]:Hide() end
	self:Highlight(self.index)
	self.popup:Show()
	self.control:RegisterEvent("GLOBAL_MOUSE_DOWN")
end

function ItemSearch:OnArrowPressed(key)
	if not self.popup:IsShown() or #self.matches == 0 then return end
	if key == "UP" or key == "DOWN" then
		self:Highlight((self.index - 1 + (key == "UP" and -1 or 1)) % #self.matches + 1)
	end
end

function ItemSearch:OnEnterPressed()
	if not self.popup:IsShown() then return end
	local item = self.matches[self.index]
	if not item then return false end
	self:Pick(item)
end

function ItemSearch:OnRelease()
	self:Close()
	self.control:SetScript("OnEvent", nil)
	for _, row in ipairs(self.rows) do row.icon:Release() end
	self.popupBox:Release()
	self.itemRail:Release()
	self.icon:Release()
	Input.OnRelease(self)
end

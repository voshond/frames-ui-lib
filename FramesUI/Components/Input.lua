local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A single-line text field.

	local input = UI:Input(parent, {
		width = 200,
		text = "",
		placeholder = "Character name",
		onChange = function(input, text, userInput) end,   -- every edit
		onSubmit = function(input, text) end,              -- Enter
		maxLetters = 40, numeric = false,
	})
	input:SetText("Thrall"); input:GetText(); input:SetFocus()

The border takes the accent colour and a glow while the field has focus
(theme.input). Escape leaves the field.
]]
local Motion = FUI.Motion
local State = FUI.State

local Input = FUI.Widget:Extend("Input")

local PADDING = 6

function Input:OnCreate(parent, opts)
	local frame = CreateFrame("Frame", nil, parent)
	self.frame = frame
	frame:EnableMouse(true)
	self.box = self.context:Box(frame, {
		corners = opts.corners, fill = "background", shadow = false, halo = "outer", inset = true,
	})
	local edit = CreateFrame("EditBox", nil, frame)
	self.edit = edit
	edit:SetAutoFocus(false)
	edit:SetFont(self.context:Font("body"))
	if opts.maxLetters then edit:SetMaxLetters(opts.maxLetters) end
	if opts.numeric then edit:SetNumeric(true) end
	self.placeholder = frame:CreateFontString(nil, "ARTWORK")
	self.placeholder:SetFont(self.context:Font("body"))
	self.placeholder:SetJustifyH("LEFT")
	self.placeholder:SetWordWrap(false)
	self.placeholder:SetText(opts.placeholder or "")
	edit:SetText(opts.text or "")

	State.Track(self, frame)
	frame:SetScript("OnMouseDown", function() self:SetFocus() end)
	edit:SetScript("OnEnter", function() self:SetState("hover", true) end)
	edit:SetScript("OnLeave", function() self:SetState("hover", false) end)
	edit:SetScript("OnEditFocusGained", function() self:SetState("focused", true) end)
	edit:SetScript("OnEditFocusLost", function() self:SetState("focused", false) end)
	edit:SetScript("OnEscapePressed", function() self:OnEscape() end)
	edit:SetScript("OnEnterPressed", function()
		if self.opts.onSubmit then self.opts.onSubmit(self, edit:GetText()) end
		edit:ClearFocus()
	end)
	edit:SetScript("OnTextChanged", function(_, userInput)
		self:OnTextChanged(edit:GetText(), userInput)
	end)
	if opts.disabled then edit:Disable() end
end

function Input:OnEscape()
	self.edit:ClearFocus()
end

function Input:OnTextChanged(text, userInput)
	self.placeholder:SetShown(text == "")
	if self.opts.onChange then self.opts.onChange(self, text, userInput) end
end

-- Space kept free inside the field's left and right ends (icons, buttons).
function Input:Insets()
	return 0, 0
end

function Input:OnApply(theme)
	local frame = self.frame
	local border = self.box:GetMetrics()
	local height = math.max(self.opts.height or theme.controls[self.opts.size or "md"], 2 * border)
	frame:SetSize(self.opts.width or 180, height)
	local pad = self.box:GetInset() + PADDING
	local left, right = self:Insets()
	self.edit:SetFont(self.context:Font("body"))
	self.edit:ClearAllPoints()
	self.edit:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + left, 0)
	self.edit:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(pad + right), 0)
	self.placeholder:SetFont(self.context:Font("body"))
	self.placeholder:ClearAllPoints()
	self.placeholder:SetPoint("LEFT", self.edit, "LEFT", 0, 0)
	self.placeholder:SetPoint("RIGHT", self.edit, "RIGHT", 0, 0)
	self.placeholder:SetShown(self.edit:GetText() == "")
end

function Input:ApplyState()
	local styles = self.context.theme.input
	local style = styles[self:GetStateName(styles)] or styles.normal
	self.box:SetColors(style.fill, style.border)
	self.box:SetGlow(style.glow ~= nil, style.glow)
	self.placeholder:SetTextColor(self.context:ColorRGBA(self.state.disabled and "textDisabled" or "textMuted"))
	Motion.Color(self.context, self.edit, "text", self.context:Color(style.text), function(r, g, b, a)
		self.edit:SetTextColor(r, g, b, a)
	end)
end

function Input:SetEnabled(enabled)
	self.edit:SetEnabled(enabled)
	if not enabled then self.edit:ClearFocus() end
	self:SetState("disabled", not enabled)
end

function Input:SetText(text)
	self.edit:SetText(text or "")
end

function Input:GetText()
	return self.edit:GetText()
end

function Input:SetFocus()
	if not self.state.disabled then self.edit:SetFocus() end
end

function Input:ClearFocus()
	self.edit:ClearFocus()
end

function Input:HasFocus()
	return self.state.focused == true
end

function Input:OnRelease()
	self.edit:ClearFocus()
	self.box:Release()
	self.opts.onChange, self.opts.onSubmit = nil, nil
end

--[[
A search field: a magnifier, the text, and a button that clears it.

	UI:SearchBox(parent, { width = 220, onChange = function(box, text) end })

placeholder defaults to "Search". Escape clears the text first, then
leaves the field.
]]
local SearchBox = Input:Extend("SearchBox")

function SearchBox:OnCreate(parent, opts)
	if opts.placeholder == nil then opts.placeholder = "Search" end
	Input.OnCreate(self, parent, opts)
	self.glass = self.frame:CreateTexture(nil, "ARTWORK")
	FUI.Pieces.SetIcon(self.glass, "search")
	self.clear = CreateFrame("Button", nil, self.frame)
	self.clear.icon = self.clear:CreateTexture(nil, "ARTWORK")
	self.clear.icon:SetAllPoints()
	FUI.Pieces.SetIcon(self.clear.icon, "close")
	self.clear:SetScript("OnClick", function()
		self:SetText("")
		self:SetFocus()
	end)
	self.clear:SetScript("OnEnter", function() self.clearHover = true; self:ApplyState() end)
	self.clear:SetScript("OnLeave", function() self.clearHover = false; self:ApplyState() end)
	self.clear:SetShown((opts.text or "") ~= "")
end

function SearchBox:IconSize()
	return self.frame:GetHeight() - 2 * (self.box:GetInset() + 3)
end

function SearchBox:Insets()
	local size = self:IconSize()
	return size + 2, size + 2
end

function SearchBox:OnApply(theme)
	Input.OnApply(self, theme)
	local size, pad = self:IconSize(), self.box:GetInset() + 4
	self.glass:SetSize(size, size)
	self.glass:ClearAllPoints()
	self.glass:SetPoint("LEFT", self.frame, "LEFT", pad, 0)
	self.clear:SetSize(size, size)
	self.clear:ClearAllPoints()
	self.clear:SetPoint("RIGHT", self.frame, "RIGHT", -pad, 0)
end

function SearchBox:ApplyState()
	Input.ApplyState(self)
	local muted = self.state.disabled and "textDisabled" or "textMuted"
	self.glass:SetVertexColor(self.context:ColorRGBA(self.state.focused and "text" or muted))
	self.clear.icon:SetVertexColor(self.context:ColorRGBA(self.clearHover and "heading" or muted))
end

function SearchBox:OnTextChanged(text, userInput)
	self.clear:SetShown(text ~= "")
	Input.OnTextChanged(self, text, userInput)
end

function SearchBox:OnEscape()
	if self.edit:GetText() ~= "" then
		self:SetText("")
	else
		self.edit:ClearFocus()
	end
end

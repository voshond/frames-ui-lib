local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A set of choices drawn as Buttons or SelectionCards. The group owns what is
chosen, by each option's value, and lays the controls out in columns or in
rows that wrap.

	local presets = UI:ChoiceGroup(parent, {
		control = "card",                  -- "button" (default) or "card"
		options = {
			{ value = "square", title = "Square", description = "Small frames.", badges = { "New" } },
			{ value = "micro", title = "Micro", disabled = true },
		},
		value = "square",                  -- or multiple = true, values = { square = true }
		columns = 3,                       -- equal columns; without, each control keeps its width
		wrap = true,                       -- without columns: new rows at the group's width (default)
		width = 480,                       -- sized from outside it follows its frame
		spacing = "md", rowSpacing = "lg", -- tokens or numbers; rowSpacing defaults to spacing
		card = { contentHeight = 72 },     -- options for every SelectionCard
		button = { size = "sm" },          -- options for every Button
		onBind = function(group, control, option) end,
		onUnbind = function(group, control, option) end,
		onChange = function(group, value, option) end,
	})
	presets:SetValue("micro"); presets:GetValue(); presets:IsSelected("micro")
	presets:SetOptions(options); presets:GetControl("square"); presets:Rebind()

Options: value (stable, any type but nil), label (a button's text, and a
card's title without one), title, description and badges (cards), icon,
glyph, symbol and finish (buttons), width (a button's width without
columns), tooltip and tooltipText, disabled.

Selection: a click on a single group's option chooses it; a click on a
multiple group's option turns it on or off. onChange runs once per click
that changed something, with the value (multiple: a copy of
{ [value] = true }) and the option clicked. SetValue, SetOptions and
SetEnabled never call it. A value no option has stays chosen, so options can
change around it.

Layout: with columns, the width splits into equal columns and every control
takes a column's width. Without, controls keep their own width and flow
left to right, onto a new row where the next one would pass the width
(wrap = false: one row). Controls in a row stretch to the row's tallest.
The group is as tall as its rows, and as wide as its width (or its widest
row without one). It lays out again when a control resizes itself.

Ownership: the group makes, reuses and releases its controls. SetOptions
rebinds controls in place, by index; a button whose icon or tooltip changes
is made anew. onBind runs when a control starts showing an option (the
consumer draws a card's preview into control:GetContent()); onUnbind runs
before it shows another, hides or is released (the consumer releases that
preview). Rebind() runs both for every control, after the consumer's data
changed. Don't call a control's SetSelected, SetEnabled or Release: the
group's state wins on its next update.
]]
local Widget = FUI.Widget
local Pixel = FUI.Pixel

local ChoiceGroup = Widget:Extend("ChoiceGroup")

-- Option keys a control is built with: a new value needs a new control.
local LOOK_KEYS = { "icon", "glyph", "symbol", "finish", "tooltip", "tooltipText" }

function ChoiceGroup:OnCreate(parent, opts)
	self.frame = CreateFrame("Frame", nil, parent)
	self.controls = {}
	self.values = {}
	if opts.multiple then
		for value, on in pairs(opts.values or {}) do self.values[value] = on and true or nil end
	elseif opts.value ~= nil then
		self.values[opts.value] = true
	end
	self:SetOptions(opts.options, true)
	self:FollowWidth()
end

function ChoiceGroup:Kind()
	return self.opts.control == "card" and "card" or "button"
end

-- The options a new control is made with: the group's shared ones, then the option's.
function ChoiceGroup:ControlOptions(option)
	local opts = {}
	for key, value in pairs((self:Kind() == "card" and self.opts.card or self.opts.button) or {}) do opts[key] = value end
	for _, key in ipairs(LOOK_KEYS) do
		if option[key] ~= nil then opts[key] = option[key] end
	end
	opts.onClick = function(control) self:Click(control) end
	return opts
end

function ChoiceGroup:CreateControl(option)
	local opts = self:ControlOptions(option)
	local control
	if self:Kind() == "card" then
		control = self.context:SelectionCard(self.frame, opts)
	else
		control = self.context:Button(self.frame, opts)
	end
	control.look = {}
	for _, key in ipairs(LOOK_KEYS) do control.look[key] = option[key] end
	-- Base sizes, before the layout sets its own.
	control.baseWidth, control.baseHeight = opts.width, opts.height
	control.choiceGroup = self
	-- A control that sizes itself later (a font measured a frame late) lays
	-- the group out again. The hook stays on the frame; released, it does nothing.
	control.frame:HookScript("OnSizeChanged", function()
		if control.choiceGroup == self and not self.released and not self.laying then self:Apply() end
	end)
	return control
end

-- True while the control was built for the same look as `option`.
local function Fits(control, option)
	for _, key in ipairs(LOOK_KEYS) do
		if control.look[key] ~= option[key] then return false end
	end
	return true
end

-- Puts the option's text on a control that already shows something.
function ChoiceGroup:Update(control, option)
	if self:Kind() == "card" then
		control:SetTitle(option.title or option.label or tostring(option.value))
		control:SetDescription(option.description)
		control:SetBadges(option.badges)
	else
		control:SetText(option.label or tostring(option.value))
	end
end

function ChoiceGroup:Unbind(control)
	local option = control.option
	if option == nil then return end
	control.option = nil
	if self.opts.onUnbind then self.opts.onUnbind(self, control, option) end
end

-- Shows `option` in the control at `index`, made or rebuilt when needed.
function ChoiceGroup:Bind(index, option)
	local control = self.controls[index]
	if control and not Fits(control, option) then
		self:Unbind(control)
		control.choiceGroup = nil
		control:Release()
		control = nil
	end
	if not control then
		control = self:CreateControl(option)
		self.controls[index] = control
	end
	self:Update(control, option)
	control.optionWidth = option.width
	control:Show()
	if control.option ~= option then
		self:Unbind(control)
		control.option = option
		if self.opts.onBind then self.opts.onBind(self, control, option) end
	end
end

--[[
New options. Controls are reused by index; the ones left over hide (and
unbind). The chosen values stay. noApply: the caller applies (OnCreate).
]]
function ChoiceGroup:SetOptions(options, noApply)
	self.options = options or {}
	-- Controls resize while they bind; the group lays out once, after.
	self.laying = true
	for index, option in ipairs(self.options) do self:Bind(index, option) end
	self.laying = false
	for index = #self.options + 1, #self.controls do
		local control = self.controls[index]
		self:Unbind(control)
		control:Hide()
	end
	if not noApply then self:Apply() end
end

function ChoiceGroup:GetOptions()
	return self.options
end

-- Unbinds and binds every shown control again, for the consumer's previews.
function ChoiceGroup:Rebind()
	for index, option in ipairs(self.options) do
		local control = self.controls[index]
		self:Unbind(control)
		control.option = option
		if self.opts.onBind then self.opts.onBind(self, control, option) end
	end
end

-- The control showing `value`'s option, or nil.
function ChoiceGroup:GetControl(value)
	for index, option in ipairs(self.options) do
		if option.value == value then return self.controls[index] end
	end
end

-- The shown controls, in the options' order.
function ChoiceGroup:GetControls()
	local controls = {}
	for index = 1, #self.options do controls[index] = self.controls[index] end
	return controls
end

-- Sets a control's width and least height (nil: its own) and applies it when they changed.
local function Size(control, width, height)
	if control.opts.width == width and control.opts.height == height then return end
	control.opts.width, control.opts.height = width, height
	control:Apply()
end

-- Splits the controls into rows of the given cell width (nil: their own).
function ChoiceGroup:Rows(width, cell, gap)
	local rows, row, x = {}, nil, 0
	local columns = self.opts.columns
	local wrap = self.opts.wrap ~= false
	for index = 1, #self.options do
		local control = self.controls[index]
		Size(control, cell or control.optionWidth or control.baseWidth, control.baseHeight)
		local controlWidth = control:GetWidth()
		local full
		if columns then
			full = row and #row >= columns
		else
			full = row and wrap and width and x + controlWidth > width
		end
		if not row or full then
			row = {}
			rows[#rows + 1] = row
			x = 0
		end
		row[#row + 1] = control
		x = x + controlWidth + gap
	end
	return rows
end

function ChoiceGroup:OnApply(theme)
	self.laying = true
	local frame = self.frame
	local gap = self.context:Spacing(self.opts.spacing or "md")
	local rowGap = self.context:Spacing(self.opts.rowSpacing or self.opts.spacing or "md")
	local width = self:LayoutWidth(nil)
	local columns = self.opts.columns
	local cell
	if columns then
		columns = math.max(1, columns)
		-- Without a width, columns as wide as the widest control.
		if not width then
			local widest = 0
			for index = 1, #self.options do
				local control = self.controls[index]
				Size(control, control.optionWidth or control.baseWidth, control.baseHeight)
				widest = math.max(widest, control:GetWidth())
			end
			width = columns * widest + (columns - 1) * gap
		end
		-- Whole pixels, rounded down so the last column stays inside.
		local unit = Pixel.Unit(frame)
		cell = math.floor((width - (columns - 1) * gap) / columns / unit) * unit
	end
	local y, widest = 0, 0
	for rowIndex, row in ipairs(self:Rows(width, cell, gap)) do
		if rowIndex > 1 then y = y + rowGap end
		local height = 0
		for _, control in ipairs(row) do height = math.max(height, control:GetHeight()) end
		local x = 0
		for _, control in ipairs(row) do
			Size(control, control.opts.width, math.max(control.baseHeight or 0, height))
			control:ClearAllPoints()
			control:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
			x = x + control:GetWidth() + gap
		end
		widest = math.max(widest, x - gap)
		y = y + height
	end
	frame:SetSize(width or widest, y)
	self.laying = false
end

function ChoiceGroup:ApplyState()
	local disabled = self.state.disabled
	for index, option in ipairs(self.options) do
		local control = self.controls[index]
		control:SetEnabled(not (disabled or option.disabled))
		control:SetSelected(self.values[option.value] == true)
	end
end

-- A control was clicked.
function ChoiceGroup:Click(control)
	local option = control.option
	if self.released or option == nil or self.state.disabled or option.disabled then return end
	local value = option.value
	if self.opts.multiple then
		self.values[value] = not self.values[value] or nil
	else
		if self.values[value] then return end
		self.values = { [value] = true }
	end
	self:ApplyState()
	if self.opts.onChange then self.opts.onChange(self, self:GetValue(), option) end
end

-- The chosen value, or with multiple a copy of { [value] = true }.
function ChoiceGroup:GetValue()
	if not self.opts.multiple then return (next(self.values)) end
	local values = {}
	for value in pairs(self.values) do values[value] = true end
	return values
end

-- Sets the choice without calling onChange: a value (nil: none), or with
-- multiple a { [value] = true } table.
function ChoiceGroup:SetValue(value)
	self.values = {}
	if self.opts.multiple then
		for key, on in pairs(value or {}) do self.values[key] = on and true or nil end
	elseif value ~= nil then
		self.values[value] = true
	end
	if not self.released then self:ApplyState() end
end

function ChoiceGroup:IsSelected(value)
	return self.values[value] == true
end

function ChoiceGroup:OnRelease()
	for _, control in ipairs(self.controls) do
		self:Unbind(control)
		control.choiceGroup = nil
		control:Release()
	end
	self.controls = {}
	self.options = {}
	self.opts.onChange, self.opts.onBind, self.opts.onUnbind = nil, nil, nil
end

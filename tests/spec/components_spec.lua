local Helpers = require("helpers")

local function State(region) return region.__state end

local function Setup(theme)
	local FUI = Helpers.LoadLibrary()
	return FUI, FUI:New("Host", theme)
end

describe("Buttons #components", function()
	it("calls onClick, and not while disabled", function()
		local _, UI = Setup()
		local clicks = 0
		local button = UI:Button(UIParent, { text = "Go", onClick = function() clicks = clicks + 1 end })
		button:GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(1, clicks)
		button:SetEnabled(false)
		button:GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(1, clicks)
		assert.is_false(button:IsEnabled())
	end)

	it("takes its colours from the theme's variant and state", function()
		local _, UI = Setup()
		local theme = UI.theme
		local button = UI:Button(UIParent, { text = "Go", variant = "primary" })
		assert.same(theme.colors.accent, State(button.box.fill).vertexColor)
		assert.same(theme.colors.onAccent, State(button.text).textColor)
		button:SetState("hover", true)
		assert.same(theme.colors.accentHover, State(button.box.fill).vertexColor)
		button:SetEnabled(false)
		assert.same(theme.colors.textDisabled, State(button.text).textColor)
		assert.same(theme.colors.borderDisabled, State(button.box.corners.tl).vertexColor)
	end)

	it("follows the mouse: hover on enter, pressed on mouse down", function()
		local _, UI = Setup()
		local button = UI:Button(UIParent, { text = "Go" })
		local frame = button:GetFrame()
		frame:RunScript("OnEnter")
		assert.is_true(button.state.hover)
		assert.same(UI.theme.colors.borderHover, State(button.box.corners.tl).vertexColor)
		frame:RunScript("OnMouseDown", "LeftButton")
		assert.is_true(button.state.pressed)
		frame:RunScript("OnLeave")
		assert.is_false(button.state.hover)
		assert.is_false(button.state.pressed)
	end)

	it("sizes itself to the theme's control heights", function()
		local _, UI = Setup()
		assert.equals(24, UI:Button(UIParent, { text = "a", size = "sm" }):GetFrame():GetHeight())
		assert.equals(32, UI:Button(UIParent, { text = "a", size = "lg" }):GetFrame():GetHeight())
		assert.equals(140, UI:Button(UIParent, { text = "a", width = 140 }):GetFrame():GetWidth())
		local icon = UI:IconButton(UIParent, { icon = 134400 })
		assert.equals(28, icon:GetFrame():GetWidth())
	end)

	it("draws a tertiary button as a link: no box, underlined on hover", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local link = UI:Button(UIParent, { text = "Go", variant = "tertiary" })
		assert.is_false(State(link.box.fill).shown)
		assert.is_false(State(link.box.corners.tl).shown)
		assert.same(colors.accent, State(link.text).textColor)
		assert.is_false(State(link.underline).shown)
		link:GetFrame():RunScript("OnEnter")
		assert.same(colors.accentHover, State(link.text).textColor)
		assert.is_true(State(link.underline).shown)
		assert.same(colors.accentHover, State(link.underline).vertexColor)
		link:SetVariant("secondary")
		assert.is_true(State(link.box.fill).shown)
		assert.is_false(State(link.underline).shown)
	end)

	it("keeps the older variant names", function()
		local _, UI = Setup()
		assert.equals("secondary", UI:Button(UIParent, { text = "a" }):GetVariant())
		assert.equals("secondary", UI:Button(UIParent, { text = "a", variant = "default" }):GetVariant())
		assert.equals("tertiary", UI:Button(UIParent, { text = "a", variant = "ghost" }):GetVariant())
		assert.equals("icon", UI:IconButton(UIParent, { icon = 134400, variant = "ghost" }):GetVariant())
	end)

	it("only recolours an icon-only button's icon", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local button = UI:IconButton(UIParent, { symbol = "settings", finish = "plain", variant = "icon" })
		assert.is_false(State(button.box.fill).shown)
		assert.same(colors.textMuted, State(button.icon).vertexColor)
		button:GetFrame():RunScript("OnEnter")
		assert.same(colors.heading, State(button.icon).vertexColor)
		assert.equals(0, State(button.wash).vertexColor[4])
	end)
end)

--[[
A stand-in for UIPanelButtonTemplate as TradeFrameTradeButton uses it: Left,
Middle and Right art whose file the template's mouse scripts swap, a
highlight texture, a label, a hidden WarningIcon, and the button's own
OnClick and OnEnter. The mock has no Enable/Disable events, so SetEnabled
fires OnEnable and OnDisable here as the client does.
]]
local function NativeButton(opts)
	opts = opts or {}
	local button = CreateFrame("Button", nil, UIParent)
	button:SetSize(85, 22)
	for _, key in ipairs({ "Left", "Middle", "Right" }) do
		button[key] = button:CreateTexture(nil, "BACKGROUND")
		button[key]:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	end
	button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetText("Trade")
	label:SetTextColor(1, 0.82, 0, 1)
	label.GetTextColor = function(self) return unpack(self.__state.textColor) end
	button:SetFontString(label)
	button.WarningIcon = button:CreateTexture(nil, "ARTWORK")
	button.WarningIcon:Hide()
	local enabled = opts.enabled ~= false
	button.IsEnabled = function() return enabled end
	button.SetEnabled = function(self, value)
		if enabled == value then return end
		enabled = value
		self:RunScript(value and "OnEnable" or "OnDisable")
	end
	button.clicks, button.entered = 0, 0
	button:SetScript("OnClick", function(self) self.clicks = self.clicks + 1 end)
	button:SetScript("OnEnter", function(self) self.entered = self.entered + 1 end)
	button:SetScript("OnMouseDown", function(self)
		if enabled then self.Left:SetTexture("Interface\\Buttons\\UI-Panel-Button-Down") end
	end)
	return button
end

describe("ButtonSkin #components", function()
	it("styles a native button and leaves its scripts, label and regions alone", function()
		local _, UI = Setup()
		local button = NativeButton()
		local skin = UI:ButtonSkin(button, { variant = "primary" })
		local colors = UI.theme.colors
		assert.same(colors.accent, State(skin.box.fill).vertexColor)
		assert.same(colors.onAccent, State(button:GetFontString()).textColor)
		assert.equals("Trade", button:GetFontString():GetText())
		for _, key in ipairs({ "Left", "Middle", "Right" }) do assert.equals(0, button[key]:GetAlpha()) end
		assert.equals(0, button:GetHighlightTexture():GetAlpha())
		assert.equals(1, button.WarningIcon:GetAlpha())
		assert.is_false(button.WarningIcon:IsShown())
		button:RunScript("OnClick", "LeftButton")
		assert.equals(1, button.clicks)
		button:RunScript("OnEnter")
		assert.equals(1, button.entered)
		assert.is_true(skin.state.hover)
		assert.same(colors.accentHover, State(skin.box.fill).vertexColor)
		button:RunScript("OnMouseDown", "LeftButton")
		assert.equals("Interface\\Buttons\\UI-Panel-Button-Down", State(button.Left).texture)
		assert.equals(0, button.Left:GetAlpha())
		assert.same(colors.accentPressed, State(skin.box.fill).vertexColor)
		button:RunScript("OnMouseUp", "LeftButton")
		button:RunScript("OnLeave")
		assert.same(colors.accent, State(skin.box.fill).vertexColor)
	end)

	it("follows the button's own enabled state", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local off = UI:ButtonSkin(NativeButton({ enabled = false }), { variant = "primary" })
		assert.is_false(off:IsEnabled())
		assert.same(colors.textDisabled, State(off:GetFrame():GetFontString()).textColor)
		local button = NativeButton()
		local skin = UI:ButtonSkin(button, { variant = "primary" })
		button:SetEnabled(false)
		assert.is_true(skin.state.disabled)
		assert.same(colors.borderDisabled, State(skin.box.corners.tl).vertexColor)
		skin:SetEnabled(true)
		assert.is_true(button:IsEnabled())
		assert.same(colors.accent, State(skin.box.fill).vertexColor)
		assert.same(colors.onAccent, State(button:GetFontString()).textColor)
	end)

	it("keeps the button's size, thin under two cells, or takes a control height", function()
		local _, UI = Setup()
		local skin = UI:ButtonSkin(NativeButton())
		assert.equals(22, skin:GetHeight())
		assert.is_false(skin.box.opts.thin == true)
		-- Its owner makes it shorter than two cells.
		skin:GetFrame():SetHeight(1.6 * skin.box:GetMetrics())
		assert.is_true(skin.box.opts.thin)
		local tall = UI:ButtonSkin(NativeButton(), { size = "md", width = 100 })
		assert.equals(28, tall:GetHeight())
		assert.equals(100, tall:GetWidth())
		assert.is_false(tall.box.opts.thin == true)
	end)

	it("restyles on theme changes and new variants", function()
		local _, UI = Setup()
		local button = NativeButton()
		local skin = UI:ButtonSkin(button, { variant = "primary" })
		local accent = { 0.2, 0.4, 0.6, 1 }
		UI:SetTheme({ colors = { accent = accent } })
		assert.same(accent, State(skin.box.fill).vertexColor)
		skin:SetVariant("secondary")
		assert.same(UI.theme.colors.surface, State(skin.box.fill).vertexColor)
		assert.same(UI.theme.colors.text, State(button:GetFontString()).textColor)
	end)

	it("hooks and draws once when styled again", function()
		local FUI, UI = Setup()
		local button = NativeButton()
		local skin = UI:ButtonSkin(button, { variant = "primary" })
		local box, wash = skin.box, skin.wash
		local other = FUI:New("Other")
		local again = other:ButtonSkin(button, { variant = "secondary" })
		assert.equals(skin, again)
		assert.equals(box, again.box)
		assert.equals(wash, again.wash)
		assert.equals(other, again.context)
		assert.same(other.theme.colors.surface, State(box.fill).vertexColor)
		local changes = 0
		local SetState = skin.SetState
		skin.SetState = function(...) changes = changes + 1 return SetState(...) end
		button:RunScript("OnEnter")
		assert.equals(1, changes)
		assert.equals(1, button.entered)
	end)

	it("puts the stock look back on Release, and styles again after it", function()
		local _, UI = Setup()
		local button = NativeButton()
		local skin = UI:ButtonSkin(button, { variant = "primary" })
		skin:Release()
		for _, key in ipairs({ "Left", "Middle", "Right" }) do assert.equals(1, button[key]:GetAlpha()) end
		assert.equals(1, button:GetHighlightTexture():GetAlpha())
		assert.is_false(skin.box.fill:IsShown())
		assert.is_false(skin.box.corners.tl:IsShown())
		assert.is_false(skin.wash:IsShown())
		assert.same({ 1, 0.82, 0, 1 }, State(button:GetFontString()).textColor)
		assert.is_true(button:IsShown())
		button:RunScript("OnEnter")
		assert.same({ 1, 0.82, 0, 1 }, State(button:GetFontString()).textColor)
		button:RunScript("OnLeave")
		button:RunScript("OnClick", "LeftButton")
		assert.equals(1, button.clicks)
		local again = UI:ButtonSkin(button, { variant = "primary" })
		assert.equals(skin, again)
		assert.is_true(again.box.fill:IsShown())
		assert.equals(0, button.Left:GetAlpha())
		assert.same(UI.theme.colors.onAccent, State(button:GetFontString()).textColor)
	end)
end)

describe("Highlights #components", function()
	it("washes a hovered button, as unit-frames' mouseover highlight does", function()
		local _, UI = Setup()
		local button = UI:Button(UIParent, { text = "Go" })
		assert.equals(0, State(button.wash).vertexColor[4])
		button:SetState("hover", true)
		assert.same(UI.theme.colors.hover, State(button.wash).vertexColor)
		button:SetState("pressed", true)
		assert.equals(0, State(button.wash).vertexColor[4])
	end)

	it("keeps the wash on the fill, inside the border's inset", function()
		local _, UI = Setup()
		local button = UI:Button(UIParent, { text = "Go" })
		local inset = button.box:GetInset()
		assert.equals(inset, State(button.box.fill).points[1][4])
		assert.equals(-inset, State(button.box.fill).points[2][4])
		assert.same(State(button.box.fill).points, State(button.wash).points)
	end)

	it("allocates nothing on a hover, a selection or a compact icon's colour with motion off", function()
		local FUI, UI = Setup()
		FUI.motion = false
		local button = UI:Button(UIParent, { text = "Go" })
		local icon = UI:Icon(UIParent, { compact = true, size = 24, texture = 134400 })
		local on = false
		local function Toggled(run)
			return Helpers.LibraryAllocated(function()
				on = not on
				run(on)
			end)
		end
		assert.equals(0, Toggled(function(on) button:SetState("hover", on) end), "hover")
		assert.equals(0, Toggled(function(on) button:SetSelected(on) end), "selected")
		assert.equals(0, Toggled(function(on) icon:SetBorderColor(on and "accent" or "border") end), "compact icon")
	end)

	it("glows around a selected button in the border's shape", function()
		local FUI, UI = Setup()
		local button = UI:Button(UIParent, { text = "Go" })
		assert.is_nil(button.box.glows)
		button:SetSelected(true)
		local glows = button.box.glows
		-- One per corner and edge, around the same piece as its line.
		assert.equals(8, (function() local n = 0 for _ in pairs(glows) do n = n + 1 end return n end)())
		local corner = glows["corner.tl"]
		assert.equals(FUI:Media("Shadows"), State(corner).texture)
		assert.equals("ADD", State(corner).blendMode)
		assert.equals(button.box.corners.tl, State(corner).points[1][2])
		assert.equals("BORDER", State(corner).layer)
		local accent, opacity = UI.theme.colors.accent, UI.theme.glow.opacity
		-- One alpha per texture: the vertex alpha carries the opacity.
		assert.same({ accent[1], accent[2], accent[3], opacity }, State(corner).vertexColor)
		assert.equals(opacity, Helpers.GlowAlpha(corner))
		button:SetSelected(false)
		assert.equals(0, Helpers.GlowAlpha(corner))
	end)
end)

describe("Checkboxes #components", function()
	it("toggles on click and reports the change", function()
		local _, UI = Setup()
		local changes = {}
		local checkbox = UI:Checkbox(UIParent, { label = "Option", onChange = function(_, checked) changes[#changes + 1] = checked end })
		assert.is_false(checkbox:GetChecked())
		assert.is_false(State(checkbox.check).shown)
		checkbox:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(checkbox:GetChecked())
		assert.is_true(State(checkbox.check).shown)
		-- Blizzard's own tick, as in the addon list, untinted.
		assert.equals("checkmark-minimal", State(checkbox.check).atlas)
		assert.is_nil(State(checkbox.check).vertexColor)
		checkbox:SetEnabled(false)
		assert.equals("checkmark-minimal-disabled", State(checkbox.check).atlas)
		checkbox:SetChecked(false, true)
		assert.same({ true }, changes)
	end)

	it("ignores clicks while disabled", function()
		local _, UI = Setup()
		local checkbox = UI:Checkbox(UIParent, { label = "Option", disabled = true })
		checkbox:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(checkbox:GetChecked())
		-- Dimmed, still readable.
		assert.equals(0.55, checkbox.label:GetFrame():GetAlpha())
	end)
end)

describe("Compact checkboxes #components", function()
	-- Calls from the checkbox and the border pieces it sets: `run` makes or
	-- changes a box, and runs once per file counted (a hook counts one).
	local function Calls(run)
		return Helpers.CountClientCalls("Components/Checkbox", run) + Helpers.CountClientCalls("Border/Pieces", run)
	end

	it("toggles on click, calls onChange unless silent, and draws the box from line pieces", function()
		local _, UI = Setup({ preset = "gold" })
		local changes = {}
		local box = UI:Checkbox(UIParent, { compact = true, onChange = function(_, checked) changes[#changes + 1] = checked end })
		assert.is_nil(box.box)
		assert.equals(4, #box.corners)
		assert.same(UI.theme.colors.border, State(box.corners[1]).vertexColor)
		assert.equals("checkmark-minimal", State(box.check).atlas)
		assert.is_false(State(box.check).shown)
		box:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(box:GetChecked())
		assert.is_true(State(box.check).shown)
		box:SetChecked(false, true)
		assert.same({ true }, changes)
		box:SetEnabled(false)
		box:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(box:GetChecked())
		assert.same(UI.theme.colors.borderDisabled, State(box.corners[4]).vertexColor)
		assert.equals("checkmark-minimal-disabled", State(box.check).atlas)
	end)

	it("is two border cells square", function()
		local _, UI = Setup()
		local box = UI:Checkbox(UIParent, { compact = true, checked = true })
		assert.is_true(box:GetChecked())
		local size = UI:BorderSize(UIParent)
		assert.equals(2 * size, box:GetWidth())
		assert.equals(size, State(box.corners[1]).width)
	end)

	it("costs a list row few client calls to make and to set", function()
		local _, UI = Setup()
		local row = CreateFrame("Button", nil, UIParent)
		local size = 2 * UI:BorderSize(row)
		local box
		assert.equals(35, Calls(function() box = UI:Checkbox(row, { compact = true, size = size }) end))
		assert.equals(31, Calls(function() UI:Checkbox(row, { compact = true, size = size, fill = false }) end))
		-- Checking and unchecking: the tick shows or hides.
		assert.equals(1, Helpers.CountClientCalls("Components/Checkbox", function() box:SetChecked(not box:GetChecked()) end))
		assert.equals(0, Helpers.CountClientCalls("Components/Checkbox", function() box:SetChecked(box:GetChecked()) end))
		assert.equals(6, Calls(function() box:Apply() end))
	end)
end)

describe("Compact icons #components", function()
	-- Calls from every library file (CreateFrame not counted): the icon, the
	-- pieces it sets, and a full Icon's Box and Motion.
	local function Calls(run)
		return Helpers.CountClientCalls(Helpers.LIBRARY, run)
	end

	-- KB of Lua memory `run` allocates, with the collector stopped.
	local function Allocated(run)
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		run()
		local after = collectgarbage("count")
		collectgarbage("restart")
		return after - before
	end

	it("draws the icon inset in four chamfered corner quarters, without a Box", function()
		local FUI, UI = Setup()
		local size = UI:BorderSize(UIParent)
		local icon = UI:Icon(UIParent, { compact = true, size = 16, texture = 134400, count = 5 })
		assert.is_nil(icon.box)
		assert.is_nil(icon.edges)
		assert.equals(16, icon:GetWidth())
		assert.equals(4, #icon.corners)
		local corner = State(icon.corners[2])
		assert.equals(FUI:Media("Rails"), corner.texture)
		assert.equals("TOPRIGHT", corner.points[1][1])
		-- A quarter each: the corners meet without overlapping.
		assert.equals(8, corner.width)
		assert.same(UI.theme.colors.border, corner.vertexColor)
		local inset = UI.theme.border.inset * size / 14
		assert.equals(inset, State(icon.texture).points[1][4])
		assert.equals(-inset, State(icon.texture).points[2][4])
		assert.equals(134400, State(icon.texture).texture)
		assert.equals("5", State(icon.count).text)
		assert.equals("ARTWORK", State(icon.count).layer)
		icon:SetBorderColor({ 0.64, 0.21, 0.93, 1 })
		assert.same({ 0.64, 0.21, 0.93, 1 }, State(icon.corners[4]).vertexColor)
	end)

	it("adds the edges when it is bigger than two cells", function()
		local _, UI = Setup()
		local size = UI:BorderSize(UIParent)
		local icon = UI:Icon(UIParent, { compact = true, size = 2 * size + 10 })
		assert.equals(size, State(icon.corners[1]).width)
		assert.equals(4, #icon.edges)
		assert.same(UI.theme.colors.border, State(icon.edges[1]).vertexColor)
	end)

	it("keeps the Icon API: texture, count, tooltip, state and theme", function()
		local _, UI = Setup()
		local icon = UI:Icon(UIParent, { compact = true, size = 18, texture = 134400 })
		assert.is_nil(icon.count)
		icon:SetCount(1)
		assert.is_nil(icon.count)
		icon:SetCount(20)
		assert.equals("20", State(icon.count).text)
		icon:SetTexture(134401)
		assert.equals(134401, State(icon.texture).texture)
		local frame = icon:GetFrame()
		local tooltip = Helpers.StubTooltip()
		icon:SetTooltip({ itemID = 6948 })
		frame:RunScript("OnEnter")
		assert.same({ "SetItemByID", 6948 }, tooltip.calls[2])
		assert.is_true(tooltip.shown)
		frame:RunScript("OnLeave")
		assert.is_false(tooltip.shown)
		-- A caller's tint stays until the icon is disabled.
		icon.texture:SetDesaturated(true)
		UI:SetTheme({ preset = "gold" })
		assert.is_true(State(icon.texture).desaturated)
		assert.same(UI.theme.colors.border, State(icon.corners[1]).vertexColor)
		icon:SetEnabled(false)
		assert.equals(0.5, icon.texture:GetAlpha())
		icon:SetEnabled(true)
		assert.is_false(State(icon.texture).desaturated)
		assert.equals(1, icon.texture:GetAlpha())
		icon:Release()
		assert.is_false(frame:IsShown())
	end)

	it("costs a list row few client calls and little Lua memory", function()
		local _, UI = Setup()
		local row = CreateFrame("Frame", nil, UIParent)
		local borderSize = UI:BorderSize(row)
		local icon
		local function Make(opts)
			opts.compact, opts.size, opts.borderSize = true, 16, opts.borderSize == nil and borderSize or nil
			return function() icon = UI:Icon(row, opts) end
		end
		assert.equals(30, Calls(Make({ texture = 134400 })))
		assert.equals(31, Calls(Make({ texture = 134400, borderSize = false })))
		assert.equals(35, Calls(Make({ texture = 134400, count = 5 })))
		assert.equals(33, Calls(Make({ texture = 134400, tooltip = "Hearthstone" })))
		assert.equals(2, Calls(function() icon:SetTexture(134401) end))
		assert.equals(4, Calls(function() icon:SetBorderColor("borderStrong") end))
		assert.equals(5, Calls(function() icon:SetCount(3) end))
		assert.equals(1, Calls(function() icon:SetCount(4) end))
		-- Over two cells it adds the edges.
		assert.equals(54, Calls(function() UI:Icon(row, { compact = true, size = 40, borderSize = borderSize }) end))
		-- A full Icon, with its Box and Motion: about 70.
		assert.is_true(2 * 30 < Calls(function() UI:Icon(row, { size = 16, texture = 134400, overlay = false }) end))
		local compact = Allocated(Make({ texture = 134400 }))
		local full = Allocated(function() UI:Icon(row, { size = 16, texture = 134400, overlay = false }) end)
		assert.is_true(compact < full / 2, ("%.2f KB against %.2f KB"):format(compact, full))
	end)
end)

describe("Compact borders on a caller's frame #components", function()
	-- An aura button as unit-frames makes it: the icon frame, and a cover
	-- above its cooldown swipe that holds the border.
	local function AuraButton(width, height)
		local button = CreateFrame("Button", nil, UIParent)
		button:SetSize(width, height or width)
		local cover = CreateFrame("Frame", nil, button)
		cover:SetAllPoints()
		return button, cover
	end

	-- Calls of `name` on `frame` while `run` runs.
	local function Watch(frames, names, run)
		local count = 0
		for _, frame in ipairs(frames) do
			for _, name in ipairs(names) do
				local method = frame[name]
				rawset(frame, name, function(...)
					count = count + 1
					return method(...)
				end)
			end
		end
		local ok, err = pcall(run)
		for _, frame in ipairs(frames) do
			for _, name in ipairs(names) do rawset(frame, name, nil) end
		end
		assert(ok, err)
		return count
	end

	it("dresses a caller's frame: no frame made, no size set or read, nothing measured", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		local button, cover = AuraButton(24, 18)
		Helpers.SetSecretScale(button, 1)
		Helpers.SetSecretSize(button, 24, 18)
		local border
		local reads = Watch({ button, cover }, {
			"SetSize", "SetWidth", "SetHeight", "GetEffectiveScale", "GetScale", "GetWidth", "GetHeight", "GetSize", "GetRect",
		}, function()
			local made = Helpers.CountFrameCalls(function()
				border = UI:CompactBorder(cover, { anchor = button, width = 24, height = 18, borderSize = cell })
			end)
			assert.equals(0, made)
		end)
		assert.equals(0, reads)
		local lines = border:GetTextures()
		-- Non-square: each corner takes half of each side, up to one cell.
		local corner = State(lines[1])
		assert.equals(cover, lines[1]:GetParent())
		assert.same({ "TOPLEFT", button, "TOPLEFT", 0, 0 }, corner.points[1])
		assert.equals(math.min(12, cell), corner.width)
		assert.equals(9, corner.height)
		assert.equals("OVERLAY", corner.layer)
		assert.has_error(function() UI:CompactBorder(cover, { size = 24 }) end)
	end)

	it("draws 4 line pieces up to two cells and 8 above, for 24 calls (48 above)", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		for _, size in ipairs({ 12, 16, 20, 24, 40 }) do
			local _, cover = AuraButton(size)
			local border
			local calls = Helpers.CountClientCalls(Helpers.LIBRARY, function()
				border = UI:CompactBorder(cover, { size = size, borderSize = cell })
			end)
			local over = size > 2 * cell
			assert.equals(over and 8 or 4, #border:GetTextures(), "size " .. size)
			assert.equals(over and 48 or 24, calls, "size " .. size)
		end
		-- Wide and short: only the long sides get their edges.
		local _, cover = AuraButton(40, 16)
		assert.equals(6, #UI:CompactBorder(cover, { width = 40, height = 16, borderSize = cell }):GetTextures())
	end)

	it("never touches its pieces after setup with tint = false", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		local _, cover = AuraButton(40)
		local border = UI:CompactBorder(cover, { size = 40, borderSize = cell, tint = false, color = "accent", glow = "danger", fill = "panel" })
		local lines, glows, fill = border:GetTextures()
		assert.equals(8, #lines)
		assert.equals(8, #glows)
		assert.is_not_nil(fill)
		assert.same(UI.theme.colors.accent, State(lines[5]).vertexColor)
		local pieces = { fill }
		for _, list in ipairs({ lines, glows }) do
			for _, texture in ipairs(list) do pieces[#pieces + 1] = texture end
		end
		local touched = Watch(pieces, { "SetVertexColor", "Show", "Hide", "SetShown" }, function()
			UI:SetTheme({ preset = "gold" })
		end)
		assert.equals(0, touched)
		assert.has_error(function() border:SetColor("danger") end)
		assert.has_error(function() border:SetShown(false) end)
		assert.has_error(function() border:SetGlowColor(1, 0, 0, 1) end)
	end)

	it("adds glow pieces that stay ADD, and a fill inside the inset", function()
		local FUI, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		for _, size in ipairs({ 16, 40 }) do
			local _, cover = AuraButton(size)
			local border = UI:CompactBorder(cover, { size = size, borderSize = cell, glow = true, fill = "panel" })
			local lines, glows, fill = border:GetTextures()
			assert.equals(#lines, #glows)
			local reach = FUI.Atlas.pad * cell / 14
			local first = State(glows[1])
			assert.equals("ADD", first.blendMode)
			assert.equals("ARTWORK", first.layer)
			assert.same({ "TOPLEFT", cover, "TOPLEFT", -reach, reach }, first.points[1])
			-- One alpha per texture: the opacity replaces the colour's alpha.
			local accent, opacity = UI.theme.colors.accent, UI.theme.glow.opacity
			assert.same({ accent[1], accent[2], accent[3], opacity }, first.vertexColor)
			assert.equals(opacity, glows[1]:GetAlpha())
			border:SetGlowColor(1, 0, 0, 1)
			for _, piece in ipairs(glows) do
				assert.equals("ADD", State(piece).blendMode)
				assert.same({ 1, 0, 0, opacity }, State(piece).vertexColor)
			end
			local inset = UI.theme.border.inset * cell / 14
			assert.same({ "TOPLEFT", cover, "TOPLEFT", inset, -inset }, State(fill).points[1])
			assert.equals("BACKGROUND", State(fill).layer)
			assert.same(UI.theme.colors.panel, State(fill).vertexColor)
		end
	end)

	it("restyles with tint: colours, raw colours and shown", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		local _, cover = AuraButton(24)
		local border = UI:CompactBorder(cover, { size = 24, borderSize = cell, glow = true })
		local lines, glows = border:GetTextures()
		assert.same(UI.theme.colors.border, State(lines[1]).vertexColor)
		border:SetColor("accent")
		assert.same(UI.theme.colors.accent, State(lines[4]).vertexColor)
		assert.equals(0, Helpers.CountClientCalls(Helpers.LIBRARY, function() border:SetColor("accent") end))
		border:SetColorRGBA(0.2, 0.4, 0.6, 1)
		assert.same({ 0.2, 0.4, 0.6, 1 }, State(lines[2]).vertexColor)
		border:SetShown(false)
		assert.is_false(lines[1]:IsShown())
		assert.is_false(glows[1]:IsShown())
		border:SetShown(true)
		assert.is_true(lines[1]:IsShown())
	end)
end)

-- The aura rows of the unit-frame budgets (see border_spec, "Unit-frame budgets").
describe("Unit-frame budgets: aura borders #components #budgets", function()
	local function Aura(size)
		local button = CreateFrame("Button", nil, UIParent)
		button:SetSize(size, size)
		local cover = CreateFrame("Frame", nil, button)
		cover:SetAllPoints()
		return button, cover
	end

	it("border textures per aura icon: 4, 8 above two cells; no frame made", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		for _, size in ipairs({ 12, 16, 20, 24, 40 }) do
			local button, cover = Aura(size)
			local made = Helpers.CountFrameCalls(function()
				UI:CompactBorder(cover, { anchor = button, size = size, borderSize = cell, tint = false })
			end)
			assert.equals(0, made)
			assert.equals(size > 2 * cell and 8 or 4, #Helpers.Textures(cover), "size " .. size)
		end
	end)

	it("resizes on its own pieces: edges come once and fold away, the same size costs 0 calls", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		local button, cover = Aura(16)
		local border = UI:CompactBorder(cover, { anchor = button, size = 16, borderSize = cell, glow = true, fill = "panel" })
		local lines, glows = border:GetTextures()
		local corners = { lines[1], lines[2], lines[3], lines[4] }
		assert.equals(4, #lines)
		local made = Helpers.CountFrameCalls(function() border:Resize(40, 40) end)
		assert.equals(0, made)
		-- The same corners, cropped again, and the four edges with their glows.
		for index, corner in ipairs(corners) do assert.equals(corner, lines[index]) end
		assert.equals(8, #lines)
		assert.equals(8, #glows)
		assert.equals(math.min(20, cell), lines[1]:GetWidth())
		local top = State(lines[5])
		assert.equals("TOPRIGHT", top.points[2][3])
		assert.same(State(lines[1]).vertexColor, top.vertexColor)
		-- Back to 16: no texture made, the edges and their glows fold to nothing.
		local count = #Helpers.Textures(cover)
		border:Resize(16, 16)
		assert.equals(count, #Helpers.Textures(cover))
		for index = 5, 8 do
			local points = State(lines[index]).points
			assert.same({ "TOPLEFT", button, "TOPLEFT" }, { unpack(points[1], 1, 3) })
			assert.same({ "BOTTOMRIGHT", button, "TOPLEFT" }, { unpack(points[2], 1, 3) })
			assert.same({ "BOTTOMRIGHT", button, "TOPLEFT" }, { unpack(State(glows[index]).points[2], 1, 3) })
		end
		assert.equals(0, Helpers.CountClientCalls("FramesUI/", function() border:Resize(16, 16) end))
		-- A new borderSize (a new scale) moves the fill's inset.
		border:Resize(16, 16, 2 * cell)
		local inset = UI.theme.border.inset * 2 * cell / 14
		assert.same({ "TOPLEFT", button, "TOPLEFT", inset, -inset }, State(select(3, border:GetTextures())).points[1])
	end)

	it("dispel registrations: the texture set never changes after setup", function()
		local _, UI = Setup()
		local cell = UI:BorderSize(UIParent)
		local button, cover = Aura(24)
		local border = UI:CompactBorder(cover, { anchor = button, size = 24, borderSize = cell, glow = true })
		local lines, glows = border:GetTextures()
		local before = {}
		for index, texture in ipairs(lines) do before[index] = texture end
		border:SetColor("accent")
		border:SetColorRGBA(1, 0, 0, 1)
		border:SetShown(false)
		border:SetShown(true)
		UI:SetTheme({ preset = "gold" })
		local after, afterGlows = border:GetTextures()
		assert.equals(lines, after)
		assert.equals(glows, afterGlows)
		assert.same(before, after)
	end)
end)

describe("Text, panels, dividers and icons #components", function()
	it("sets fonts and colours from the text style", function()
		local _, UI = Setup()
		local heading = UI:Heading(UIParent, { text = "Title", level = 2 })
		local font = State(heading.frame).font
		assert.equals(15, font[2])
		assert.is_true(font[1]:find("FramesUI\\Fonts\\RobotoCondensed%-Bold%.ttf$") ~= nil, font[1])
		local body = UI:Text(UIParent, { text = "Body" })
		assert.is_true(State(body.frame).font[1]:find("RobotoCondensed%-Regular%.ttf$") ~= nil)
		assert.same(UI.theme.colors.heading, State(heading.frame).textColor)
		local paragraph = UI:Paragraph(UIParent, { text = "Long", width = 200 })
		assert.same(UI.theme.colors.textMuted, State(paragraph.frame).textColor)
	end)

	it("gives a titled panel a header rail that meets the walls", function()
		local FUI, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 300, height = 200, title = "Settings" })
		assert.equals(FUI:Media("Rails"), State(panel.rail.textures.fromPiece).texture)
		assert.equals("outer", panel.box.opts.shadow)
		assert.is_not_nil(panel:GetContent())
		assert.equals("Settings", panel.title:GetText())
	end)

	it("makes room on a panel's right wall for a side tab", function()
		local _, UI = Setup()
		local panel = UI:Panel(UIParent, {
			width = 300, height = 200, title = "Party", corners = { tr = false },
			edgeStart = { right = 64 }, railEnds = { "tee", "cap" },
		})
		assert.equals(64, panel.box.opts.edgeStart.right)
		assert.same({ "tee", "cap" }, panel.rail.opts.ends)
		local tab = UI:Button(UIParent, {
			width = 36, height = 64, variant = "tab", shadow = "outer", halo = "both",
			corners = { tl = "through", bl = "joinChamfer" }, open = { left = true },
		})
		assert.equals("outer", tab.box.opts.shadow)
		assert.is_true(tab.box.opts.open.left)
		-- In the panel's colours in every state, so the two read as one shape.
		for _, state in ipairs({ "hover", "pressed" }) do
			tab:SetState(state, true)
			assert.equals("panel", tab.box.fillToken, state)
			assert.equals("border", tab.box.borderToken, state)
		end
		assert.is_false(UI:Button(UIParent, { text = "Go" }).box.opts.shadow)
	end)

	it("draws a divider as a fading rail with a shadow", function()
		local _, UI = Setup()
		local divider = UI:Divider(UIParent, {})
		assert.equals("fade", divider.rail.opts.ends)
		assert.equals("inner", divider.rail.opts.shadow)
		assert.equals(divider.rail:GetMetrics(), divider:GetFrame():GetHeight())
	end)

	it("frames an icon in a recolourable border", function()
		local _, UI = Setup()
		local icon = UI:Icon(UIParent, { texture = 134400, count = 5 })
		assert.equals("5", State(icon.count).text)
		icon:SetBorderColor({ 0.64, 0.21, 0.93, 1 })
		assert.same({ 0.64, 0.21, 0.93, 1 }, State(icon.box.corners.tl).vertexColor)
	end)

	it("restyles every widget of a context on a theme change, and none of another", function()
		local FUI, UI = Setup()
		local other = FUI:New("Other")
		local mine = UI:Button(UIParent, { text = "Mine" })
		local theirs = other:Button(UIParent, { text = "Theirs" })
		UI:SetTheme({ preset = "gold" })
		assert.same(UI.theme.colors.surface, State(mine.box.fill).vertexColor)
		assert.same(other.theme.colors.surface, State(theirs.box.fill).vertexColor)
		assert.is_false(UI.theme.colors.surface[1] == other.theme.colors.surface[1])
	end)

	it("stops restyling a released widget", function()
		local _, UI = Setup()
		local button = UI:Button(UIParent, { text = "Gone" })
		button:Release()
		assert.is_false(State(button:GetFrame()).shown)
		assert.has_no_error(function() UI:SetTheme({ preset = "gold" }) end)
	end)
end)

describe("Fields #components", function()
	it("shows a placeholder while empty and reports edits", function()
		local _, UI = Setup()
		local seen
		local input = UI:Input(UIParent, { placeholder = "Name", onChange = function(_, text) seen = text end })
		assert.is_true(State(input.placeholder).shown)
		input:SetText("Thrall")
		input.edit:RunScript("OnTextChanged", true)
		assert.equals("Thrall", seen)
		assert.is_false(State(input.placeholder).shown)
		assert.equals("Thrall", input:GetText())
	end)

	it("takes the accent border and a glow while focused", function()
		local _, UI = Setup()
		local input = UI:Input(UIParent, {})
		assert.is_nil(input.box.glows)
		input.edit:RunScript("OnEditFocusGained")
		assert.same(UI.theme.colors.accent, State(input.box.corners.tl).vertexColor)
		assert.equals(UI.theme.glow.opacity, Helpers.GlowAlpha(input.box.glows["corner.tl"]))
		input.edit:RunScript("OnEditFocusLost")
		assert.same(UI.theme.colors.border, State(input.box.corners.tl).vertexColor)
		assert.equals(0, Helpers.GlowAlpha(input.box.glows["corner.tl"]))
	end)

	it("gives a search box a clear button once it has text", function()
		local FUI, UI = Setup()
		local search = UI:SearchBox(UIParent, {})
		assert.equals("Search", State(search.placeholder).text)
		assert.equals(FUI:Media("Icons"), State(search.glass).texture)
		assert.is_false(State(search.clear).shown)
		search:SetText("ore")
		search.edit:RunScript("OnTextChanged", true)
		assert.is_true(State(search.clear).shown)
		search.clear:RunScript("OnClick")
		search.edit:RunScript("OnTextChanged", false)
		assert.equals("", search:GetText())
		assert.is_false(State(search.clear).shown)
	end)
end)

describe("Select #components", function()
	local OPTIONS = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" }, { value = "c", label = "Gamma" } }

	it("picks one option and closes its list", function()
		local _, UI = Setup()
		local picked
		local select = UI:Select(UIParent, { options = OPTIONS, value = "a", onChange = function(_, value) picked = value end })
		assert.equals("Alpha", State(select.text).text)
		select.control:RunScript("OnClick")
		assert.is_true(select:IsOpen())
		assert.is_true(State(select.rows[1].check).shown)
		select.rows[2]:RunScript("OnClick")
		assert.equals("b", picked)
		assert.equals("b", select:GetValue())
		assert.equals("Beta", State(select.text).text)
		assert.is_false(select:IsOpen())
	end)

	it("toggles several options and stays open with multiple", function()
		local _, UI = Setup()
		local changes = 0
		local select = UI:Select(UIParent, {
			options = OPTIONS, multiple = true, placeholder = "Letters", onChange = function() changes = changes + 1 end,
		})
		assert.equals("Letters", State(select.text).text)
		select:Open()
		select.rows[1]:RunScript("OnClick")
		select.rows[3]:RunScript("OnClick")
		assert.is_true(select:IsOpen())
		assert.same({ a = true, c = true }, select:GetValue())
		assert.equals("Alpha, Gamma", State(select.text).text)
		select.rows[2]:RunScript("OnClick")
		assert.equals("3 selected", State(select.text).text)
		select.rows[1]:RunScript("OnClick")
		assert.same({ b = true, c = true }, select:GetValue())
		assert.equals(4, changes)
	end)

	it("closes on a click elsewhere and skips disabled options", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { options = { { value = "a" }, { value = "b", disabled = true } } })
		select:Open()
		select.rows[2]:RunScript("OnClick")
		assert.is_nil(select:GetValue())
		assert.is_true(select:IsOpen())
		select.catcher:RunScript("OnClick")
		assert.is_false(select:IsOpen())
		assert.is_false(State(select.catcher).shown)
	end)
end)

describe("Close buttons #components", function()
	it("hides its target, or calls onClick instead", function()
		local FUI, UI = Setup()
		local card = CreateFrame("Frame", nil, UIParent)
		local close = UI:CloseButton(card, {})
		assert.equals(FUI:Media("Icons"), State(close.icon).texture)
		-- The theme's xs height, and never under two border sizes.
		assert.equals(math.max(18, 2 * close.box:GetMetrics()), close:GetFrame():GetHeight())
		assert.equals(close:GetFrame():GetHeight(), close:GetFrame():GetWidth())
		close:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(State(card).shown)
		local called = false
		UI:CloseButton(card, { onClick = function() called = true end }):GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(called)
	end)

	it("is cut into a closable card's corner, or sits in its header", function()
		local FUI, UI = Setup()
		local card = UI:Panel(UIParent, { width = 200, height = 80, closable = true })
		assert.is_true(card.close:IsA(FUI.Widgets.CornerClose))
		-- A rail down from the top edge, a chamfered turn, a rail across to the wall.
		assert.same({ "tee", "none" }, card.close.down.opts.ends)
		assert.equals("turn.ne.chamfer", card.close.turn.opts.name)
		local _, texel = card.box:GetMetrics()
		local side = UI.theme.controls.xs
		assert.same({ card:GetFrame(), "TOPRIGHT", -(side + 5 * texel), 0 }, card.close.down.opts.from)
		assert.same({ card:GetFrame(), "TOPRIGHT", 0, -side }, card.close.across.opts.to)
		-- The square has its own grey, lighter under the mouse.
		assert.same(UI.theme.colors.closeFill, State(card.close.fill).vertexColor)
		card.close:GetFrame():RunScript("OnEnter")
		assert.same(UI.theme.colors.closeFillHover, State(card.close.fill).vertexColor)
		card.close:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(State(card:GetFrame()).shown)
		local window = UI:Panel(UIParent, { width = 200, height = 80, title = "Window", closable = true })
		assert.equals(window:GetHeader(), State(window.close:GetFrame()).points[1][2])
	end)
end)

describe("Layers, bevels and inner shadows #components", function()
	it("draws a box's lines above its host's content, and its fill under it", function()
		local FUI, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		local box = UI:Box(frame, {})
		local overlay = FUI.Pieces.Overlay(frame)
		assert.equals(overlay, box.corners.tl:GetParent())
		assert.equals(overlay, box.edges.top:GetParent())
		assert.equals(frame, box.fill:GetParent())
		local content = CreateFrame("Frame", nil, frame)
		assert.is_true(overlay:GetFrameLevel() > content:GetFrameLevel())
	end)

	it("puts rails on the same overlay as the box, so tees stay on top of walls", function()
		local FUI, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		UI:Box(frame, {})
		local rail = UI:Rail(frame, {
			axis = "h", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 }, ends = "tee",
		})
		assert.equals(FUI.Pieces.Overlay(frame), rail.textures.fromPiece:GetParent())
	end)

	it("gives buttons a flat fill and an inner shadow, bevelled on request", function()
		local FUI, UI = Setup()
		local button = UI:Button(UIParent, { text = "Go" })
		assert.is_nil(State(button.box.fill).texture)
		assert.equals(FUI:Media("Fill"), State(UI:Button(UIParent, { text = "Go", bevel = true }).box.fill).texture)
		local inset = button.box.insets["corner.tl"]
		assert.equals(FUI:Media("Shadows"), State(inset).texture)
		assert.same({ 0, 0, 0, 1 }, State(inset).vertexColor)
		local flat = UI:Button(UIParent, { text = "Go", bevel = false, inset = false })
		assert.is_nil(State(flat.box.fill).texture)
		assert.is_nil(flat.box.insets)
	end)
end)

describe("Theme and texture details #components", function()
	it("gives the gold and bagsmith themes their own colours for every token the components use", function()
		local FUI = Setup()
		for _, preset in ipairs({ "gold", "bagsmith" }) do
			local colors = FUI.Theme.presets[preset].colors
			for _, token in ipairs({ "accentBorder", "closeFill", "closeFillHover", "accent", "border", "surface" }) do
				assert.is_not_nil(colors[token], preset .. " " .. token)
			end
		end
	end)

	it("draws line art sampled nearest, so tees never smear into their base", function()
		local FUI = Setup()
		local args
		local texture = { SetTexture = function(_, ...) args = { ... } end, SetTexCoord = function() end }
		FUI.Pieces.SetRail(texture, "tee.h3.s")
		assert.same({ FUI:Media("Rails"), "CLAMP", "CLAMP", "NEAREST" }, args)
	end)
end)

describe("Checkbox tick #components", function()
	it("centres the tick's art, not its atlas cell", function()
		local _, UI = Setup()
		local checkbox = UI:Checkbox(UIParent, { label = "Option", checked = true })
		local point = State(checkbox.check).points[1]
		local tick = State(checkbox.check).width
		assert.equals("CENTER", point[1])
		assert.is_true(math.abs(point[4] + 0.1 * tick) < 1e-9)
		assert.is_true(math.abs(point[5] + 0.1 * tick) < 1e-9)
	end)
end)

-- The calls the mock recorded for a client method it doesn't model.
local function Calls(region, name)
	local found = {}
	for _, call in ipairs(region.__calls) do
		if call[1] == name then found[#found + 1] = call end
	end
	return found
end

describe("Windows #components", function()
	it("moves a movable panel by its header, and a headerless one by itself", function()
		local _, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 300, height = 200, title = "Bags", movable = true })
		local frame, header = panel:GetFrame(), panel:GetHeader()
		header:RunScript("OnDragStart")
		header:RunScript("OnDragStop")
		assert.equals(1, #Calls(frame, "StartMoving"))
		assert.equals(1, #Calls(frame, "StopMovingOrSizing"))
		assert.same({ "SetClampedToScreen", true }, Calls(frame, "SetClampedToScreen")[1])
		local card = UI:Panel(UIParent, { width = 200, height = 100, movable = true })
		card:GetFrame():RunScript("OnDragStart")
		assert.equals(1, #Calls(card:GetFrame(), "StartMoving"))
	end)

	it("moves its target with a drag handle, and not while disabled", function()
		local _, UI = Setup()
		local window = CreateFrame("Frame", nil, UIParent)
		local handle = UI:DragHandle(window, {})
		assert.equals(UI.theme.controls.xs, handle:GetWidth())
		assert.same(UI.theme.colors.textMuted, State(handle.icon).vertexColor)
		handle:GetFrame():RunScript("OnDragStart")
		assert.equals(1, #Calls(window, "StartMoving"))
		handle:SetEnabled(false)
		handle:GetFrame():RunScript("OnDragStart")
		assert.equals(1, #Calls(window, "StartMoving"))
		assert.same(UI.theme.colors.textDisabled, State(handle.icon).vertexColor)
	end)

	it("sizes a resizable panel from its corner grip, within its bounds", function()
		local _, UI = Setup()
		local sizes = {}
		local panel = UI:Panel(UIParent, {
			width = 300, height = 200, title = "Log", resizable = true, minWidth = 200, minHeight = 150,
			onResize = function(_, width, height) sizes[#sizes + 1] = { width, height } end,
		})
		local frame, grip = panel:GetFrame(), panel.grip:GetFrame()
		assert.same({ "SetResizeBounds", 200, 150 }, Calls(frame, "SetResizeBounds")[1])
		assert.equals("BOTTOMRIGHT", State(grip).points[1][1])
		grip:RunScript("OnMouseDown", "LeftButton")
		assert.same({ "StartSizing", "BOTTOMRIGHT" }, Calls(frame, "StartSizing")[1])
		grip:RunScript("OnMouseUp", "LeftButton")
		assert.equals(1, #Calls(frame, "StopMovingOrSizing"))
		frame:RunScript("OnSizeChanged", 320, 240)
		assert.same({ 320, 240 }, sizes[#sizes])
	end)
end)

describe("TextBox #components", function()
	it("edits several lines in a scroll frame, Enter starting a new line", function()
		local _, UI = Setup()
		local seen
		local box = UI:TextBox(UIParent, {
			width = 200, height = 80, placeholder = "Notes", onChange = function(_, text) seen = text end,
		})
		assert.same({ "SetMultiLine", true }, Calls(box.edit, "SetMultiLine")[1])
		assert.equals(box.scroll, box.edit:GetParent())
		assert.is_nil(box.edit:GetScript("OnEnterPressed"))
		assert.is_true(State(box.placeholder).shown)
		box:SetText("Line one\nLine two")
		box.edit:RunScript("OnTextChanged", true)
		assert.equals("Line one\nLine two", seen)
		assert.is_false(State(box.placeholder).shown)
	end)

	it("puts its scroll area flush inside the border and pads the text", function()
		local _, UI = Setup()
		local box = UI:TextBox(UIParent, { width = 200, height = 80 })
		local inset = box.box:GetInset()
		assert.equals(200 - 2 * inset, box.area:GetFrame():GetWidth())
		assert.equals(80 - 2 * inset, box.area:GetFrame():GetHeight())
		assert.same({ "SetTextInsets", 6, 6, 6, 6 }, Calls(box.edit, "SetTextInsets")[1])
	end)

	it("scrolls to keep the cursor's line and its padding in view", function()
		local _, UI = Setup()
		local box = UI:TextBox(UIParent, { width = 200, height = 80 })
		local view = box.scroll:GetHeight()
		box.edit:RunScript("OnCursorChanged", 0, -(view + 20), 2, 14)
		assert.equals(40, box.scroll:GetVerticalScroll())
		box.edit:RunScript("OnCursorChanged", 0, -10, 2, 14)
		assert.equals(4, box.scroll:GetVerticalScroll())
		box.scroll:RunScript("OnMouseWheel", 1)
		assert.equals(0, box.scroll:GetVerticalScroll())
	end)
end)

describe("Lists #components", function()
	it("numbers its items, lines the numbers up and hangs wrapped lines under the text", function()
		local _, UI = Setup()
		local items = {}
		for index = 1, 10 do items[index] = "Item " .. index end
		local list = UI:List(UIParent, { style = "number", items = items, width = 200 })
		local first, last = list.rows[1], list.rows[10]
		assert.equals("1.", State(first.number).text)
		assert.equals("10.", State(last.number).text)
		assert.same({ "SetJustifyH", "RIGHT" }, Calls(first.number, "SetJustifyH")[1])
		assert.equals(State(first.number).width, State(last.number).width)
		assert.equals(State(first.text.frame).points[1][4], State(last.text.frame).points[1][4])
		assert.same({ "SetWordWrap", true }, Calls(first.text.frame, "SetWordWrap")[1])
		assert.same(UI.theme.colors.textMuted, State(first.number).textColor)
		assert.is_true(list:GetHeight() > 0)
	end)

	it("starts every style's text where a check list's labels start", function()
		local FUI, UI = Setup()
		local numbered = UI:List(UIParent, { style = "number", items = { "One", "Two" } })
		local bullets = UI:List(UIParent, { style = "bullet", items = { "One" } })
		local checks = UI:List(UIParent, { style = "check", width = 200, items = { "One" } })
		local check = checks.rows[1].check
		local label = State(check.label:GetFrame()).points[1]
		assert.equals(check.boxFrame, label[2])
		local start = check.boxFrame:GetWidth() + label[4]
		assert.equals(start, FUI.Widgets.Checkbox.BoxSize(UI, check.boxFrame) + FUI.Widgets.Checkbox.LABEL_GAP)
		assert.equals(start, State(numbered.rows[1].text:GetFrame()).points[1][4])
		assert.equals(start, State(bullets.rows[1].text:GetFrame()).points[1][4])
	end)

	it("draws bullets from the glyph art", function()
		local FUI, UI = Setup()
		local list = UI:List(UIParent, { style = "bullet", items = { "One", "Two" } })
		assert.equals(FUI:Media("Icons"), State(list.rows[1].bullet).texture)
		assert.same(UI.theme.colors.textMuted, State(list.rows[2].bullet).vertexColor)
	end)

	it("makes a checkbox of each item of a check list and reports changes", function()
		local _, UI = Setup()
		local seen = {}
		local list = UI:List(UIParent, {
			style = "check", width = 220, items = { "Herbs", { text = "Potions", checked = true } },
			onChange = function(_, index, checked) seen = { index, checked } end,
		})
		assert.is_false(list:IsChecked(1))
		assert.is_true(list:IsChecked(2))
		list.rows[1].check:GetFrame():RunScript("OnClick", "LeftButton")
		assert.same({ 1, true }, seen)
		assert.equals(220, list.rows[1].check:GetWidth())
		list:SetItems({ "Ore" })
		assert.equals(1, #list.rows)
		assert.is_false(list:IsChecked(1))
	end)
end)

describe("Modal #components", function()
	local function Open(UI, opts)
		local modal = UI:Modal(UIParent, opts)
		modal:Open()
		return modal
	end

	it("starts hidden in the dialog strata, with its buttons on the right", function()
		local _, UI = Setup()
		local modal = UI:Modal(UIParent, {
			title = "Delete?", text = "Gone for good.", primary = { text = "Delete" }, secondary = { text = "Cancel" },
		})
		local frame = modal:GetFrame()
		assert.is_false(modal:IsOpen())
		assert.equals("DIALOG", State(frame).strata)
		modal:Open()
		assert.is_true(modal:IsOpen())
		local primary, secondary = modal:GetButton("primary"), modal:GetButton("secondary")
		assert.equals("primary", primary:GetVariant())
		assert.equals("secondary", secondary:GetVariant())
		assert.equals("BOTTOMRIGHT", State(primary:GetFrame()).points[1][1])
		assert.equals(primary:GetFrame(), State(secondary:GetFrame()).points[1][2])
		assert.is_not_nil(modal.close)
	end)

	it("draws the bottom section with no fill and no rail line, one padding under the text", function()
		local FUI, UI = Setup()
		local modal = Open(UI, { title = "Note", text = "Hi", primary = { text = "OK" } })
		assert.equals(0, #Helpers.Textures(modal.footer))
		local padding = UI:Spacing("lg")
		local footer = UI.theme.controls.md + padding
		assert.equals(footer + padding, State(modal.content).points[2][5])
		local rails = {}
		for _, member in ipairs(UI.order) do
			if getmetatable(member) == FUI.Widgets.Rail then rails[#rails + 1] = member end
		end
		assert.same({ modal.rail }, rails)
	end)

	it("closes on a button, unless its onClick returns false, and on Escape", function()
		local _, UI = Setup()
		local closed, clicked = 0, 0
		local modal = Open(UI, {
			title = "Save?", onClose = function() closed = closed + 1 end,
			primary = { text = "Save", onClick = function() clicked = clicked + 1; return false end },
			secondary = { text = "Cancel" },
		})
		modal:GetButton("primary"):GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(1, clicked)
		assert.is_true(modal:IsOpen())
		modal:GetButton("secondary"):GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(modal:IsOpen())
		assert.equals(1, closed)
		modal:Open()
		modal:GetFrame():RunScript("OnKeyDown", "A")
		assert.is_true(modal:IsOpen())
		modal:GetFrame():RunScript("OnKeyDown", "ESCAPE")
		assert.is_false(modal:IsOpen())
		assert.equals(2, closed)
		modal:Open()
		modal.close:GetFrame():RunScript("OnClick", "LeftButton")
		assert.equals(3, closed)
	end)

	it("fits its height to the content and leaves out the close button on request", function()
		local _, UI = Setup()
		local short = Open(UI, { title = "A", contentHeight = 40, closable = false, primary = { text = "OK" } })
		local tall = Open(UI, { title = "B", contentHeight = 140, primary = { text = "OK" } })
		assert.is_nil(short.close)
		assert.is_true(math.abs(tall:GetHeight() - short:GetHeight() - 100) < 1)
	end)

	it("dims the screen under itself with a scrim that comes and goes with it", function()
		local FUI, UI = Setup()
		FUI.motion = false
		local plain = Open(UI, { title = "A", primary = { text = "OK" } })
		assert.is_nil(plain.scrim)
		local modal = UI:Modal(UIParent, { title = "B", scrim = true, primary = { text = "OK" } })
		local scrim = modal.scrim
		assert.is_false(scrim:IsShown())
		modal:Open()
		assert.is_true(scrim:IsShown())
		assert.equals("DIALOG", State(scrim).strata)
		assert.is_true(scrim:GetFrameLevel() < modal:GetFrame():GetFrameLevel())
		assert.equals(UIParent, State(scrim).points[1][2])
		assert.is_true(scrim:IsMouseEnabled())
		assert.same({ 0, 0, 0, 0.6 }, State(modal.scrimFill).colorTexture)
		scrim:RunScript("OnClick", "LeftButton")
		assert.is_true(modal:IsOpen())
		modal:Close()
		assert.is_false(scrim:IsShown())
	end)

	it("takes a scrim colour and closes on a scrim click with scrimCloses", function()
		local FUI, UI = Setup()
		FUI.motion = false
		local modal = Open(UI, { title = "B", scrim = "sunken", scrimCloses = true, primary = { text = "OK" } })
		assert.same(UI.theme.colors.sunken, State(modal.scrimFill).colorTexture)
		modal.scrim:RunScript("OnClick", "LeftButton")
		assert.is_false(modal:IsOpen())
		assert.is_false(modal.scrim:IsShown())
		modal:Release()
		assert.is_nil(modal.scrim:GetScript("OnClick"))
	end)
end)

describe("Wrapped text #components", function()
	-- The mock lays every font string out on one line; this one reports
	-- `lines` lines of 15 units, as the client does once it wraps.
	local function Wrapped(fontString, lines)
		rawset(fontString, "GetStringHeight", function() return lines * 15 end)
	end

	it("stacks list items by their wrapped height", function()
		local _, UI = Setup()
		local list = UI:List(UIParent, { style = "number", width = 160, spacing = 4, items = { "One", "Two", "Three" } })
		Wrapped(list.rows[1].text:GetFrame(), 3)
		list:Apply()
		assert.equals(-(45 + 4), State(list.rows[2].text:GetFrame()).points[1][5])
		assert.equals(-(45 + 4), State(list.rows[2].number).points[1][5])
		assert.is_true(math.abs(list:GetHeight() - (45 + 4 + 2 * 13 + 4)) < 1)
	end)

	it("grows a check row with its wrapped label", function()
		local _, UI = Setup()
		local checkbox = UI:Checkbox(UIParent, { label = "A long label", width = 120 })
		Wrapped(checkbox.label:GetFrame(), 3)
		checkbox:Apply()
		assert.is_true(checkbox:GetHeight() > 45)
	end)

	it("fits a modal's height to its wrapped text when it opens", function()
		local _, UI = Setup()
		local modal = UI:Modal(UIParent, { title = "Note", text = "Long text", primary = { text = "OK" } })
		local oneLine = modal:GetHeight()
		Wrapped(modal.paragraph:GetFrame(), 4)
		modal:Open()
		assert.is_true(math.abs(modal:GetHeight() - oneLine - (60 - 13)) < 1)
	end)
end)

describe("SegmentButton #components", function()
	local OPTIONS = {
		{ value = "buy", label = "Buy" }, { value = "sell", label = "Sell" }, { value = "post", label = "Post", disabled = true },
	}

	local function Click(control, index)
		control.segments[index]:RunScript("OnClick", "LeftButton")
	end

	local function Indicator(control)
		local point = State(control.indicator).points[1]
		return point[4], control.indicator:GetWidth()
	end

	it("puts the indicator on the chosen segment and moves it on a click", function()
		local _, UI = Setup()
		local seen = {}
		local control = UI:SegmentButton(UIParent, {
			options = OPTIONS, value = "buy", width = 240, onChange = function(_, value) seen[#seen + 1] = value end,
		})
		local first, second = control.segments[1], control.segments[2]
		assert.same({ first.left, first.width }, { Indicator(control) })
		Click(control, 2)
		assert.same({ second.left, second.width }, { Indicator(control) })
		assert.equals("sell", control:GetValue())
		Click(control, 2)
		assert.same({ "sell" }, seen)
		control:SetValue("buy")
		assert.same({ first.left, first.width }, { Indicator(control) })
		assert.same({ "sell" }, seen)
	end)

	it("splits its width equally and colours the chosen segment's text", function()
		local _, UI = Setup()
		local theme = UI.theme
		local control = UI:SegmentButton(UIParent, { options = OPTIONS, value = "sell", width = 240 })
		local widths = {}
		for index = 1, 3 do widths[index] = control.segments[index].width end
		assert.is_true(math.abs(widths[1] - widths[3]) < 1)
		assert.same(theme.colors.heading, State(control.segments[2].text).textColor)
		assert.same(theme.colors.textMuted, State(control.segments[1].text).textColor)
		assert.same(theme.colors.textDisabled, State(control.segments[3].text).textColor)
		assert.same(theme.colors.borderDisabled, State(control.box.corners.tl).vertexColor)
	end)

	it("ignores clicks on a disabled option and while disabled", function()
		local _, UI = Setup()
		local changes = 0
		local control = UI:SegmentButton(UIParent, { options = OPTIONS, value = "buy", onChange = function() changes = changes + 1 end })
		Click(control, 3)
		assert.equals("buy", control:GetValue())
		control:SetEnabled(false)
		Click(control, 2)
		assert.equals("buy", control:GetValue())
		assert.equals(0, changes)
		assert.same(UI.theme.colors.textDisabled, State(control.segments[1].text).textColor)
	end)

	it("keeps the indicator inside the rail when the spring overshoots", function()
		local _, UI = Setup()
		local control = UI:SegmentButton(UIParent, { options = OPTIONS, value = "buy", width = 240 })
		control:PlaceIndicator(-12, 300)
		local left, width = Indicator(control)
		assert.is_true(math.abs(left - control.inset) < 1)
		assert.is_true(left + width <= 240 - control.inset + 0.5)
	end)

	it("hides the indicator without a value, and fits its width to the labels", function()
		local _, UI = Setup()
		local control = UI:SegmentButton(UIParent, { options = OPTIONS })
		assert.is_false(State(control.indicator).shown)
		assert.is_true(control:GetWidth() >= 3 * 40)
		control:SetOptions({ { value = "a", label = "A" } })
		assert.is_false(State(control.segments[2]).shown)
	end)

	it("places the indicator through Polymorph where motion is on", function()
		local FUI, UI = Setup()
		FUI.motion = true
		local control = UI:SegmentButton(UIParent, { options = OPTIONS, value = "sell", width = 240 })
		local second = control.segments[2]
		assert.same({ second.left, second.width }, { Indicator(control) })
		control:Apply()
		assert.same({ second.left, second.width }, { Indicator(control) })
	end)
end)

describe("ScrollArea #components", function()
	local function Area(UI, items, opts)
		local area = UI:ScrollArea(UIParent, opts or { width = 200, height = 100 })
		local list = UI:List(area:GetContent(), { items = items, width = 180 })
		area:Fit(list)
		return area, list
	end

	local function Items(count)
		local items = {}
		for index = 1, count do items[index] = "Item " .. index end
		return items
	end

	it("fits the content to a widget and scrolls it with the wheel, within the range", function()
		local _, UI = Setup()
		local area, list = Area(UI, Items(20))
		assert.equals(list:GetHeight(), area:GetContentHeight())
		assert.equals(list:GetHeight() - 100, area:GetRange())
		local step = area:Step()
		area.scroll:RunScript("OnMouseWheel", -1)
		assert.equals(step, area.scroll:GetVerticalScroll())
		for _ = 1, 50 do area.scroll:RunScript("OnMouseWheel", -1) end
		assert.equals(area:GetRange(), area.scroll:GetVerticalScroll())
		area.bar:RunScript("OnMouseWheel", 100)
		assert.equals(0, area.scroll:GetVerticalScroll())
	end)

	it("shows the bar only while the content is taller, and narrows the content for it", function()
		local _, UI = Setup()
		local short = Area(UI, Items(2))
		assert.is_false(State(short.bar).shown)
		assert.equals(200, short:GetContent():GetWidth())
		local long = Area(UI, Items(20))
		assert.is_true(State(long.bar).shown)
		assert.equals(200 - 16, long:GetContent():GetWidth())
		assert.same(UI.theme.colors.border, State(long.thumb.middle).vertexColor)
		long.thumb:RunScript("OnEnter")
		assert.same(UI.theme.colors.borderHover, State(long.thumb.top).vertexColor)
	end)

	it("moves the thumb with the offset and clamps when the content shrinks", function()
		local _, UI = Setup()
		local area = Area(UI, Items(20))
		area:ScrollTo(area:GetRange())
		local track, thumb = area.track:GetHeight(), area.thumb:GetHeight()
		assert.is_true(math.abs(-State(area.thumb).points[1][5] - (track - thumb)) < 0.01)
		area:SetContentHeight(150)
		assert.equals(50, area.scroll:GetVerticalScroll())
		area:SetContentHeight(40)
		assert.equals(0, area.scroll:GetVerticalScroll())
	end)

	it("draws a darker gutter with arrows that step and a sliced thumb on a rail", function()
		local FUI, UI = Setup()
		local colors = UI.theme.colors
		local area = Area(UI, Items(20))
		assert.same(colors.sunken, State(area.bar.fill).vertexColor)
		assert.same(colors.borderDisabled, State(area.rail.textures.strip).vertexColor)
		assert.equals(FUI:Media("Symbols"), State(area.up.icon).texture)
		-- At the top, the up arrow has nowhere to go.
		assert.same(colors.textDisabled, State(area.up.icon).vertexColor)
		assert.same(colors.textMuted, State(area.down.icon).vertexColor)
		area.down:RunScript("OnClick", "LeftButton")
		assert.equals(area:Step(), area:GetScroll())
		assert.same(colors.textMuted, State(area.up.icon).vertexColor)
		area.up:RunScript("OnEnter")
		assert.same(colors.heading, State(area.up.icon).vertexColor)
		area.up:RunScript("OnClick", "LeftButton")
		assert.equals(0, area:GetScroll())
		-- The thumb's ends keep the width's share; the middle takes the rest.
		local thumb = area.thumb
		local cap = thumb:GetWidth() * FUI.Pieces.THUMB_END
		assert.is_true(math.abs(thumb.top:GetHeight() - cap) < 0.01)
		assert.is_true(math.abs(thumb.bottom:GetHeight() - cap) < 0.01)
		assert.same({ "TOPLEFT", thumb.top, "BOTTOMLEFT", 0, 0 }, State(thumb.middle).points[1])
		assert.equals(area.track:GetHeight(), area.bar:GetHeight() - 2 * (2 + 14 + 2))
	end)

	it("pads the content but keeps the bar flush on the area's edges", function()
		local _, UI = Setup()
		local area = UI:ScrollArea(UIParent, { width = 200, height = 100, padding = 12 })
		area:SetContentHeight(300)
		assert.equals(324, area:GetContentHeight())
		assert.is_true(area.bar:IsShown())
		assert.same({ "TOPRIGHT", area.frame, "TOPRIGHT", 0, 0 }, State(area.bar).points[1])
		assert.equals(100, area.bar:GetHeight())
		local body = area:GetContent()
		assert.is_true(area.content ~= body)
		assert.same({ "TOPLEFT", area.content, "TOPLEFT", 12, -12 }, State(body).points[1])
		assert.same({ "TOPRIGHT", area.content, "TOPRIGHT", -12, -12 }, State(body).points[2])
		assert.equals(200 - 14, area.content:GetWidth())
	end)

	it("centres the rail's line in the thumb, on whole pixels", function()
		local FUI, UI = Setup()
		local area = UI:ScrollArea(UIParent, { width = 200, height = 100 })
		area:SetContentHeight(500)
		local _, texel = area.rail:GetMetrics()
		local unit = FUI.Pixel.Unit(area.bar)
		local line = area.railFrom[3] + 3 * texel
		assert.is_true(math.abs((line + texel / 2) - (area.thumbLeft + area.thumbWidth / 2)) < 1e-6)
		local sides = (area.thumbWidth - texel) / unit
		assert.is_true(math.abs(sides - math.floor(sides + 0.5)) < 1e-6)
		assert.equals(0, math.floor(sides + 0.5) % 2)
		assert.equals(area.thumbWidth, area.thumb:GetWidth())
	end)

	it("scrolls just enough to show a part of the content", function()
		local _, UI = Setup()
		local area = UI:ScrollArea(UIParent, { width = 200, height = 100 })
		area:SetContentHeight(500)
		area:ScrollIntoView(180, 20)
		assert.equals(100, area:GetScroll())
		area:ScrollIntoView(150, 20)
		assert.equals(100, area:GetScroll())
		area:ScrollIntoView(40, 20)
		assert.equals(40, area:GetScroll())
	end)
end)

describe("Select scrolling #components", function()
	local function Options(count)
		local options = {}
		for index = 1, count do options[index] = { value = index, label = "Option " .. index } end
		return options
	end

	it("shows maxRows rows and scrolls the rest, opening on the chosen row", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { options = Options(30), value = 20, maxRows = 6 })
		select:Open()
		local inset = select.popupBox:GetInset()
		assert.equals(6 * 22 + 2 * inset, select.popup:GetHeight())
		assert.equals(30 * 22, select.area:GetContentHeight())
		assert.equals(select.area:GetContent(), select.rows[30]:GetParent())
		assert.equals(20 * 22 - 6 * 22, select.area:GetScroll())
		select:Close()
		select:SetValue(1)
		select:Open()
		assert.equals(0, select.area:GetScroll())
	end)

	it("keeps a short list its own height, with no bar", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { options = Options(3) })
		select:Open()
		assert.equals(3 * 22 + 2 * select.popupBox:GetInset(), select.popup:GetHeight())
		assert.is_false(State(select.area.bar).shown)
	end)
end)

describe("Modal motion #components", function()
	it("slides in, and counts as closed while it fades out", function()
		local FUI, UI = Setup()
		FUI.motion = true
		local closed = 0
		local modal = UI:Modal(UIParent, { title = "Note", text = "Hi", primary = { text = "OK" }, onClose = function() closed = closed + 1 end })
		modal:Open()
		local frame = modal:GetFrame()
		assert.is_true(State(frame).shown)
		assert.is_true(LibStub("Polymorph-1.0")(frame):isMoving())
		modal:Close()
		modal:Close()
		assert.is_false(modal:IsOpen())
		assert.equals(1, closed)
		modal:Open()
		assert.is_true(modal:IsOpen())
	end)
end)

describe("SplitPanel #components", function()
	local function Split(UI, opts)
		opts = opts or {}
		opts.width, opts.height = opts.width or 600, opts.height or 300
		opts.panes = opts.panes or {
			{ key = "nav", size = 150, min = 100, max = 200 },
			{ key = "main", min = 200 },
			{ key = "info", size = 150, min = 120 },
		}
		return UI:SplitPanel(UIParent, opts)
	end

	-- Sizes land on whole pixels (0.71 units on the mocked 1080p screen).
	local function Near(expected, actual)
		assert.is_true(math.abs(expected - actual) < 0.75, ("expected about %s, got %s"):format(expected, actual))
	end

	local function Widths(split)
		local widths = {}
		for index, pane in ipairs(split.panes) do widths[index] = pane:GetWidth() end
		return widths
	end

	-- Drags rail `index` by dx with the mocked cursor.
	local function Drag(split, index, dx)
		local cursor = Helpers.Mock.cursor
		local divider = split.dividers[index]
		cursor.x, cursor.y = 100, 100
		divider:RunScript("OnMouseDown", "LeftButton")
		cursor.x = 100 + dx
		divider:RunScript("OnUpdate", 0.016)
		divider:RunScript("OnMouseUp", "LeftButton")
	end

	it("gives the fixed panes their sizes and the flex pane the rest", function()
		local _, UI = Setup()
		local split = Split(UI)
		local widths = Widths(split)
		Near(150, widths[1])
		Near(150, widths[3])
		assert.is_true(math.abs(widths[2] - split:Room() + 300) < 1)
		assert.equals(split.panes[2], split:GetPane("main"):GetParent())
	end)

	it("drags only the two panes beside a rail, within their bounds", function()
		local _, UI = Setup()
		local seen = {}
		local split = Split(UI, { onResize = function(_, sizes) seen[#seen + 1] = sizes end })
		local before = Widths(split)
		Drag(split, 2, -40)
		local after = Widths(split)
		assert.equals(before[1], after[1])
		Near(190, after[3])
		Near(before[2] - 40, after[2])
		Near(190, seen[1].info)
		Near(150, seen[1].nav)
		Drag(split, 1, 500)
		Near(200, Widths(split)[1])
		Drag(split, 1, -500)
		Near(100, Widths(split)[1])
		local count = #seen
		Drag(split, 1, 0)
		assert.equals(count, #seen)
	end)

	it("resizes only the flex pane with the box, until it reaches its min", function()
		local _, UI = Setup()
		local split = Split(UI)
		split:SetSize(700, 300)
		Near(150, Widths(split)[1])
		Near(150, Widths(split)[3])
		split:SetSize(450, 300)
		local widths = Widths(split)
		Near(200, widths[2])
		assert.is_true(widths[1] < 150 or widths[3] < 150)
		assert.is_true(widths[1] >= 99.5 and widths[3] >= 119.5)
	end)

	it("restores saved sizes, clamped, and resets to its defaults", function()
		local _, UI = Setup()
		local split = Split(UI)
		split:SetSizes({ nav = 999, info = 130 })
		assert.same({ nav = 200, info = 130 }, split:GetSizes())
		split.dividers[1]:RunScript("OnDoubleClick")
		assert.same({ nav = 150, info = 150 }, split:GetSizes())
	end)

	it("lights a rail and its grip under the mouse and while dragged", function()
		local _, UI = Setup()
		local split = Split(UI)
		local divider = split.dividers[1]
		local strip = divider.rail.textures.strip
		assert.same(UI.theme.colors.border, State(strip).vertexColor)
		divider:RunScript("OnEnter")
		assert.same(UI.theme.colors.borderHover, State(strip).vertexColor)
		assert.same(UI.theme.colors.borderHover, State(divider.grip).vertexColor)
		divider:RunScript("OnMouseDown", "LeftButton")
		assert.same(UI.theme.colors.accent, State(divider.grip).vertexColor)
		divider:RunScript("OnMouseUp", "LeftButton")
		divider:RunScript("OnLeave")
		assert.same(UI.theme.colors.border, State(divider.grip).vertexColor)
	end)

	it("splits a pane again out to the lines around it, with no box of its own", function()
		local _, UI = Setup()
		local split = Split(UI)
		local side = split:Split("info", {
			orientation = "vertical", panes = { { key = "top", min = 60 }, { key = "bottom", size = 100 } },
		})
		local lead, trail = split:Edges()
		local pane = split.panes[3]
		assert.equals(pane:GetWidth() + lead + trail, side:GetWidth())
		assert.equals(pane:GetHeight() + lead + trail, side:GetHeight())
		assert.is_false(side.box.shown ~= false)
		Near(100, side.panes[2]:GetHeight())
	end)
end)

describe("SplitPanel in a map window #components", function()
	-- A caller's window (no Panel): the map left, the quest log in a pane
	-- on the right that the user sizes, its width saved; a grip on the window.
	local function MapWindow(UI, saved, heard)
		local window = CreateFrame("Frame", nil, UIParent)
		window:SetSize(900, 600)
		-- The mock keeps no resize bounds: give back the last ones set.
		rawset(window, "GetResizeBounds", function(frame)
			local bounds = Calls(frame, "SetResizeBounds")
			local last = bounds[#bounds]
			if last then return last[2], last[3], last[4], last[5] end
		end)
		-- As big as the window (the mock sizes no frame from two anchors).
		local split = UI:SplitPanel(window, {
			width = 900, height = 600,
			panes = { { key = "map", min = 400, padding = 0 }, { key = "log", size = 300, min = 240, max = 480 } },
			onResize = function(_, sizes) heard[#heard + 1] = sizes end,
		})
		split:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
		if saved then split:SetSizes(saved) end
		local map = CreateFrame("Frame", nil, split:GetPane("map"))
		map:SetAllPoints(split:GetPane("map"))
		local grip = UI:ResizeGrip(window, { target = window, minWidth = 300, minHeight = 200,
			onResize = function(_, width, height) heard[#heard + 1] = { width = width, height = height } end })
		split:Bound(window)
		return window, split, map, grip
	end

	it("holds the caller's frame edge to edge, and saves and restores the pane's width", function()
		local _, UI = Setup()
		local heard = {}
		local _, split, map = MapWindow(UI, nil, heard)
		-- padding = 0 on the map pane: its content is the whole pane.
		assert.same({ "TOPLEFT", split.panes[1], "TOPLEFT", 0, 0 }, State(split:GetPane("map")).points[1])
		assert.equals(split:GetPane("map"), map:GetParent())
		-- The log pane keeps the split's padding.
		assert.same({ "TOPLEFT", split.panes[2], "TOPLEFT", 8, -8 }, State(split:GetPane("log")).points[1])
		local cursor = Helpers.Mock.cursor
		local divider = split.dividers[1]
		cursor.x, cursor.y = 100, 100
		divider:RunScript("OnMouseDown", "LeftButton")
		cursor.x = 40
		divider:RunScript("OnUpdate", 0.016)
		divider:RunScript("OnMouseUp", "LeftButton")
		-- Only the log's width: the map takes the rest.
		assert.equals(1, #heard)
		assert.is_nil(heard[1].map)
		assert.is_true(math.abs(heard[1].log - 360) < 0.75)
		-- Restored from the saved table, kept within the pane's bounds.
		local again = {}
		local _, restored = MapWindow(UI, { log = heard[1].log }, again)
		assert.equals(heard[1].log, restored:GetSizes().log)
		local _, clamped = MapWindow(UI, { log = 9999 }, again)
		assert.equals(480, clamped:GetSizes().log)
		assert.same({}, again)
	end)

	it("sizes the caller's window with a grip, within the panes' mins, and gives the size", function()
		local _, UI = Setup()
		local heard = {}
		local window, split, _, grip = MapWindow(UI, nil, heard)
		local minWidth, minHeight = window:GetResizeBounds()
		local splitWidth = split:GetMinSize()
		assert.is_true(math.abs(splitWidth - minWidth) < 1e-9)
		assert.equals(200, minHeight)
		grip:GetFrame():RunScript("OnMouseDown", "LeftButton")
		window:SetSize(1000.3, 650)
		grip:GetFrame():RunScript("OnMouseUp", "LeftButton")
		assert.equals(1, #heard)
		-- On whole pixels, as the window now is.
		assert.same({ window:GetWidth(), window:GetHeight() }, { heard[1].width, heard[1].height })
		assert.is_true(math.abs(heard[1].width - 1000.3) < 0.75)
		assert.is_true(math.abs(heard[1].height - 650) < 0.75)
	end)

	it("ends its rails on their own with railEnds, where no wall is there to meet", function()
		local _, UI = Setup()
		local split = UI:SplitPanel(UIParent, {
			width = 400, height = 200, border = false, railEnds = "cap",
			panes = { { key = "a", size = 150 }, { key = "b" } },
		})
		assert.equals("cap", split.dividers[1].rail.opts.ends)
	end)
end)

describe("SplitPanel min size #components", function()
	it("adds up its panes' mins, a pane split again at its inner min, and bounds a window by it", function()
		local _, UI = Setup()
		local window = UI:Panel(UIParent, { width = 700, height = 400, title = "W", resizable = true })
		local split = UI:SplitPanel(window:GetFrame(), {
			border = false, width = 700, height = 368,
			panes = { { key = "a", size = 150, min = 100 }, { key = "b", min = 200 }, { key = "c", size = 150, min = 60 } },
		})
		split:Split("c", { orientation = "horizontal", panes = { { key = "x", min = 80 }, { key = "y", size = 80, min = 70 } } })
		local lead, trail = split:Edges()
		local _, texel = split.box:GetMetrics()
		local inner = 80 + 70 + texel
		local width = split:GetMinSize()
		assert.is_true(math.abs(width - (100 + 200 + inner + 2 * texel + lead + trail)) < 0.01)
		assert.equals(inner, (split:Bounds(3)))
		rawset(window:GetFrame(), "GetResizeBounds", function() return 240, 500, 1200, 900 end)
		split:Bound(window:GetFrame())
		local bounds = Calls(window:GetFrame(), "SetResizeBounds")
		local last = bounds[#bounds]
		assert.is_true(math.abs(last[2] - (width + 0)) < 0.01)
		assert.same({ 500, 1200, 900 }, { last[3], last[4], last[5] })
	end)
end)

describe("Tabs #components", function()
	it("opens the chosen tab into the header rail and moves it on a click", function()
		local _, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 500, height = 300, title = "Window" })
		local seen = {}
		local tabs = UI:Tabs(panel, {
			tabs = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }, value = "a",
			onChange = function(_, value) seen[#seen + 1] = value end,
		})
		local first, second = tabs.tabs[1], tabs.tabs[2]
		assert.is_false(panel.rail.hidden ~= true)
		assert.equals(first, tabs.leftRail.opts.to[1])
		assert.equals(first:GetHeight(), second:GetHeight())
		assert.is_false(State(first.tees[1].texture).shown)
		assert.is_true(State(second.tees[2].texture).shown)
		assert.same(UI.theme.colors.heading, State(first.text).textColor)
		second:RunScript("OnClick", "LeftButton")
		second:RunScript("OnClick", "LeftButton")
		assert.same({ "b" }, seen)
		assert.equals(second, tabs.rightRail.opts.from[1])
		assert.is_true(State(first.tees[1].texture).shown)
		assert.is_false(State(second.tees[1].texture).shown)
		tabs:SetValue("a")
		assert.same({ "b" }, seen)
		assert.equals("a", tabs:GetValue())
	end)

	it("draws its own header rail on a frame that is not a panel", function()
		local _, UI = Setup()
		local host = CreateFrame("Frame", nil, UIParent)
		host:SetSize(300, 200)
		local tabs = UI:Tabs(host, {
			header = 32, fill = "background", size = "sm",
			tabs = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }, value = "a",
		})
		local first, second = tabs.tabs[1], tabs.tabs[2]
		assert.is_nil(tabs.panelRail)
		assert.equals(host, tabs.frame:GetParent())
		assert.same({ host, "TOPLEFT", 0, -32 }, tabs.leftRail.opts.from)
		assert.same({ host, "TOPRIGHT", 0, -32 }, tabs.rightRail.opts.to)
		assert.is_true(State(tabs.leftRail.textures.strip).shown)
		assert.is_true(State(tabs.rightRail.textures.strip).shown)
		assert.equals(first, tabs.leftRail.opts.to[1])
		assert.equals(first, tabs.rightRail.opts.from[1])
		assert.equals("background", first.open.fillToken)
		second:RunScript("OnClick", "LeftButton")
		assert.equals(second, tabs.leftRail.opts.to[1])
		assert.equals(second, tabs.rightRail.opts.from[1])
		assert.equals("none", tabs.leftRail.opts.ends[2])
		-- Without a chosen tab the left rail runs whole, wall to wall.
		tabs:SetValue(nil)
		assert.same({ host, "TOPRIGHT", 0, -32 }, tabs.leftRail.opts.to)
		assert.equals("tee", tabs.leftRail.opts.ends[2])
		assert.is_true(State(tabs.leftRail.textures.strip).shown)
		assert.is_false(State(tabs.rightRail.textures.strip).shown)
		tabs:Release()
		assert.is_false(State(tabs.leftRail.textures.strip).shown)
		assert.is_false(State(tabs.rightRail.textures.strip).shown)
		assert.is_false(State(first.tees[1].texture).shown)
	end)

	-- A font used for the first time measures its text a frame late, and a
	-- panel created already shown never fires OnShow.
	it("sizes its tabs again on the next frame while a label measures 0", function()
		local FUI, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 500, height = 300, title = "Window" })
		local textWidth = FUI.Widget.TextWidth
		FUI.Widget.TextWidth = function() return 0 end
		local tabs = UI:Tabs(panel, { tabs = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }, value = "a" })
		tabs:Apply()
		local first = tabs.tabs[1]
		local unmeasured = first:GetWidth()
		assert.equals(FUI.Pixel.Snap(panel:GetFrame(), 24), unmeasured)
		assert.equals(1, #Helpers.Mock.timers)
		FUI.Widget.TextWidth = textWidth
		Helpers.Mock.RunTimers()
		assert.equals(FUI.Pixel.Snap(panel:GetFrame(), textWidth(first.text) + 24), first:GetWidth())
		assert.is_true(first:GetWidth() > unmeasured)
		assert.equals(0, #Helpers.Mock.timers)
	end)

	it("stops measuring again after a few frames and once released", function()
		local FUI, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 500, height = 300, title = "Window" })
		local textWidth = FUI.Widget.TextWidth
		FUI.Widget.TextWidth = function() return 0 end
		local tabs = UI:Tabs(panel, { tabs = { { value = "a", label = "Alpha" } }, value = "a" })
		local frames = 0
		while #Helpers.Mock.timers > 0 do
			frames = frames + 1
			Helpers.Mock.RunTimers()
		end
		assert.equals(5, frames)
		tabs = UI:Tabs(panel, { tabs = { { value = "a", label = "Alpha" } }, value = "a" })
		tabs:Release()
		FUI.Widget.TextWidth = textWidth
		local applied = false
		tabs.OnApply = function() applied = true end
		Helpers.Mock.RunTimers()
		assert.is_false(applied)
		assert.equals(0, #Helpers.Mock.timers)
	end)
end)

describe("Slider #components", function()
	local function Slider(UI, opts)
		local slider = UI:Slider(UIParent, opts)
		slider:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
		return slider
	end

	-- Puts the cursor over the track, `ratio` of the thumb's travel along.
	local function Cursor(slider, ratio)
		local size = slider.thumb:GetWidth()
		local travel = slider.track:GetWidth() - size
		Helpers.Mock.cursor.x = slider.track:GetLeft() + size / 2 + ratio * travel
	end

	it("rounds to the step, keeps inside the range and calls onChange for the user's changes only", function()
		local _, UI = Setup()
		local seen = {}
		local slider = Slider(UI, {
			label = "Scale", min = 0, max = 10, step = 0.5, value = 3.2, onChange = function(_, value) seen[#seen + 1] = value end,
		})
		assert.equals(3, slider:GetValue())
		assert.equals("3.0", slider.field:GetText())
		slider:SetValue(12)
		assert.equals(10, slider:GetValue())
		slider.track:RunScript("OnMouseWheel", 1)
		slider.track:RunScript("OnMouseWheel", -1)
		assert.equals(9.5, slider:GetValue())
		slider:SetRange(0, 4)
		assert.equals(4, slider:GetValue())
		assert.same({ 9.5 }, seen)
	end)

	it("commits a typed value on Enter and puts the value back on Escape", function()
		local _, UI = Setup()
		local seen = {}
		local slider = Slider(UI, { min = 0, max = 10, step = 0.5, onChange = function(_, value) seen[#seen + 1] = value end })
		local edit = slider.field.edit
		edit:SetText("4.26")
		edit:RunScript("OnEnterPressed")
		assert.equals(4.5, slider:GetValue())
		assert.equals("4.5", slider.field:GetText())
		edit:SetText("7")
		edit:RunScript("OnEditFocusGained")
		edit:RunScript("OnEscapePressed")
		edit:RunScript("OnEditFocusLost")
		assert.equals(4.5, slider:GetValue())
		assert.equals("4.5", slider.field:GetText())
		edit:SetText("lots")
		edit:RunScript("OnEnterPressed")
		edit:SetText("99%")
		edit:RunScript("OnEnterPressed")
		assert.same({ 4.5, 10 }, seen)
	end)

	it("moves the thumb to a click on the track and follows a drag", function()
		local _, UI = Setup()
		local seen = {}
		local slider = Slider(UI, { min = 0, max = 10, step = 1, width = 200, onChange = function(_, value) seen[#seen + 1] = value end })
		local track = slider.track
		Cursor(slider, 0.5)
		track:RunScript("OnMouseDown", "LeftButton")
		assert.equals(5, slider:GetValue())
		assert.is_true(slider.state.pressed)
		Cursor(slider, 1.4)
		track:RunScript("OnUpdate", 0.016)
		assert.equals(10, slider:GetValue())
		track:RunScript("OnMouseUp", "LeftButton")
		assert.is_false(slider.state.pressed)
		assert.is_nil(track:GetScript("OnUpdate"))
		assert.same({ 5, 10 }, seen)
		-- At the end of the track, the fill runs to the thumb's middle.
		local size = slider.thumb:GetWidth()
		assert.is_true(math.abs(State(slider.thumb).points[1][4] - (200 - size)) < 1)
		assert.is_true(math.abs(slider.bar:GetWidth() - (200 - size / 2 - slider.box:GetInset())) < 1)
	end)

	it("shows its value in the format and keeps a footprint of a field over a track", function()
		local _, UI = Setup()
		local percent = Slider(UI, { min = 0, max = 100, step = 5, value = 50, format = "%d%%" })
		assert.equals("50%", percent.field:GetText())
		local custom = Slider(UI, { value = 1, format = function(value) return value == 1 and "On" or "Off" end })
		assert.equals("On", custom.field:GetText())
		local field, track = percent.field:GetHeight(), percent.track:GetHeight()
		assert.equals(48, percent.field:GetWidth())
		assert.equals(2 * percent.box:GetMetrics(), track)
		assert.equals(field + 4 + track, percent:GetHeight())
		assert.equals(track, percent.thumb:GetHeight())
	end)

	it("ignores the track and the field while disabled, and takes the theme's colours", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local changes = 0
		local slider = Slider(UI, { label = "Alpha", min = 0, max = 1, step = 0.1, value = 0.5, onChange = function() changes = changes + 1 end })
		assert.same(colors.accent, State(slider.bar).vertexColor)
		assert.same(colors.borderDisabled, State(slider.box.corners.tl).vertexColor)
		slider.track:RunScript("OnEnter")
		assert.same(colors.borderStrong, State(slider.thumbBox.corners.tl).vertexColor)
		slider:SetEnabled(false)
		Cursor(slider, 1)
		slider.track:RunScript("OnMouseDown", "LeftButton")
		slider.track:RunScript("OnMouseWheel", 1)
		slider.field.edit:SetText("0.9")
		slider.field.edit:RunScript("OnEnterPressed")
		assert.equals(0.5, slider:GetValue())
		assert.equals(0, changes)
		assert.same(colors.borderDisabled, State(slider.bar).vertexColor)
		assert.equals(0.55, slider.label:GetFrame():GetAlpha())
		assert.is_true(slider.field.state.disabled)
	end)
end)

describe("ColorSwatch #components", function()
	local function Swatch(UI, opts, seen)
		opts.onChange = function(_, color) seen[#seen + 1] = color end
		return UI:ColorSwatch(UIParent, opts)
	end

	it("draws its colour over two-tone checks and opens the picker on it", function()
		local _, UI = Setup()
		local seen = {}
		local swatch = Swatch(UI, { label = "Border", color = { 1, 0, 0, 0.5 } }, seen)
		assert.same({ 1, 0, 0, 0.5 }, State(swatch.fill).colorTexture)
		local backing = UI.theme.swatch.backing
		assert.same(UI.theme.colors[backing[1]], State(swatch.checks[1]).vertexColor)
		assert.same(UI.theme.colors[backing[2]], State(swatch.checks[2]).vertexColor)
		-- Last time the picker was used, its opacity slider was left at 1.
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(ColorPickerFrame:IsShown())
		assert.is_true(ColorPickerFrame.hasOpacity)
		assert.same({ 1, 0, 0 }, { ColorPickerFrame:GetColorRGB() })
		assert.equals(0.5, ColorPickerFrame:GetColorAlpha())
		assert.same({}, seen)
		assert.same({ 1, 0, 0, 0.5 }, swatch:GetColor())
		assert.same(UI.theme.colors.accent, State(swatch.box.corners.tl).vertexColor)
	end)

	it("follows the picker live, and Cancel puts the colour back", function()
		local _, UI = Setup()
		local seen = {}
		local swatch = Swatch(UI, { color = { 1, 0, 0, 0.5 } }, seen)
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		ColorPickerFrame:SetColorRGB(0, 1, 0)
		ColorPickerFrame:SetOpacity(0.25)
		assert.same({ { 0, 1, 0, 0.5 }, { 0, 1, 0, 0.25 } }, seen)
		assert.same({ 0, 1, 0, 0.25 }, State(swatch.fill).colorTexture)
		ColorPickerFrame:Cancel()
		assert.same({ 1, 0, 0, 0.5 }, swatch:GetColor())
		assert.same({ 1, 0, 0, 0.5 }, seen[3])
		assert.same(UI.theme.colors.border, State(swatch.box.corners.tl).vertexColor)
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		ColorPickerFrame:SetColorRGB(0, 0, 1)
		ColorPickerFrame:Okay()
		assert.same({ 0, 0, 1, 0.5 }, swatch:GetColor())
		assert.equals(4, #seen)
	end)

	it("hands the picker to the swatch opened last", function()
		local _, UI = Setup()
		local first, second = {}, {}
		local a = Swatch(UI, { color = { 1, 0, 0, 1 } }, first)
		local b = Swatch(UI, { color = { 0, 0, 1, 0.4 } }, second)
		a:GetFrame():RunScript("OnClick", "LeftButton")
		ColorPickerFrame:SetColorRGB(1, 1, 0)
		b:GetFrame():RunScript("OnClick", "LeftButton")
		-- Shown again for b, so its opacity is b's.
		assert.equals(0.4, ColorPickerFrame:GetColorAlpha())
		assert.is_false(a.state.focused == true)
		assert.is_true(b.state.focused)
		ColorPickerFrame:SetColorRGB(0, 1, 1)
		ColorPickerFrame:Cancel()
		assert.same({ 1, 1, 0, 1 }, a:GetColor())
		assert.same({ { 1, 1, 0, 1 } }, first)
		assert.same({ { 0, 1, 1, 0.4 }, { 0, 0, 1, 0.4 } }, second)
	end)

	it("closes the picker it owns, keeping its colour and calling nothing", function()
		local _, UI = Setup()
		local seen, other = {}, {}
		local swatch = Swatch(UI, { color = { 1, 0, 0, 1 } }, seen)
		local bystander = Swatch(UI, { color = { 0, 0, 1, 1 } }, other)
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		ColorPickerFrame:SetColorRGB(0, 1, 0)
		-- Not the owner: nothing happens.
		bystander:Close()
		assert.is_true(ColorPickerFrame:IsShown())
		swatch:Close()
		assert.is_false(ColorPickerFrame:IsShown())
		assert.same({ 0, 1, 0, 1 }, swatch:GetColor())
		assert.is_false(swatch.state.focused == true)
		assert.same(UI.theme.colors.border, State(swatch.box.corners.tl).vertexColor)
		-- The picker's callbacks reach it no more, Cancel included.
		ColorPickerFrame:SetColorRGB(1, 1, 1)
		ColorPickerFrame:Cancel()
		assert.same({ 0, 1, 0, 1 }, swatch:GetColor())
		assert.same({ { 0, 1, 0, 1 } }, seen)
		assert.has_no_error(function() swatch:Close() end)
		-- It opens again as usual.
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(ColorPickerFrame:IsShown())
		assert.is_true(swatch.state.focused)
		assert.same({}, other)
	end)

	it("keeps its alpha without an opacity slider, and sets colours without onChange", function()
		local _, UI = Setup()
		local seen = {}
		local swatch = Swatch(UI, { color = { r = 0.2, g = 0.4, b = 0.6, a = 0.8 }, hasAlpha = false }, seen)
		assert.same({ 0.2, 0.4, 0.6, 0.8 }, swatch:GetColor())
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(ColorPickerFrame.hasOpacity)
		ColorPickerFrame:SetColorRGB(1, 1, 1)
		assert.same({ { 1, 1, 1, 0.8 } }, seen)
		swatch:SetColor({ 0, 0, 0 })
		assert.same({ 0, 0, 0, 1 }, swatch:GetColor())
		local copy = swatch:GetColor()
		copy[1] = 1
		assert.equals(0, swatch:GetColor()[1])
		assert.equals(1, #seen)
	end)

	it("opens nothing while disabled, and dims its colour and label", function()
		local _, UI = Setup()
		local swatch = Swatch(UI, { label = "Glow", color = { 1, 1, 1, 1 } }, {})
		swatch:SetEnabled(false)
		swatch:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_false(ColorPickerFrame:IsShown())
		assert.same(UI.theme.colors.borderDisabled, State(swatch.box.corners.tl).vertexColor)
		assert.is_true(swatch.fill:GetAlpha() < 1)
		assert.equals(0.55, swatch.label:GetFrame():GetAlpha())
	end)
end)

describe("NavList #components", function()
	-- Category headers of ten entries each, the second level indented.
	local function Items(categories)
		local items = {}
		for category = 1, categories do
			items[#items + 1] = { id = "c" .. category, text = "Category " .. category, header = true }
			for entry = 1, 10 do
				items[#items + 1] = { id = category .. "." .. entry, text = "Entry " .. entry, depth = entry > 5 and 1 or 0 }
			end
		end
		return items
	end

	local function RowOf(nav, id)
		for _, row in ipairs(nav.rows) do
			if row.item and row.item.id == id and State(row).shown then return row end
		end
	end

	it("picks rows on a click, not headers, and calls onSelect for a new choice only", function()
		local _, UI = Setup()
		local seen = {}
		local nav = UI:NavList(UIParent, {
			items = Items(2), value = "1.1", height = 400, onSelect = function(_, id, item) seen[#seen + 1] = { id, item.text } end,
		})
		RowOf(nav, "1.3"):RunScript("OnClick", "LeftButton")
		RowOf(nav, "1.3"):RunScript("OnClick", "LeftButton")
		RowOf(nav, "c2"):RunScript("OnClick", "LeftButton")
		assert.equals("1.3", nav:GetValue())
		assert.same({ { "1.3", "Entry 3" } }, seen)
		nav:Select("2.1")
		assert.equals("2.1", nav:GetValue())
		assert.equals(1, #seen)
	end)

	it("colours headers gold, indents by depth, and marks the chosen and hovered rows", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local nav = UI:NavList(UIParent, { items = Items(1), value = "1.2", height = 400, beamEdge = false })
		local header, chosen, other, deep = RowOf(nav, "c1"), RowOf(nav, "1.2"), RowOf(nav, "1.3"), RowOf(nav, "1.6")
		assert.same(colors.category, State(header.text).textColor)
		assert.same(colors.text, State(other.text).textColor)
		assert.same(colors.selected, State(chosen.fill).vertexColor)
		assert.same(colors.heading, State(chosen.text).textColor)
		assert.is_true(State(chosen.marker).shown)
		assert.same(colors.accent, State(chosen.marker).vertexColor)
		assert.is_false(State(other.marker).shown)
		assert.equals(State(other.text).points[1][4] + 12, State(deep.text).points[1][4])
		other:RunScript("OnEnter")
		assert.same(colors.hover, State(other.wash).vertexColor)
		header:RunScript("OnEnter")
		assert.equals(0, State(header.wash).vertexColor[4])
	end)

	it("makes rows only for the view and reuses them as it scrolls", function()
		local _, UI = Setup()
		local nav = UI:NavList(UIParent, { items = Items(12), height = 200, rowHeight = 20 })
		assert.equals(132, #nav.items)
		-- A section: its 28 high header and ten rows of 20.
		assert.equals(12 * 228, nav.area:GetContentHeight())
		assert.is_true(State(nav.area.bar).shown)
		local made = #nav.rows
		-- At 1000: section 5 (top 912) has its header and three rows above.
		nav.area:ScrollTo(1000, true)
		assert.equals(nav.items[49], nav.rows[1].item)
		assert.equals(-1000, State(nav.rows[1]).points[1][5])
		nav.area.scroll:RunScript("OnMouseWheel", -1)
		assert.equals(nav.items[52], nav.rows[1].item)
		assert.is_true(#nav.rows <= made + 1)
	end)

	it("keeps the chosen row in view, from the start and on Select", function()
		local _, UI = Setup()
		local nav = UI:NavList(UIParent, { items = Items(12), value = "6.4", height = 200 })
		local index = nav:IndexOf("6.4")
		-- Five sections, its header and three rows above it.
		assert.equals(60, index)
		assert.equals(5 * 228 + 28 + 4 * 20 - 200, nav.area:GetScroll())
		-- Scrolling up, a header's height above comes too: here its own
		-- header, so nothing is pinned over it.
		nav:Select("1.1")
		assert.equals(0, nav.area:GetScroll())
		assert.is_not_nil(RowOf(nav, "1.1"))
		assert.is_false(State(nav.sticky).shown)
	end)

	it("stands headers on a rail with light rising from it, and pins the section's header to the top", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local nav = UI:NavList(UIParent, { haloSide = "left", items = Items(12), height = 200, rowHeight = 20 })
		local header = RowOf(nav, "c1")
		assert.equals(28, header:GetHeight())
		assert.equals(20, RowOf(nav, "1.1"):GetHeight())
		assert.equals(0, State(header.fill).vertexColor[4])
		assert.is_true(State(header.rail.textures.strip).shown)
		assert.same(colors.border, State(header.rail.textures.strip).vertexColor)
		-- The halo: light rising from the rail (Art/Bloom.tga), added in the accent, as the chosen tab's light.
		local FUI = LibStub("FramesUI-1.0")
		assert.is_true(State(header.bloom).shown)
		assert.equals(FUI:Media("Bloom"), State(header.bloom).texture)
		assert.equals("ADD", State(header.bloom).blendMode)
		assert.same(colors.accent, State(header.bloom).vertexColor)
		assert.is_false(State(RowOf(nav, "1.1").bloom).shown)
		assert.is_false(State(RowOf(nav, "1.1").rail.textures.strip).shown)
		assert.is_false(State(nav.sticky).shown)
		-- Section 2 starts at row 12 (top 228); at 250 its header has scrolled away.
		nav.area:ScrollTo(250, true)
		assert.is_true(State(nav.sticky).shown)
		assert.same({ 0.5, 1, 0, 1 }, State(nav.sticky.bloom).texCoords)
		assert.equals("Category 2", State(nav.sticky.text).text)
		local background = colors.background
		assert.same({ background[1], background[2], background[3], 1 }, State(nav.sticky.backing).vertexColor)
		assert.equals(0, State(nav.sticky).points[1][5])
		assert.equals(28, nav.sticky:GetHeight())
		-- Section 3's header (top 456) pushes it up as it reaches the top.
		nav.area:ScrollTo(440, true)
		assert.equals("Category 2", State(nav.sticky.text).text)
		assert.equals(12, State(nav.sticky).points[1][5])
		nav.area:ScrollTo(456, true)
		assert.is_false(State(nav.sticky).shown)
		nav.area:ScrollTo(461, true)
		assert.equals("Category 3", State(nav.sticky.text).text)
	end)

	it("keeps the lines of a box around it above its rows and pinned header", function()
		local _, UI = Setup()
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(200, 220)
		local box = UI:Box(holder, { fill = "background", shadow = "inner" })
		local inset = box:GetInset()
		local nav = UI:NavList(holder, { items = Items(12), width = 200 - 2 * inset, height = 220 - 2 * inset })
		nav:SetPoint("TOPLEFT", inset, -inset)
		nav.area:ScrollTo(250, true)
		assert.is_true(State(nav.sticky).shown)
		local overlay = box.corners.tl:GetParent()
		local function Deepest(frame)
			local deepest = frame:GetFrameLevel() or 0
			for _, child in ipairs({ frame:GetChildren() }) do
				if child ~= overlay and child:IsObjectType("Frame") then deepest = math.max(deepest, Deepest(child)) end
			end
			return deepest
		end
		assert.is_true(overlay:GetFrameLevel() > Deepest(holder))
	end)

	it("collapses an item's deeper items from its chevron, and still chooses it on a row click", function()
		local FUI, UI = Setup()
		local seen, toggled = {}, {}
		local nav = UI:NavList(UIParent, {
			items = Items(2), height = 600,
			onSelect = function(_, id) seen[#seen + 1] = id end,
			onToggle = function(_, id, collapsed) toggled[#toggled + 1] = { id, collapsed } end,
		})
		local parent = RowOf(nav, "1.5")
		assert.is_true(State(parent.toggle).shown)
		assert.is_false(State(RowOf(nav, "1.4").toggle).shown)
		assert.is_false(State(RowOf(nav, "c1").toggle).shown)
		assert.equals(2 * 28 + 20 * 20, nav.area:GetContentHeight())
		parent.toggle:RunScript("OnClick", "LeftButton")
		assert.same({ { "1.5", true } }, toggled)
		assert.is_true(nav:IsCollapsed("1.5"))
		assert.equals(2 * 28 + 15 * 20, nav.area:GetContentHeight())
		assert.is_nil(RowOf(nav, "1.6"))
		assert.equals("c2", nav.shown[nav:IndexOf("1.5") + 1].id)
		assert.same({}, seen)
		-- Collapsed, its chevron points down.
		local symbols = FUI.Atlas.symbols
		local cell = symbols.finishes.plain.keyboard_arrow_down
		assert.equals(cell[1] * symbols.cell / symbols.width, State(RowOf(nav, "1.5").toggle.icon).texCoords[1])
		RowOf(nav, "1.5"):RunScript("OnClick", "LeftButton")
		assert.same({ "1.5" }, seen)
		assert.is_true(nav:IsCollapsed("1.5"))
		nav:SetCollapsed("1.5", false)
		assert.equals(2 * 28 + 20 * 20, nav.area:GetContentHeight())
		assert.equals(1, #toggled)
	end)

	it("starts collapsed on request, and Select expands what hides the item", function()
		local _, UI = Setup()
		local items = Items(1)
		items[6].collapsed = true
		local toggled = 0
		local nav = UI:NavList(UIParent, { items = items, height = 600, onToggle = function() toggled = toggled + 1 end })
		assert.is_true(nav:IsCollapsed("1.5"))
		assert.is_nil(nav:IndexOf("1.8"))
		nav:Select("1.8")
		assert.is_false(nav:IsCollapsed("1.5"))
		assert.equals(9, nav:IndexOf("1.8"))
		assert.equals("1.8", nav:GetValue())
		assert.equals(0, toggled)
		-- New items keep the state their ids had.
		nav:SetCollapsed("1.5", true)
		nav:SetItems(Items(1))
		assert.is_true(nav:IsCollapsed("1.5"))
	end)

	it("takes headers without an id, and never chooses or collapses an item without one", function()
		local _, UI = Setup()
		local seen = {}
		local items = {
			{ text = "Unit Frames", header = true },
			{ id = "player", text = "Player" },
			{ text = "No id" },
			{ text = "Deeper", depth = 1 },
			{ text = "Profiles", header = true },
			{ id = "current", text = "Current", collapsed = true },
			{ id = "import", text = "Import", depth = 1 },
		}
		local nav
		assert.has_no_error(function()
			nav = UI:NavList(UIParent, { items = items, height = 300, onSelect = function(_, id) seen[#seen + 1] = id end })
		end)
		assert.equals("Unit Frames", State(RowOf(nav, nil).text).text)
		-- Without a value, the row without an id isn't the chosen one.
		local plain
		for _, row in ipairs(nav.rows) do
			if row.item and row.item.text == "No id" then plain = row end
		end
		assert.is_false(State(plain.marker).shown)
		assert.is_false(State(plain.toggle).shown)
		plain:RunScript("OnClick", "LeftButton")
		assert.is_nil(nav:GetValue())
		assert.same({}, seen)
		assert.is_nil(nav:IndexOf(nil))
		-- The ones with ids still work.
		assert.is_nil(nav:IndexOf("import"))
		nav:Select("import")
		assert.is_false(nav:IsCollapsed("current"))
		assert.has_no_error(function()
			nav:SetCollapsed(nil, true)
			nav:Select(nil)
			nav:SetItems(items)
		end)
	end)

	it("takes new items, and keeps a short list's rows without a bar", function()
		local _, UI = Setup()
		local nav = UI:NavList(UIParent, { items = Items(12), value = "1.1", height = 200 })
		nav:SetItems({ { id = "a", text = "A" }, { id = "b", text = "B" } })
		assert.is_false(State(nav.area.bar).shown)
		assert.equals(40, nav.area:GetContentHeight())
		assert.is_not_nil(RowOf(nav, "b"))
		assert.is_false(State(nav.rows[3]).shown)
		nav:SetSize(160, 400)
		assert.equals(160, nav.area:GetWidth())
		assert.equals(400, nav.area:GetHeight())
	end)

	-- The area's new size scrolls it at once, and the scroll reads the tops
	-- of the rows that show: Layout measures them before it sizes the area.
	it("lays out grown items at a new size and keeps a valid scroll", function()
		local _, UI = Setup()
		local nav = UI:NavList(UIParent, { items = Items(1), height = 200 })
		nav.area:ScrollTo(100, true)
		nav:SetItemsRaw(Items(12))
		nav:SetSize(160, 300)
		assert.equals(300, nav.area:GetHeight())
		assert.equals(12 * 228, nav.area:GetContentHeight())
		local scroll = nav.area:GetScroll()
		assert.is_true(scroll >= 0 and scroll <= 12 * 228 - 300)
		assert.equals(nav.shown[nav:IndexAt(scroll)], nav.rows[1].item)
	end)
end)

describe("Toggle #components", function()
	local function Knob(toggle)
		return State(toggle.knob).points[1][4] - toggle.inset
	end

	it("flips on a click, slides its knob and calls onChange for clicks only", function()
		local _, UI = Setup()
		local seen = {}
		local toggle = UI:Toggle(UIParent, { label = "Glow", onChange = function(_, value) seen[#seen + 1] = value end })
		assert.is_false(toggle:GetValue())
		assert.equals(0, Knob(toggle))
		toggle:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(toggle:GetValue())
		assert.is_true(math.abs(Knob(toggle) - toggle.travel) < 1)
		toggle:SetValue(false)
		assert.equals(0, Knob(toggle))
		assert.same({ true }, seen)
	end)

	it("is green when on and red when off, lighter under the mouse", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local toggle = UI:Toggle(UIParent, { value = true })
		assert.same(colors.toggleOn, State(toggle.box.fill).vertexColor)
		toggle:GetFrame():RunScript("OnEnter")
		assert.same(colors.toggleOnHover, State(toggle.box.fill).vertexColor)
		assert.same(colors.borderStrong, State(toggle.knobBox.corners.tl).vertexColor)
		toggle:GetFrame():RunScript("OnClick", "LeftButton")
		assert.same(colors.toggleOffHover, State(toggle.box.fill).vertexColor)
		toggle:GetFrame():RunScript("OnLeave")
		assert.same(colors.toggleOff, State(toggle.box.fill).vertexColor)
	end)

	it("ignores clicks while disabled, and is smaller than a segment button", function()
		local _, UI = Setup()
		local changes = 0
		local toggle = UI:Toggle(UIParent, { label = "Locked", value = true, onChange = function() changes = changes + 1 end })
		toggle:SetEnabled(false)
		toggle:GetFrame():RunScript("OnClick", "LeftButton")
		assert.is_true(toggle:GetValue())
		assert.equals(0, changes)
		assert.same(UI.theme.colors.surfaceDisabled, State(toggle.box.fill).vertexColor)
		assert.same(UI.theme.colors.borderDisabled, State(toggle.knobBox.corners.tl).vertexColor)
		assert.equals(0.55, toggle.label:GetFrame():GetAlpha())
		assert.is_true(toggle.track:GetHeight() < UI.theme.controls.md)
	end)

	it("slides its knob through Polymorph where motion is on", function()
		local FUI, UI = Setup()
		FUI.motion = true
		local toggle = UI:Toggle(UIParent, { value = true })
		assert.is_true(math.abs(Knob(toggle) - toggle.travel) < 1)
		toggle:Apply()
		assert.is_true(math.abs(Knob(toggle) - toggle.travel) < 1)
	end)
end)

describe("Form text #components", function()

	it("stacks a field's label above it and its description under it, at its width", function()
		local FUI, UI = Setup()
		local TextHeight = FUI.Widget.TextHeight
		local input = UI:Input(UIParent, { width = 200, label = "Name", description = "As it shows in chat." })
		local frame, control = input:GetFrame(), input.control
		assert.is_true(frame ~= control)
		assert.equals(frame, control:GetParent())
		local label = TextHeight(input.label:GetFrame())
		assert.same({ "TOPLEFT", frame, "TOPLEFT", 0, -(label + 4) }, State(control).points[1])
		assert.equals(200, input.description:GetFrame():GetWidth())
		assert.equals(label + 4 + control:GetHeight() + 4 + TextHeight(input.description:GetFrame()), frame:GetHeight())
		-- Label: small, medium, muted. Subtext: smaller, muted.
		local _, labelSize = UI:Font("formLabel")
		local _, subtextSize = UI:Font("description")
		assert.equals(UI.theme.fonts.faces.medium, State(input.label:GetFrame()).font[1]:match("[^\\]+$"))
		assert.equals(labelSize, State(input.label:GetFrame()).font[2])
		assert.is_true(subtextSize < labelSize)
		assert.same(UI.theme.colors.textMuted, State(input.label:GetFrame()).textColor)
		assert.same(UI.theme.colors.textMuted, State(input.description:GetFrame()).textColor)
		-- Disabled: the field greys out; label and subtext dim but keep their colour.
		input:SetEnabled(false)
		assert.same(UI.theme.colors.surfaceDisabled, State(input.box.fill).vertexColor)
		assert.same(UI.theme.colors.borderDisabled, State(input.box.corners.tl).vertexColor)
		assert.same(UI.theme.colors.textDisabled, State(input.placeholder).textColor)
		assert.same(UI.theme.colors.textMuted, State(input.label:GetFrame()).textColor)
		assert.equals(0.55, input.label:GetFrame():GetAlpha())
		assert.equals(0.55, input.description:GetFrame():GetAlpha())
		input:SetEnabled(true)
		assert.equals(1, input.label:GetFrame():GetAlpha())
	end)

	it("wraps every field, unless it is part of another widget (form = false)", function()
		local _, UI = Setup()
		local input = UI:Input(UIParent, { width = 200 })
		assert.is_true(input:GetFrame() ~= input.control)
		assert.equals(input.control:GetHeight(), input:GetHeight())
		assert.is_nil(input.label)
		local bare = UI:Input(UIParent, { width = 200, form = false })
		assert.equals(bare:GetFrame(), bare.control)
	end)

	it("shows an error in red in place of the description, and puts the description back", function()
		local _, UI = Setup()
		local colors = UI.theme.colors
		local input = UI:Input(UIParent, { width = 200, label = "Name", description = "As it shows in chat." })
		local height = input:GetHeight()
		input:SetError("Names are 2 to 12 letters.")
		assert.equals("Names are 2 to 12 letters.", input:GetError())
		assert.same(colors.danger, State(input.box.corners.tl).vertexColor)
		assert.equals("Names are 2 to 12 letters.", State(input.description:GetFrame()).text)
		assert.same(colors.danger, State(input.description:GetFrame()).textColor)
		input:SetError(nil)
		assert.same(colors.border, State(input.box.corners.tl).vertexColor)
		assert.equals("As it shows in chat.", State(input.description:GetFrame()).text)
		assert.same(colors.textMuted, State(input.description:GetFrame()).textColor)
		assert.equals(height, input:GetHeight())
	end)

	it("grows a field without a description for its error, and shrinks back", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { width = 160, error = "Pick one.", options = { { value = 1, label = "One" } } })
		assert.same(UI.theme.colors.danger, State(select.box.corners.tl).vertexColor)
		assert.is_true(select:GetHeight() > select.control:GetHeight())
		select:SetError(nil)
		assert.is_false(State(select.description:GetFrame()).shown)
		assert.equals(select.control:GetHeight(), select:GetHeight())
	end)

	it("turns a row control's or a slider's border red, its subtext under the label", function()
		local _, UI = Setup()
		local danger = UI.theme.colors.danger
		local check = UI:Checkbox(UIParent, { label = "Lock", error = "Unlock to move." })
		assert.same(danger, State(check.box.corners.tl).vertexColor)
		-- Lined up with the label: the box's width and the label's gap in.
		assert.same({ "TOPLEFT", check.boxFrame, "TOPRIGHT", 8 }, { unpack(State(check.label:GetFrame()).points[1], 1, 4) })
		assert.equals(check.boxFrame:GetWidth() + 8, State(check.description:GetFrame()).points[1][4])
		local toggle = UI:Toggle(UIParent, { label = "Glow", error = "Needs a border." })
		assert.same(danger, State(toggle.box.corners.tl).vertexColor)
		local swatch = UI:ColorSwatch(UIParent, { label = "Border", error = "Too dark." })
		assert.same(danger, State(swatch.box.corners.tl).vertexColor)
		local slider = UI:Slider(UIParent, { label = "Scale", error = "Too big." })
		assert.same(danger, State(slider.box.corners.tl).vertexColor)
		slider:SetError(nil)
		assert.same(UI.theme.colors.borderDisabled, State(slider.box.corners.tl).vertexColor)
	end)

	it("opens a labelled Select's list under the button, not under its description", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, {
			label = "Quality", description = "The lowest quality to list.",
			options = { { value = 1, label = "One" } },
		})
		select.control:RunScript("OnClick", "LeftButton")
		assert.is_true(select:IsOpen())
		assert.equals(select.control, State(select.popup).points[1][2])
		select:SetEnabled(false)
		assert.is_false(select:IsOpen())
		assert.is_true(select.state.disabled)
	end)

	it("puts a row control's description under its label, and grows the row", function()
		local FUI, UI = Setup()
		local TextHeight = FUI.Widget.TextHeight
		for _, kind in ipairs({ "Checkbox", "Toggle", "ColorSwatch" }) do
			local widget = UI[kind](UI, UIParent, { label = "Glow", description = "A soft light around the frame." })
			local label, description = widget.label:GetFrame(), widget.description:GetFrame()
			local point = State(description).points[1]
			assert.equals(widget:GetFrame(), point[2], kind)
			local labelTop = -State(label).points[1][5]
			assert.equals(-(labelTop + TextHeight(label) + 4), point[5], kind)
			assert.is_true(widget:GetHeight() >= -point[5] + TextHeight(description) - 0.01, kind)
			assert.equals(FUI.Widget.ROW_WIDTH, widget:GetWidth(), kind)
		end
	end)

	it("puts a slider's description under its track", function()
		local FUI, UI = Setup()
		local slider = UI:Slider(UIParent, { label = "Scale", description = "The frame's size.", width = 220 })
		local track = slider.field:GetHeight() + 4 + slider.track:GetHeight()
		assert.equals(-(track + 4), State(slider.description:GetFrame()).points[1][5])
		assert.equals(track + 4 + FUI.Widget.TextHeight(slider.description:GetFrame()), slider:GetHeight())
	end)
end)

describe("SearchBox scopes and keys #components", function()
	local SCOPES = { { value = "all", label = "All" }, { value = "names", label = "Names" }, { value = "notes", label = "Notes" } }

	local function Calls(region, name)
		local count = 0
		for _, call in ipairs(region.__calls) do
			if call[1] == name then count = count + 1 end
		end
		return count
	end

	it("hands arrows, Enter and Escape to the host", function()
		local _, UI = Setup()
		local arrows, entered, escaped = {}, {}, 0
		local box = UI:SearchBox(UIParent, {
			onArrow = function(_, key) arrows[#arrows + 1] = key end,
			onEnter = function(_, text) entered[#entered + 1] = text; return false end,
			onEscape = function() escaped = escaped + 1; return false end,
		})
		local edit = box.edit
		edit:RunScript("OnArrowPressed", "DOWN")
		edit:RunScript("OnArrowPressed", "UP")
		assert.same({ "DOWN", "UP" }, arrows)
		box:SetText("ore")
		edit:RunScript("OnEnterPressed")
		assert.same({ "ore" }, entered)
		assert.equals(0, Calls(edit, "ClearFocus"))
		edit:RunScript("OnEscapePressed")
		assert.equals(1, escaped)
		assert.equals("ore", box:GetText())
	end)

	it("leaves the field on Enter and clears it on Escape without the callbacks", function()
		local _, UI = Setup()
		local box = UI:SearchBox(UIParent, { text = "ore" })
		box.edit:RunScript("OnEnterPressed")
		assert.equals(1, Calls(box.edit, "ClearFocus"))
		box.edit:RunScript("OnEscapePressed")
		assert.equals("", box:GetText())
	end)

	it("picks a scope from a trigger in its right end, behind a divider", function()
		local _, UI = Setup()
		local seen = {}
		local box = UI:SearchBox(UIParent, {
			width = 260, scopes = SCOPES, onScopeChange = function(_, scope) seen[#seen + 1] = scope end,
		})
		local scope, control = box.scope, box.control
		assert.equals("all", box:GetScope())
		assert.equals(control, scope.control:GetParent())
		assert.same({ "RIGHT", control, "RIGHT", 0, 0 }, State(scope.control).points[1])
		assert.equals(control:GetHeight(), scope.control:GetHeight())
		-- No border of its own: the field's is the only one.
		assert.is_false(State(scope.box.corners.tl).shown)
		assert.is_true(State(box.divider.textures.strip).shown)
		-- The text stops before the clear button, which stops before the trigger.
		assert.same({ "RIGHT", scope.control, "LEFT", -4, 0 }, State(box.clear).points[1])
		assert.is_true(-State(box.edit).points[2][4] >= scope.control:GetWidth())
		scope.control:RunScript("OnClick", "LeftButton")
		assert.is_true(scope:IsOpen())
		assert.equals(control, State(scope.popup).points[1][2])
		assert.equals(260, scope.popup:GetWidth())
		scope.rows[2]:RunScript("OnClick", "LeftButton")
		assert.equals("names", box:GetScope())
		assert.same({ "names" }, seen)
		box:SetScope("notes")
		assert.equals("notes", box:GetScope())
		assert.equals("Notes", State(scope.text).text)
		assert.same({ "names" }, seen)
		box:SetEnabled(false)
		assert.is_true(scope.state.disabled)
	end)
end)

describe("Select previews #components", function()
	local FRIZ, MORPHEUS = "Fonts\\FRIZQT__.TTF", "Fonts\\MORPHEUS.TTF"
	local BAR = "Interface\\TargetingFrame\\UI-StatusBar"

	local function Font(region) return State(region).font[1] end

	-- The x of the last shadow offset set on a font string.
	local function ShadowX(region)
		local x
		for _, call in ipairs(region.__calls) do
			if call[1] == "SetShadowOffset" then x = call[2] end
		end
		return x
	end

	it("draws an option's label in its font, in the list and in the button", function()
		local FUI, UI = Setup()
		local body, size = UI:Font("body")
		local select = UI:Select(UIParent, {
			value = "friz",
			options = {
				{ value = "friz", label = "Friz Quadrata", font = FRIZ },
				{ value = "morpheus", label = "Morpheus", font = MORPHEUS },
				{ value = "plain", label = "Theme font" },
				{ value = "broken", label = "Missing", font = "" },
			},
		})
		assert.equals(FRIZ, Font(select.text))
		select:Open()
		assert.equals(FRIZ, Font(select.rows[1].text))
		assert.equals(MORPHEUS, Font(select.rows[2].text))
		assert.equals(size, State(select.rows[2].text).font[2])
		assert.equals(body, Font(select.rows[3].text))
		-- A font the client can't load falls back to the theme's.
		assert.equals(body, Font(select.rows[4].text))
		select.rows[3]:RunScript("OnClick", "LeftButton")
		assert.equals(body, Font(select.text))
	end)

	it("draws a texture strip behind an option's label, and reuses rows without one", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, {
			value = "bar",
			options = { { value = "bar", label = "Blizzard", texture = BAR, textureColor = "accent" }, { value = "none", label = "None" } },
		})
		assert.is_true(State(select.preview).shown)
		assert.equals(BAR, State(select.preview).texture)
		select:Open()
		local row = select.rows[1]
		assert.is_true(State(row.preview).shown)
		assert.equals(BAR, State(row.preview).texture)
		assert.same(UI.theme.colors.accent, State(row.preview).vertexColor)
		assert.equals("BORDER", State(row.preview).layer)
		assert.is_false(State(select.rows[2].preview).shown)
		-- Readable on the art: a black shadow under the label, none without.
		assert.equals(1, ShadowX(row.text))
		assert.equals(0, ShadowX(select.rows[2].text))
		select:Close()
		select:SetOptions({ { value = "plain", label = "Plain" } })
		select:SetValue("plain")
		assert.is_false(State(select.preview).shown)
		select:Open()
		assert.is_false(State(select.rows[1].preview).shown)
	end)

	it("shows no preview on the button while several options are chosen", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, {
			multiple = true, values = { a = true, b = true },
			options = { { value = "a", label = "A", texture = BAR }, { value = "b", label = "B", font = FRIZ } },
		})
		assert.is_false(State(select.preview).shown)
		assert.equals(UI:Font("body"), Font(select.text))
	end)
end)

describe("Form control widths #components", function()
	it("widens and narrows a field, its subtext and its label's line with its frame", function()
		local _, UI = Setup()
		for _, kind in ipairs({ "Input", "SearchBox", "TextBox" }) do
			local field = UI[kind](UI, UIParent, { width = 160, label = "Name", description = "Shown in chat." })
			field:SetWidth(320)
			assert.equals(320, field.control:GetWidth(), kind)
			assert.equals(320, field:GetWidth(), kind)
			assert.equals(320, field.description:GetFrame():GetWidth(), kind)
			field:SetSize(200, 10)
			assert.equals(200, field.control:GetWidth(), kind)
			-- The height follows what it shows, not the size given.
			assert.is_true(field:GetHeight() > field.control:GetHeight(), kind)
		end
	end)

	it("moves a search box's scope trigger to the field's new right end", function()
		local _, UI = Setup()
		local box = UI:SearchBox(UIParent, { width = 200, scopes = { { value = "all", label = "All" } } })
		local scopeWidth = box.scope.control:GetWidth()
		box:SetWidth(360)
		assert.equals(360, box.control:GetWidth())
		assert.same({ "RIGHT", box.control, "RIGHT", 0, 0 }, State(box.scope.control).points[1])
		assert.equals(scopeWidth, box.scope.control:GetWidth())
	end)

	it("stretches a Select's trigger, and its list with it", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { options = { { value = 1, label = "One" } } })
		assert.equals(160, select.control:GetWidth())
		select:SetWidth(300)
		assert.equals(300, select.control:GetWidth())
		select:Open()
		assert.equals(300, select.popup:GetWidth())
	end)

	it("stretches a slider's track, keeping the value field at the right end and the thumb's place", function()
		local _, UI = Setup()
		local slider = UI:Slider(UIParent, { min = 0, max = 10, value = 10, width = 200, description = "The frame's size." })
		slider:SetWidth(400)
		assert.equals(400, slider.track:GetWidth())
		assert.equals(400, slider.description:GetFrame():GetWidth())
		assert.same({ "TOPRIGHT", slider:GetFrame(), "TOPRIGHT", 0, 0 }, State(slider.field:GetFrame()).points[1])
		local size = slider.thumb:GetWidth()
		assert.is_true(math.abs(State(slider.thumb).points[1][4] - (400 - size)) < 1)
		assert.equals(48, slider.field:GetWidth())
	end)

	it("follows a size the client gives through two anchors", function()
		local _, UI = Setup()
		local select = UI:Select(UIParent, { label = "Anchor", options = { { value = 1, label = "One" } } })
		-- What the client does once two anchors resolve the frame's width.
		select:GetFrame():RunScript("OnSizeChanged", 280, 40)
		assert.equals(280, select.control:GetWidth())
	end)

	it("wraps a row control's label and subtext at the width it is given", function()
		local _, UI = Setup()
		local toggle = UI:Toggle(UIParent, { label = "Glow", description = "A soft light around the frame." })
		toggle:SetWidth(300)
		assert.equals(300, toggle:GetWidth())
		local column = 300 - toggle.track:GetWidth() - 8
		assert.equals(column, toggle.description:GetFrame():GetWidth())
		assert.equals(column, toggle.label:GetFrame():GetWidth())
	end)
end)

describe("Border levels at scale #components", function()
	-- Counts GetChildren calls while `build` runs.
	local function CountChildrenCalls(build)
		local Methods = Helpers.Mock.Methods
		local original, count = Methods.GetChildren, 0
		Methods.GetChildren = function(...)
			count = count + 1
			return original(...)
		end
		local ok, result = pcall(build)
		Methods.GetChildren = original
		assert(ok, result)
		return count, result
	end

	it("builds 500 bordered widgets under one box without walking any frame's children", function()
		local _, UI = Setup()
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(400, 400)
		local box = UI:Box(holder, { fill = "background", shadow = "inner" })
		local content = CreateFrame("Frame", nil, holder)
		local count, widgets = CountChildrenCalls(function()
			local made = {}
			for index = 1, 500 do
				local kind = ({ "Button", "Checkbox", "Input", "Toggle" })[index % 4 + 1]
				made[index] = UI[kind](UI, content, { text = "Item", label = "Item" })
				made[index]:Apply()
			end
			return made
		end)
		assert.equals(0, count)
		-- The holder's lines still draw over every widget's own lines.
		local overlay = box.corners.tl:GetParent()
		for _, widget in ipairs({ widgets[1], widgets[250], widgets[500] }) do
			assert.is_true(overlay:GetFrameLevel() > widget.box.corners.tl:GetParent():GetFrameLevel())
		end
	end)

	it("puts a box made after its content above that content", function()
		local _, UI = Setup()
		local holder = CreateFrame("Frame", nil, UIParent)
		local inner = UI:Button(holder, { text = "Made first" })
		local count, box = CountChildrenCalls(function()
			return UI:Box(holder, { fill = "background" })
		end)
		assert.equals(0, count)
		assert.is_true(box.corners.tl:GetParent():GetFrameLevel() > inner.box.corners.tl:GetParent():GetFrameLevel())
	end)
end)

describe("Light #components", function()
	it("runs light inside a box's lines, added in a colour, and fades it out when off", function()
		local FUI, UI = Setup()
		local accent = UI.theme.colors.accent
		local box = UI:Box(CreateFrame("Frame", nil, UIParent), { fill = "panel" })
		box:SetLight(true, "accent")
		local light = box.lights["corner.tl"]
		assert.equals(FUI:Media("Shadows"), State(light).texture)
		assert.equals("ADD", State(light).blendMode)
		assert.same(accent, State(light).vertexColor)
		-- Over the line, so a chamfer's inner step never cuts into it.
		assert.equals("BORDER", State(light).layer)
		assert.equals(1, State(light).sublevel)
		assert.is_not_nil(box.lights["edge.top"])
		box:SetLight(false)
		assert.equals(0, State(light).vertexColor[4])
	end)

	-- The rail piece a texture shows, by its texture coordinates.
	local function RailPiece(FUI, texture)
		local rails, coords = FUI.Atlas.rails, State(texture).texCoords
		for name, cell in pairs(rails.pieces) do
			if math.abs((cell[1] * FUI.Atlas.cell + FUI.Atlas.crop) / rails.width - coords[1]) < 1e-6
				and math.abs((cell[2] * FUI.Atlas.cell + FUI.Atlas.crop) / rails.height - coords[3]) < 1e-6 then
				return name
			end
		end
	end

	it("fades a tab's light out at the foot of its walls, not on along the rail", function()
		local FUI, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(120, 40)
		local box = UI:Box(frame, {
			corners = { tl = "chamfer", tr = "chamfer", bl = "joinChamfer", br = "joinChamfer" }, open = { bottom = true },
		})
		box:SetLight(true, "accent")
		local size, texel = box:GetMetrics()
		assert.is_nil(box.lights["corner.bl"])
		assert.is_nil(box.lights["edge.bottom"])
		-- The taper ends two texels into the join.
		for _, edge in ipairs({ "left", "right" }) do
			local foot = box.lights["foot." .. edge .. ".s"]
			assert.equals("light.foot." .. edge .. ".s", RailPiece(FUI, foot), edge)
			assert.same({ "BOTTOMLEFT", box.edges[edge], "BOTTOMLEFT" }, { unpack(State(foot).points[1], 1, 3) }, edge)
			assert.equals(size, foot:GetWidth(), edge)
			assert.same(UI.theme.colors.accent, State(foot).vertexColor, edge)
			local wall = State(box.lights["edge." .. edge]).points[2]
			assert.is_true(math.abs(wall[5] - 20 * texel) < 1e-6, edge)
			assert.is_true(math.abs(foot:GetHeight() - 22 * texel) < 1e-6, edge)
			assert.equals(-2 * texel, State(foot).points[1][5])
		end
		-- The top runs whole between its chamfers.
		assert.is_nil(box.lights["foot.top.w"])

		-- A short wall needs only the taper, even after hiding and showing it.
		frame:SetHeight(2 * size + 8 * texel)
		box:Apply()
		box:SetShown(false)
		box:SetShown(true)
		local foot = box.lights["foot.left.s"]
		assert.is_true(State(foot).shown)
		assert.is_true(math.abs(foot:GetHeight() - 10 * texel) < 1e-6)
		assert.is_false(State(box.lights["edge.left"]).shown)
	end)

	it("fades a side tab's light where its line runs through into the drawer's", function()
		local FUI, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(80, 40)
		local box = UI:Box(frame, {
			corners = { tl = "through", bl = "joinChamfer" }, open = { left = true },
		})
		box:SetLight(true, "accent")
		assert.equals("light.foot.top.w", RailPiece(FUI, box.lights["foot.top.w"]))
		assert.equals("light.foot.bottom.w", RailPiece(FUI, box.lights["foot.bottom.w"]))
		assert.is_nil(box.lights["foot.right.n"])
	end)

	it("starts a side tab's top foot where its chamfered bottom foot starts", function()
		local _, UI = Setup()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(80, 40)
		local box = UI:Box(frame, {
			corners = { tl = "through", bl = "joinChamfer" }, open = { left = true },
		})
		box:SetLight(true, "accent")
		local size, texel = box:GetMetrics()
		-- A foot's outer x from the box's left: its edge piece's start plus its offset.
		local function Outer(edge)
			return (box:EdgeSpan(edge, size)) + State(box.lights["foot." .. edge .. ".w"]).points[1][4]
		end
		assert.is_true(math.abs(Outer("top") - (size - 2 * texel)) < 1e-6)
		assert.is_true(math.abs(Outer("top") - Outer("bottom")) < 1e-6)
		local top, bottom = box.lights["foot.top.w"], box.lights["foot.bottom.w"]
		assert.is_true(math.abs(top:GetWidth() - bottom:GetWidth()) < 1e-6)
		-- The straight light starts where each foot ends.
		for _, edge in ipairs({ "top", "bottom" }) do
			local foot = box.lights["foot." .. edge .. ".w"]
			local light = State(box.lights["edge." .. edge]).points[1]
			assert.is_true(math.abs(Outer(edge) + foot:GetWidth() - (box:EdgeSpan(edge, size)) - light[4]) < 1e-6, edge)
		end
	end)

	it("runs light along a rail's pieces", function()
		local _, UI = Setup()
		local host = CreateFrame("Frame", nil, UIParent)
		host:SetSize(200, 40)
		local rail = UI:Rail(host, { axis = "h", from = { host, "TOPLEFT" }, to = { host, "TOPRIGHT" }, ends = "fade" })
		assert.is_nil(rail.textures.stripLight)
		rail:SetLight(true, "danger")
		for _, key in ipairs({ "stripLight", "fromLight", "toLight" }) do
			assert.is_true(State(rail.textures[key]).shown, key)
			assert.same(UI.theme.colors.danger, State(rail.textures[key]).vertexColor, key)
		end
		rail:SetLight(false)
		assert.is_false(State(rail.textures.stripLight).shown)
	end)

	it("lights the chosen tab only", function()
		local _, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 400, height = 200, title = "Window" })
		local tabs = UI:Tabs(panel, { tabs = { { value = "a", label = "A" }, { value = "b", label = "B" } }, value = "a" })
		local first = tabs.tabs[1].open
		assert.is_true(first.lightShown)
		assert.equals(UI.theme.tab.selected.light, first.lightToken)
		assert.same(UI.theme.colors.accent, State(first.lights["edge.top"]).vertexColor)
	end)

	it("turns the bloom to rise from any edge", function()
		local FUI = Setup()
		-- The client's eight coordinates: top-left, bottom-left, top-right, bottom-right.
		local RISING = {
			bottom = { 0, 0, 0, 1, 1, 0, 1, 1 }, top = { 0, 1, 0, 0, 1, 1, 1, 0 },
			left = { 0, 1, 1, 1, 0, 0, 1, 0 }, right = { 1, 0, 0, 0, 1, 1, 0, 1 },
		}
		for edge, coords in pairs(RISING) do
			local texture = UIParent:CreateTexture()
			FUI.Pieces.SetBloom(texture, edge)
			assert.same(coords, State(texture).texCoords, edge)
			assert.equals("ADD", State(texture).blendMode, edge)
		end
		assert.has_error(function() FUI.Pieces.SetBloom(UIParent:CreateTexture(), "up") end)
	end)
end)

describe("Input view #components", function()
	local function CursorResets(edit)
		local count = 0
		for _, call in ipairs(edit.__calls) do
			if call[1] == "SetCursorPosition" and call[2] == 0 then count = count + 1 end
		end
		return count
	end

	it("puts text set while hidden and 0 wide back in view once shown and sized", function()
		local _, UI = Setup()
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:Hide()
		local input = UI:Input(holder, { width = 0 })
		local edit = input.edit
		input:SetText("1.25")
		local before = CursorResets(edit)
		assert.is_true(before >= 1)
		holder:Show()
		edit:RunScript("OnShow")
		assert.is_true(CursorResets(edit) > before)
		local shown = CursorResets(edit)
		input:SetWidth(120)
		edit:RunScript("OnSizeChanged", 100, 20)
		assert.is_true(CursorResets(edit) > shown)
		assert.equals("1.25", input:GetText())
	end)

	it("leaves the cursor alone while the user edits", function()
		local _, UI = Setup()
		local input = UI:Input(UIParent, {})
		input.edit:RunScript("OnEditFocusGained")
		local before = CursorResets(input.edit)
		input:SetText("typing")
		input.edit:RunScript("OnSizeChanged", 100, 20)
		assert.equals(before, CursorResets(input.edit))
	end)

	it("shows a slider's centred value set before it had a width", function()
		local _, UI = Setup()
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:Hide()
		local slider = UI:Slider(holder, { min = 0, max = 2, step = 0.05, value = 1 })
		slider:SetValue(1.5)
		local edit = slider.field.edit
		local before = CursorResets(edit)
		edit:RunScript("OnShow")
		assert.is_true(CursorResets(edit) > before)
		assert.equals("1.50", slider.field:GetText())
	end)
end)

describe("SplitPanel pane visibility #components", function()
	local PANES = {
		{ key = "nav", size = 150, min = 100, max = 200 },
		{ key = "main", min = 200 },
		{ key = "info", size = 150, min = 120 },
	}

	local function Split(UI, parent)
		local panes = {}
		for index, pane in ipairs(PANES) do panes[index] = { key = pane.key, size = pane.size, min = pane.min, max = pane.max } end
		return UI:SplitPanel(parent or UIParent, { width = 600, height = 300, panes = panes })
	end

	local function Near(expected, actual)
		assert.is_true(math.abs(expected - actual) < 0.75, ("expected about %s, got %s"):format(expected, actual))
	end

	it("hides a pane and its rail, and the others take the room", function()
		local _, UI = Setup()
		local split = Split(UI)
		local before = { split.panes[1]:GetWidth(), split.panes[2]:GetWidth() }
		split:SetPaneShown("info", false)
		assert.is_false(split:IsPaneShown("info"))
		assert.is_false(State(split.panes[3]).shown)
		assert.is_false(State(split.dividers[2]).shown)
		assert.is_false(State(split.dividers[2].rail.textures.strip).shown)
		assert.is_true(State(split.dividers[1]).shown)
		Near(150, split.panes[1]:GetWidth())
		Near(split:Room() - 150, split.panes[2]:GetWidth())
		split:SetPaneShown("info", true)
		assert.is_true(split:IsPaneShown("info"))
		Near(before[1], split.panes[1]:GetWidth())
		Near(before[2], split.panes[2]:GetWidth())
		assert.is_true(State(split.dividers[2]).shown)
	end)

	it("gives the leftover space to the last shown pane while the flexible one is hidden", function()
		local _, UI = Setup()
		local resized = {}
		local split = Split(UI)
		split.opts.onResize = function(_, sizes) resized[#resized + 1] = sizes end
		split:SetPaneShown("main", false)
		Near(150, split.panes[1]:GetWidth())
		Near(split:Room() - 150, split.panes[3]:GetWidth())
		-- Rail 1 now parts nav from info; dragging it keeps info's saved size.
		local cursor = Helpers.Mock.cursor
		local divider = split.dividers[1]
		cursor.x, cursor.y = 100, 100
		divider:RunScript("OnMouseDown", "LeftButton")
		cursor.x = 130
		divider:RunScript("OnUpdate", 0.016)
		divider:RunScript("OnMouseUp", "LeftButton")
		Near(180, split.panes[1]:GetWidth())
		Near(180, split:GetSizes().nav)
		assert.equals(150, split:GetSizes().info)
		assert.equals(150, resized[#resized].info)
		split:SetPaneShown("main", true)
		Near(150, split.panes[3]:GetWidth())
	end)

	it("bounds a window by the shown panes' mins", function()
		local _, UI = Setup()
		local panel = UI:Panel(UIParent, { width = 640, height = 340, resizable = true })
		local frame = panel:GetFrame()
		-- The mock keeps no bounds: the window's own, and the last ones set.
		rawset(frame, "GetResizeBounds", function() return 200, 100, 1200, 900 end)
		local function MinWidth()
			local width
			for _, call in ipairs(frame.__calls) do
				if call[1] == "SetResizeBounds" then width = call[2] end
			end
			return width
		end
		local split = Split(UI, frame)
		split:Bound(frame)
		local full = MinWidth()
		split:SetPaneShown("info", false)
		local _, texel = split.box:GetMetrics()
		Near(full - 120 - texel, MinWidth())
		split:SetPaneShown("info", true)
		Near(full, MinWidth())
	end)
end)

describe("NavList backing #components", function()
	it("draws the pinned header on the fill it is given, opaque", function()
		local _, UI = Setup()
		local items = {}
		for section = 1, 4 do
			items[#items + 1] = { text = "Section " .. section, header = true }
			for entry = 1, 10 do items[#items + 1] = { id = section .. "." .. entry, text = "Entry " .. entry } end
		end
		local nav = UI:NavList(UIParent, { items = items, height = 200, backing = "panel" })
		nav.area:ScrollTo(100, true)
		assert.is_true(State(nav.sticky).shown)
		local panel = UI.theme.colors.panel
		assert.same({ panel[1], panel[2], panel[3], 1 }, State(nav.sticky.backing).vertexColor)
		local plain = UI:NavList(UIParent, { items = items, height = 200 })
		plain.area:ScrollTo(100, true)
		local background = UI.theme.colors.background
		assert.same({ background[1], background[2], background[3], 1 }, State(plain.sticky.backing).vertexColor)
	end)

	it("shades header text, the pinned one too, and clears it on a reused row", function()
		local _, UI = Setup()
		local items = {}
		for section = 1, 4 do
			items[#items + 1] = { text = "Section " .. section, header = true }
			for entry = 1, 10 do items[#items + 1] = { id = section .. "." .. entry, text = "Entry " .. entry } end
		end
		-- The last shadow offset set on a font string, and its colour.
		local function Shadow(text)
			local offset, color
			for _, call in ipairs(text.__calls) do
				if call[1] == "SetShadowOffset" then offset = { call[2], call[3] } end
				if call[1] == "SetShadowColor" then color = { call[2], call[3], call[4], call[5] } end
			end
			return offset, color
		end
		local nav = UI:NavList(UIParent, { items = items, height = 200 })
		local row = nav.rows[1]
		assert.is_true(row.item.header)
		local offset, color = Shadow(row.text)
		assert.same({ 1, -1 }, offset)
		assert.same(UI.theme.colors.textShadow, color)
		nav:Bind(row, items[2])
		nav:StyleRow(row)
		assert.same({ 0, 0 }, (Shadow(row.text)))
		nav.area:ScrollTo(100, true)
		assert.is_true(State(nav.sticky).shown)
		assert.same({ 1, -1 }, (Shadow(nav.sticky.text)))
	end)
end)

describe("SplitPanel fixed panes #components", function()
	local function Near(expected, actual)
		assert.is_true(math.abs(expected - actual) < 0.75, ("expected about %s, got %s"):format(expected, actual))
	end

	local function Nested(UI, onResize)
		local split = UI:SplitPanel(UIParent, {
			width = 600, height = 400, onResize = onResize,
			panes = { { key = "nav", size = 180, min = 120 }, { key = "main", min = 200 } },
		})
		local inner = split:Split("main", {
			orientation = "vertical", padding = 0, onResize = onResize,
			panes = { { key = "head", size = 160, fixed = true }, { key = "body" } },
		})
		return split, inner
	end

	it("locks the rails beside a fixed pane: no drag, grip, light or reset", function()
		local _, UI = Setup()
		local _, inner = Nested(UI)
		local divider = inner.dividers[1]
		assert.is_true(divider.locked)
		assert.is_false(State(divider.grip).shown)
		local cursor = Helpers.Mock.cursor
		cursor.x, cursor.y = 100, 100
		divider:RunScript("OnMouseDown", "LeftButton")
		assert.is_nil(inner.dragging)
		assert.is_nil(divider:GetScript("OnUpdate"))
		divider:RunScript("OnEnter")
		assert.same(UI.theme.colors.border, State(divider.rail.textures.strip).vertexColor)
		inner:SetSizes({ head = 90 })
		divider:RunScript("OnDoubleClick")
		Near(90, inner.panes[1]:GetHeight())
		-- The rail still tees into the lines around the pane.
		assert.equals("tee", divider.rail.opts.ends)
	end)

	it("sizes a fixed pane through SetSizes only, and leaves it out of onResize", function()
		local _, UI = Setup()
		local resized = {}
		local outer, inner = Nested(UI, function(split, sizes) resized[#resized + 1] = { split = split, sizes = sizes } end)
		Near(160, inner.panes[1]:GetHeight())
		inner:SetSizes({ head = 120 })
		Near(120, inner.panes[1]:GetHeight())
		assert.equals(0, #resized)
		-- Squeezed, the body gives way to its min, never the fixed head.
		inner:SetSize(inner:GetWidth(), 150)
		Near(120, inner.panes[1]:GetHeight())
		-- A reset of the outer split reports its own panes, not the head.
		outer.dividers[1]:RunScript("OnDoubleClick")
		assert.equals(outer, resized[#resized].split)
		assert.is_nil(resized[#resized].sizes.head)
		inner:Changed()
		assert.is_nil(resized[#resized].sizes.head)
	end)

	it("keeps an unfixed split's rails draggable", function()
		local _, UI = Setup()
		local outer = Nested(UI)
		assert.is_false(outer.dividers[1].locked)
		assert.is_true(State(outer.dividers[1].grip).shown)
	end)
end)

describe("SplitPanel grip #components", function()
	it("marks a rail's grip with the baked pill, lying along horizontal rails", function()
		local FUI, UI = Setup()
		local panes = { { key = "a", size = 150 }, { key = "b" } }
		local standing = UI:SplitPanel(UIParent, { width = 400, height = 300, panes = panes })
		local grip = standing.dividers[1].grip
		assert.equals(FUI:Media("Symbols"), State(grip).texture)
		assert.equals(4, #State(grip).texCoords)
		assert.is_true(math.abs(grip:GetWidth() - grip:GetHeight() * FUI.Pieces.PILL_ASPECT) < 0.75)
		local lying = UI:SplitPanel(UIParent, {
			orientation = "vertical", width = 400, height = 300, panes = { { key = "a", size = 150 }, { key = "b" } },
		})
		local turned = lying.dividers[1].grip
		assert.equals(8, #State(turned).texCoords)
		assert.is_true(turned:GetWidth() > turned:GetHeight())
	end)

	it("keeps the grip above its rail however high the rails' overlay rises", function()
		local _, UI = Setup()
		local split = UI:SplitPanel(UIParent, { width = 400, height = 300, panes = { { key = "a", size = 150 }, { key = "b" } } })
		-- Content in a pane lifts the split's overlay above itself.
		UI:Button(split:GetPane("a"), { text = "Deep" })
		split:Layout()
		local divider = split.dividers[1]
		local overlay = divider.rail.textures.strip:GetParent()
		assert.is_true(divider:GetFrameLevel() > overlay:GetFrameLevel())
	end)
end)

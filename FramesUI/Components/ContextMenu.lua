local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A menu that opens at the cursor (or under a frame), with nested submenus.

	UI:OpenMenu({
		{ text = "Quest", isTitle = true },
		{ text = "Track", checked = true, onClick = function(item, menu) end },
		{ text = "Share", icon = 132320, disabled = not grouped },
		{ separator = true },
		{ text = "Show on map", submenu = {
			{ text = "Here", onClick = ... },
		} },
		{ text = "Abandon", onClick = ..., keepOpen = true },
	}, { anchor = frame })                  -- under a frame; without: at the cursor
	UI:CloseMenu(); UI:IsMenuOpen()

	-- Right click on any widget or frame opens a menu; items can be a
	-- function(target) that builds them on each click.
	UI:AttachMenu(widget, function(target) return items end)

An item: text, icon (a texture path or file ID), checked (true or false
shows a tick column; a function(item) is asked on every opening),
disabled, isTitle (a heading in the category colour, not clickable),
separator (a line), submenu (a list of items, opening to the right on
hover or click), onClick(item, menu) (then the menu closes, unless
keepOpen is true), tooltip (see Widget.ShowTooltip).

A click outside, Escape or a choice closes the whole menu. Every context
has one menu: its level frames and rows are made the first time they are
needed and reused by every menu opened after. Rows take theme.option;
theme.menu holds the title, separator, tick and arrow colours.
]]
local Widget = FUI.Widget
local Context = FUI.Context
local Motion = FUI.Motion
local Pieces = FUI.Pieces

local ContextMenu = Widget:Extend("ContextMenu")

local ROW_HEIGHT, SEPARATOR_HEIGHT, PADDING, MARK, GAP, MIN_WIDTH, LEVEL_GAP = 22, 9, 6, 14, 6, 120, -4
-- How far each submenu's frame sits above the one it opens from.
local LEVEL_STEP = 20

function ContextMenu:OnCreate(parent, opts)
	-- A full-screen catcher under the menu: a click on it closes the menu.
	local catcher = CreateFrame("Button", nil, parent or UIParent)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:RegisterForClicks("AnyUp")
	catcher:SetScript("OnClick", function() self:Close() end)
	catcher:EnableKeyboard(true)
	catcher:SetScript("OnKeyDown", function(_, key)
		local escape = key == "ESCAPE"
		catcher:SetPropagateKeyboardInput(not escape)
		if escape then self:Close() end
	end)
	catcher:Hide()
	self.frame = catcher
	-- levels[n]: the frame of the nth menu (1 the root), each with its rows.
	self.levels = {}
end

function ContextMenu:OnApply(theme)
	for index = 1, #self.levels do
		local level = self.levels[index]
		if level.items then self:Fill(level, level.items) end
	end
end

function ContextMenu:ApplyState()
	for _, level in ipairs(self.levels) do self:StyleRows(level) end
end

function ContextMenu:Level(depth)
	local level = self.levels[depth]
	if level then return level end
	level = CreateFrame("Frame", nil, self.frame)
	level:SetFrameLevel(self.frame:GetFrameLevel() + 10 + (depth - 1) * LEVEL_STEP)
	level:EnableMouse(true)
	level:SetClampedToScreen(true)
	level.depth = depth
	level.rows = {}
	level.box = self.context:Box(level, { fill = "panel", shadow = "outer", shine = true })
	level:Hide()
	self.levels[depth] = level
	return level
end

function ContextMenu:Row(level, index)
	local row = level.rows[index]
	if row then return row end
	row = CreateFrame("Button", nil, level)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.fill = row:CreateTexture(nil, "BACKGROUND")
	row.fill:SetAllPoints()
	row.fill:SetColorTexture(1, 1, 1, 1)
	row.check = row:CreateTexture(nil, "ARTWORK")
	Pieces.SetIcon(row.check, "check")
	row.check:SetSize(MARK, MARK)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.icon:SetSize(MARK, MARK)
	row.arrow = row:CreateTexture(nil, "ARTWORK")
	Pieces.SetSymbol(row.arrow, "chevron_right", "plain")
	row.arrow:SetSize(MARK, MARK)
	row.arrow:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetColorTexture(1, 1, 1, 1)
	row.line:SetHeight(1)
	row.line:SetPoint("LEFT", row, "LEFT", PADDING, 0)
	row.line:SetPoint("RIGHT", row, "RIGHT", -PADDING, 0)
	row.text = row:CreateFontString(nil, "OVERLAY")
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function(frame)
		row.hover = true
		self:StyleRow(row)
		self:Hover(level, row)
		if row.item and row.item.tooltip then Widget.ShowTooltip(frame, row.item.tooltip, self) end
	end)
	row:SetScript("OnLeave", function()
		row.hover = false
		self:StyleRow(row)
		if row.item and row.item.tooltip then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function() self:Pick(level, row) end)
	level.rows[index] = row
	return row
end

local function Checkable(item)
	return item.checked ~= nil
end

local function IsChecked(item)
	if type(item.checked) == "function" then return item.checked(item) == true end
	return item.checked == true
end

local function Inert(item)
	return item.separator or item.isTitle
end

-- Puts `items` on a level's rows and sizes it to the widest one.
function ContextMenu:Fill(level, items)
	level.items = items
	local checks, icons = false, false
	for _, item in ipairs(items) do
		if Checkable(item) then checks = true end
		if item.icon then icons = true end
	end
	local inset = level.box:GetInset() + 2
	local textLeft = PADDING + (checks and MARK + GAP or 0) + (icons and MARK + GAP or 0)
	local width, top = MIN_WIDTH, inset
	for index, item in ipairs(items) do
		local row = self:Row(level, index)
		row.item = item
		row.hover = false
		local separator = item.separator == true
		local height = separator and SEPARATOR_HEIGHT or ROW_HEIGHT
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", level, "TOPLEFT", inset, -top)
		row:SetPoint("TOPRIGHT", level, "TOPRIGHT", -inset, -top)
		row:SetHeight(height)
		top = top + height
		row.line:SetShown(separator)
		row.text:SetShown(not separator)
		row.text:SetFont(self.context:Font(item.isTitle and "h3" or "body"))
		row.text:SetText(item.text or "")
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", item.isTitle and PADDING or textLeft, 0)
		row.text:SetPoint("RIGHT", row, "RIGHT", -(PADDING + MARK), 0)
		row.check:ClearAllPoints()
		row.check:SetPoint("LEFT", row, "LEFT", PADDING, 0)
		row.check:SetShown(not Inert(item) and IsChecked(item))
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", row, "LEFT", PADDING + (checks and MARK + GAP or 0), 0)
		row.icon:SetShown(item.icon ~= nil and not Inert(item))
		if item.icon then row.icon:SetTexture(item.icon) end
		row.arrow:SetShown(item.submenu ~= nil and not Inert(item))
		row:Show()
		if not separator then
			local left = item.isTitle and PADDING or textLeft
			width = math.max(width, math.ceil(left + Widget.TextWidth(row.text) + PADDING + MARK + 2 * inset))
		end
	end
	for index = #items + 1, #level.rows do
		local row = level.rows[index]
		row.item = nil
		row:Hide()
	end
	level:SetSize(width, top + inset)
	self:StyleRows(level)
end

function ContextMenu:StyleRow(row)
	local item = row.item
	if not item then return end
	local context, styles, menu = self.context, self.context.theme.option, self.context.theme.menu
	local active = row.hover and not item.disabled and not Inert(item)
	local open = item.submenu ~= nil and row.opened
	local style = (active or open) and styles.hover or styles.normal
	row.fill:SetVertexColor(context:ColorRGBA(style.fill))
	local token = (item.isTitle and menu.title) or (item.disabled and menu.disabled) or style.text
	row.text:SetTextColor(context:ColorRGBA(token))
	row.check:SetVertexColor(context:ColorRGBA(item.disabled and menu.disabled or menu.check))
	row.icon:SetDesaturated(item.disabled == true)
	row.arrow:SetVertexColor(context:ColorRGBA(item.disabled and menu.disabled or menu.arrow))
	row.line:SetVertexColor(context:ColorRGBA(menu.separator))
end

function ContextMenu:StyleRows(level)
	for _, row in ipairs(level.rows) do self:StyleRow(row) end
end

--[[
Opens `items` at the cursor, or under opts.anchor. A menu already open
closes first. opts.point and opts.relativePoint place it on the anchor
(TOPLEFT on BOTTOMLEFT); opts.x and opts.y move it.
]]
function ContextMenu:Open(items, opts)
	opts = opts or {}
	self:CloseLevels(1)
	local level = self:Level(1)
	self:Fill(level, items)
	level:ClearAllPoints()
	if opts.anchor then
		local anchor = opts.anchor.GetFrame and opts.anchor:GetFrame() or opts.anchor
		level:SetPoint(opts.point or "TOPLEFT", anchor, opts.relativePoint or "BOTTOMLEFT", opts.x or 0, opts.y or -2)
	else
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		level:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + (opts.x or 0), y / scale + (opts.y or 0))
	end
	self.open = true
	self.frame:Show()
	Motion.Show(level)
end

-- A row under the mouse opens its submenu and closes deeper ones.
function ContextMenu:Hover(level, row)
	local item = row.item
	if not item or item.disabled or Inert(item) then
		self:CloseLevels(level.depth + 1)
		return
	end
	if item.submenu then
		self:OpenSubmenu(level, row)
	else
		self:CloseLevels(level.depth + 1)
	end
end

function ContextMenu:OpenSubmenu(level, row)
	local child = self.levels[level.depth + 1]
	if child and child:IsShown() and child.parentRow == row then return end
	self:CloseLevels(level.depth + 1)
	child = self:Level(level.depth + 1)
	child.parentRow = row
	row.opened = true
	self:StyleRow(row)
	self:Fill(child, row.item.submenu)
	child:ClearAllPoints()
	-- Its first row level with this row, its left edge just over this level's right.
	local inset = level.box:GetInset() + 2
	child:SetPoint("TOPLEFT", row, "TOPRIGHT", inset + LEVEL_GAP, inset)
	Motion.Show(child)
end

-- Hides the levels from `depth` down.
function ContextMenu:CloseLevels(depth)
	for index = depth, #self.levels do
		local level = self.levels[index]
		if level:IsShown() and level.parentRow then
			level.parentRow.opened = false
			self:StyleRow(level.parentRow)
		end
		level.parentRow = nil
		level:Hide()
	end
end

function ContextMenu:Pick(level, row)
	local item = row.item
	if not item or item.disabled or Inert(item) then return end
	if item.submenu then
		self:OpenSubmenu(level, row)
		return
	end
	if not item.keepOpen then self:Close() end
	if item.onClick then item.onClick(item, self) end
	if item.keepOpen and self.open then
		-- Ticks from checked functions follow the click.
		self:Fill(level, level.items)
		row.hover = true
		self:StyleRow(row)
	end
end

function ContextMenu:Close()
	if not self.open then return end
	self.open = false
	self:CloseLevels(1)
	self.frame:Hide()
end

function ContextMenu:IsOpen()
	return self.open == true
end

function ContextMenu:OnRelease()
	self:Close()
	for _, level in ipairs(self.levels) do level.box:Release() end
end

-- The context's one menu, made the first time a menu opens.
function Context:Menu()
	local menu = self.menu
	if not menu or menu.released then
		menu = ContextMenu:New(self, UIParent, {})
		self.menu = menu
	end
	return menu
end

-- Opens a menu (see the top of this file); returns it.
function Context:OpenMenu(items, opts)
	local menu = self:Menu()
	menu:Open(items, opts)
	return menu
end

function Context:CloseMenu()
	if self.menu then self.menu:Close() end
end

function Context:IsMenuOpen()
	return self.menu ~= nil and self.menu:IsOpen()
end

--[[
A right click on `target` (a widget or a frame) opens `items` at the
cursor: a list of items, or a function(target) that returns them (nil:
no menu). opts go to OpenMenu.
]]
function Context:AttachMenu(target, items, opts)
	local frame = target.GetFrame and target:GetFrame() or target
	frame:EnableMouse(true)
	frame:HookScript("OnMouseUp", function(_, mouseButton)
		if mouseButton ~= "RightButton" then return end
		local list = items
		if type(items) == "function" then list = items(target) end
		if list then self:OpenMenu(list, opts) end
	end)
end

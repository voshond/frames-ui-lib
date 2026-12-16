local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A card to choose: a content frame for a preview on top, a title row with
badges and a selection indicator, and an optional description under it.

	local card = UI:SelectionCard(parent, {
		title = "Square",
		description = "Small square frames for healers.",   -- optional, wraps
		badges = { "New", { text = "Popular", color = "accentMuted", textColor = "heading" } },
		width = 160,             -- optional; sized from outside it follows its frame
		contentHeight = 64,      -- the preview's height; 0 leaves the content out
		indicator = true,        -- false: no indicator
		padding = "md",          -- spacing token or number, inside the fill
		onClick = function(card, mouseButton) end,
	})
	UI:Text(card:GetContent(), { text = "preview" }):SetPoint("CENTER")
	card:SetSelected(true); card:SetEnabled(false)
	card:SetTitle(text); card:SetDescription(text); card:SetBadges(list)

The card is a Button's box: hover, pressed, selected and disabled take
theme.buttons[variant] ("default"), so a selected card has the selected
fill, the accent border and its glow. The indicator is a Badge-shaped
square at the title row's right end: dark while not chosen, the accent
with a tick while chosen, so a row of cards keeps its layout.

Ownership: the card never selects itself. A click calls onClick; its owner
(a ChoiceGroup, or the caller) calls SetSelected. The content frame is the
caller's: the card sizes and places it, dims it while disabled and never
looks inside. Preview widgets in it should not take the mouse, or they eat
the card's clicks; release them before the card.
]]
local Widget = FUI.Widget
local Button = FUI.Widgets.Button
local State = FUI.State

local SelectionCard = Widget:Extend("SelectionCard")

local WIDTH, CONTENT_HEIGHT = 160, 64
local TITLE_GAP, TEXT_GAP, BADGE_GAP = 6, 2, 4
local INDICATOR = 16
-- How visible a disabled card's preview and badges stay.
local DISABLED_ALPHA = 0.5

SelectionCard.GetVariant = Button.GetVariant

function SelectionCard:OnCreate(parent, opts)
	local frame = CreateFrame("Button", nil, parent)
	self.frame = frame
	frame:RegisterForClicks("LeftButtonUp")
	self.box = self.context:Box(frame, Button.BoxOptions(opts))
	self.wash = FUI.Highlight.Wash(self.box)
	self.content = CreateFrame("Frame", nil, frame)
	self.title = frame:CreateFontString(nil, "OVERLAY")
	self.title:SetWordWrap(false)
	self.title:SetJustifyH("LEFT")
	self.title:SetFont(self.context:Font("label"))
	self.title:SetText(opts.title or "")
	self.detail = self.context:Text(frame, { style = "description", wrap = true, justifyV = "TOP" })
	self.badges = {}
	if opts.indicator ~= false then
		self.indicator = self.context:Badge(frame, { height = INDICATOR })
		self.check = self.indicator:GetFrame():CreateTexture(nil, "OVERLAY")
		FUI.Pieces.SetIcon(self.check, "check")
		self.check:SetAllPoints()
	end
	State.Track(self, frame)
	frame:SetScript("OnClick", function(_, mouseButton)
		if self.state.disabled then return end
		if self.opts.onClick then self.opts.onClick(self, mouseButton) end
	end)
	Widget.AttachTooltip(frame, opts.tooltip, opts.tooltipText)
	if opts.disabled then frame:Disable() end
	self:FollowWidth()
	-- A font loaded for the first time measures its text a frame late.
	frame:HookScript("OnShow", function()
		if not self.released then self:Apply() end
	end)
end

-- A badge spec: a text, or { text, color, textColor }.
local function BadgeSpec(spec)
	if type(spec) == "table" then return spec end
	return { text = spec }
end

-- Shows one badge per entry of opts.badges, reusing the ones made before.
function SelectionCard:UpdateBadges()
	local list = self.opts.badges or {}
	for index, entry in ipairs(list) do
		local spec = BadgeSpec(entry)
		local badge = self.badges[index]
		if not badge then
			badge = self.context:Badge(self.frame, {})
			self.badges[index] = badge
		end
		badge:SetText(spec.text)
		badge:SetColor(spec.color, spec.textColor)
		badge:Show()
	end
	for index = #list + 1, #self.badges do self.badges[index]:Hide() end
end

function SelectionCard:OnApply(theme)
	local frame = self.frame
	local width = self:LayoutWidth(WIDTH)
	local pad = self.box:GetInset() + self.context:Spacing(self.opts.padding or "md")
	local inner = math.max(0, width - 2 * pad)
	self.title:SetFont(self.context:Font("label"))
	self:UpdateBadges()

	local y = pad
	local contentHeight = self.opts.contentHeight or CONTENT_HEIGHT
	self.content:ClearAllPoints()
	self.content:SetShown(contentHeight > 0)
	if contentHeight > 0 then
		self.content:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
		self.content:SetSize(inner, contentHeight)
		y = y + contentHeight + TITLE_GAP
	end

	-- The title row: the indicator at its right end, the badges left of it,
	-- the title in what is left, all centred on the row.
	local rowHeight = Widget.TextHeight(self.title)
	local badges = #(self.opts.badges or {})
	for index = 1, badges do rowHeight = math.max(rowHeight, self.badges[index]:GetHeight()) end
	if self.indicator then rowHeight = math.max(rowHeight, self.indicator:GetHeight()) end
	local middle = -(y + rowHeight / 2)
	local right = pad
	if self.indicator then
		self.indicator:ClearAllPoints()
		self.indicator:SetPoint("RIGHT", frame, "TOPRIGHT", -right, middle)
		right = right + self.indicator:GetWidth() + BADGE_GAP
	end
	for index = badges, 1, -1 do
		local badge = self.badges[index]
		badge:ClearAllPoints()
		badge:SetPoint("RIGHT", frame, "TOPRIGHT", -right, middle)
		right = right + badge:GetWidth() + BADGE_GAP
	end
	self.title:ClearAllPoints()
	self.title:SetPoint("LEFT", frame, "TOPLEFT", pad, middle)
	self.title:SetWidth(math.max(0, width - pad - right))
	y = y + rowHeight

	local description = self.opts.description
	self.detail:SetText(description)
	self.detail:SetShown(description ~= nil and description ~= "")
	if self.detail:IsShown() then
		self.detail:SetWidth(inner)
		self.detail:ClearAllPoints()
		self.detail:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -(y + TEXT_GAP))
		y = y + TEXT_GAP + Widget.TextHeight(self.detail:GetFrame())
	end

	local height = FUI.Pixel.Snap(frame, y + pad)
	frame:SetSize(width, math.max(self.opts.height or 0, height))
	FUI.Highlight.PlaceWash(self.wash, self.box)
	self:MeasureLater(Widget.Unmeasured(self.title))
end

function SelectionCard:ApplyState()
	Button.ApplyStyle(self, self.title)
	local disabled, selected = self.state.disabled, self.state.selected
	self.detail:SetColor(disabled and "textDisabled" or nil)
	self.content:SetAlpha(disabled and DISABLED_ALPHA or 1)
	for _, badge in ipairs(self.badges) do badge:GetFrame():SetAlpha(disabled and DISABLED_ALPHA or 1) end
	if self.indicator then
		local fill = (disabled and "surfaceDisabled") or (selected and "accent") or "background"
		self.indicator:SetColor(fill)
		self.check:SetShown(selected == true)
		self.check:SetVertexColor(self.context:ColorRGBA(disabled and "textDisabled" or "onAccent"))
	end
end

-- The frame the caller draws its preview in.
function SelectionCard:GetContent()
	return self.content
end

function SelectionCard:SetTitle(text)
	if text == self.opts.title then return end
	self.opts.title = text
	self.title:SetText(text or "")
	self:Apply()
end

function SelectionCard:GetTitle()
	return self.opts.title
end

-- nil or "" leaves the description out.
function SelectionCard:SetDescription(text)
	if text == self.opts.description then return end
	self.opts.description = text
	self:Apply()
end

-- A list of badge texts or { text, color, textColor }; nil: none.
function SelectionCard:SetBadges(badges)
	self.opts.badges = badges
	self:Apply()
end

function SelectionCard:OnRelease()
	self.box:Release()
	self.detail:Release()
	for _, badge in ipairs(self.badges) do badge:Release() end
	if self.indicator then self.indicator:Release() end
	self.opts.onClick = nil
end

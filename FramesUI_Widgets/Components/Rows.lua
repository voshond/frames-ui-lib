local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Ready-made row types for a VirtualList, in a NavList's look: a header
that folds what is under it, and an item. Mix them with row types of the
caller's own.

	local list = UI:VirtualList(parent, {
		rowTypes = {
			zone = UI:NavHeaderRow({ height = 28 }),
			quest = UI:NavItemRow({ height = 20, check = true,
				onCheck = function(list, item, checked) end }),
			objective = { height = 16, create = ..., bind = ... },   -- the caller's own
		},
		items = {
			{ type = "zone", text = "Redridge Mountains", badge = "15-25", badgeColor = { 1, 0.82, 0, 1 } },
			{ type = "quest", text = "Blackrock Menace", badge = "21", checked = true, depth = 1 },
		},
	})

NavHeaderRow: the title on the left (theme.nav.header: its text colour and
drop shadow), an optional Badge pill on the right (item.badge, its fill
item.badgeColor and text item.badgeTextColor: tokens or { r, g, b, a }),
and the collapse chevron at the right edge; the row stands on a rail with
the header's halo rising from it, brightest on the left (opts.haloSide or
item.haloSide: "center" or "right" moves it). A click folds the items under it (the
VirtualList's header rule) and the chevron turns: down while folded, up
while open, turning half round on the way where motion is on.
collapsible = false leaves the chevron out (a header that only groups).

NavItemRow: item.text (theme.nav.normal's colour, or item.color), indented
by item.depth steps of 12, an optional Badge on the right as on headers,
and with check = true a compact Checkbox on the left while item.checked is not
nil. A click on the mark sets item.checked and calls
onCheck(list, item, checked); it doesn't choose the row.

opts.height: the rows' height (28 and 20), or a function(item, list) as
for any row type. The list's hover wash, chosen fill and bar draw as on
every row; headers have no wash.
]]
local Motion = FUI.Motion
local Pieces = FUI.Pieces

local PADDING, INDENT, CHEVRON, GAP = 8, 12, 14, 6
local HEADER_HEIGHT, ITEM_HEIGHT = 28, 20

local Rows = {}
FUI.Rows = Rows

-- A row's badge, made the first time an item has one.
local function Badge(row, list)
	if not row.badge then
		row.badge = list.context:Badge(row, {})
	end
	return row.badge
end

--[[
Shows item.badge (or hides the pill) and anchors the text's right end
before it, or before `right` (a region) without one. Anchors only when
the badge came or went.
]]
local function BindBadge(row, item, list, right, rightPoint, rightGap)
	local shown = item.badge ~= nil
	if shown then
		local badge = Badge(row, list)
		badge:SetText(tostring(item.badge))
		badge:SetColor(item.badgeColor, item.badgeTextColor)
		badge:Show()
	elseif row.badge then
		row.badge:Hide()
	end
	if row.hasBadge ~= shown then
		row.hasBadge = shown
		local badge = row.badge
		if badge then
			badge:ClearAllPoints()
			badge:SetPoint("RIGHT", right, rightPoint, -rightGap, 0)
		end
		row.text:SetPoint("RIGHT", shown and badge:GetFrame() or right, shown and "LEFT" or rightPoint,
			-(shown and GAP or rightGap), 0)
	end
end

-- The chevron for a folded or open header.
local function ChevronSymbol(collapsed)
	return collapsed and "keyboard_arrow_down" or "keyboard_arrow_up"
end

function Rows.NavHeader(context, opts)
	opts = opts or {}
	local collapsible = opts.collapsible ~= false
	return {
		height = opts.height or HEADER_HEIGHT, header = true, highlight = false,
		create = function(row, list)
			row.text = row:CreateFontString(nil, "OVERLAY")
			row.text:SetJustifyH("LEFT")
			row.text:SetWordWrap(false)
			row.text:SetPoint("LEFT", row, "LEFT", PADDING, 0)
			-- The header's rail: its line (a cell's fourth texel) on the row's last texel.
			local _, texel = Pieces.Metrics(row, context.theme.border.size)
			row.rail = context:Rail(row, {
				axis = "h", from = { row, "BOTTOMLEFT", 0, 4 * texel }, to = { row, "BOTTOMRIGHT", 0, 4 * texel }, ends = "none",
			})
			-- Light rising from the rail.
			row.bloom = row:CreateTexture(nil, "ARTWORK")
			Pieces.SetBloom(row.bloom)
			row.bloom:SetAllPoints()
			row.chevron = row:CreateTexture(nil, "ARTWORK")
			row.chevron:SetSize(CHEVRON, CHEVRON)
			row.chevron:SetPoint("RIGHT", row, "RIGHT", -PADDING / 2, 0)
			row.chevron:SetShown(collapsible)
			-- The turn's channel, defined at rest.
			row.turn = function(values) row.chevron:SetRotation(values.angle) end
			Motion.Values(context, row.chevron, "turn", { angle = 0 }, row.turn, { instant = true })
		end,
		bind = function(row, item, list)
			local styles = context.theme.nav.header
			row.text:SetFont(context:Font("h3"))
			row.text:SetTextColor(context:ColorRGBA(item.color or styles.text))
			row.text:SetShadowColor(context:ColorRGBA(styles.shadow))
			row.text:SetShadowOffset(1, -1)
			row.text:SetText(item.text or item.name or "")
			row.rail:SetColor(styles.rail)
			Pieces.SetHeaderBloomSide(row.bloom, item.haloSide or opts.haloSide)
			row.bloom:SetVertexColor(context:ColorRGBA(styles.halo))
			if collapsible then
				BindBadge(row, item, list, row.chevron, "LEFT", GAP)
				Pieces.SetSymbol(row.chevron, ChevronSymbol(item.collapsed), "plain")
				row.chevron:SetVertexColor(context:ColorRGBA(context.theme.nav.toggle.normal))
			else
				BindBadge(row, item, list, row, "RIGHT", PADDING)
			end
		end,
		-- The list folded or opened it: the chevron turns half round into place.
		toggle = function(row, item, list, collapsed)
			if not collapsible then return end
			Pieces.SetSymbol(row.chevron, ChevronSymbol(collapsed), "plain")
			Motion.Values(context, row.chevron, "turn", { angle = math.pi }, row.turn, { instant = true })
			Motion.Values(context, row.chevron, "turn", { angle = 0 }, row.turn)
		end,
	}
end

function Rows.NavItem(context, opts)
	opts = opts or {}
	return {
		height = opts.height or ITEM_HEIGHT,
		create = function(row, list)
			row.text = row:CreateFontString(nil, "OVERLAY")
			row.text:SetJustifyH("LEFT")
			row.text:SetWordWrap(false)
			if opts.check then
				row.mark = context:Checkbox(row, {
					compact = true,
					onChange = function(_, checked)
						local item = row.item
						if not item then return end
						item.checked = checked
						if opts.onCheck then opts.onCheck(list, item, checked) end
					end,
				})
			end
		end,
		bind = function(row, item, list)
			local left = PADDING + (item.depth or 0) * INDENT
			local mark = row.mark
			local checkable = mark ~= nil and item.checked ~= nil
			if mark then
				mark:SetShown(checkable)
				if checkable then
					mark:SetChecked(item.checked, true)
					if row.markLeft ~= left then
						row.markLeft = left
						mark:ClearAllPoints()
						mark:SetPoint("LEFT", row, "LEFT", left, 0)
					end
					left = left + mark:GetWidth() + GAP / 2
				end
			end
			if row.textLeft ~= left then
				row.textLeft = left
				row.text:SetPoint("LEFT", row, "LEFT", left, 0)
			end
			row.text:SetFont(context:Font("body"))
			row.text:SetTextColor(context:ColorRGBA(item.color or context.theme.nav.normal.text))
			row.text:SetText(item.text or item.name or "")
			BindBadge(row, item, list, row, "RIGHT", PADDING)
		end,
	}
end

function FUI.Context:NavHeaderRow(opts)
	return Rows.NavHeader(self, opts)
end

function FUI.Context:NavItemRow(opts)
	return Rows.NavItem(self, opts)
end

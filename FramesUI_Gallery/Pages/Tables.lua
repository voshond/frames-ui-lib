local _, ns = ...

local function Money(copper)
	return ("%dg %02ds %02dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

ns.Gallery:AddPage("tables", "Tables", function(UI, page)
	local auctions = {}
	local items = { "Linen Cloth", "Wool Cloth", "Silk Cloth", "Mageweave Cloth" }
	for i = 1, 200 do
		local kind = (i - 1) % #items + 1
		auctions[i] = { id = i, icon = 132889 + kind, item = items[kind], quantity = i % 20 + 1, price = i * 713 }
	end
	local market = UI:Table(page, {
		width = 576, height = 496, rows = auctions, bordered = true, search = true,
		selection = "multiple", stripes = true, footer = function(count) return "  " .. count .. " auctions" end,
		columns = {
			{ id = "icon", label = "", type = "icon", fixed = true, width = 40, searchable = false },
			{ id = "item", label = "Item" },
			{ id = "quantity", label = "Stack", type = "number", width = 100 },
			{ id = "price", label = "Unit price", type = "money", format = Money, width = 150 },
		},
	})
	market:SetPoint("TOPLEFT", 18, -16)
	-- Keep the last auction fully visible at each theme's control height.
	ns.Gallery.Themed(function()
		market:SetHeight(market:GetHeight() - market.list:GetHeight() + 15 * market.rowHeight)
	end)
	local roster = UI:Table(page, {
		width = 470, height = 136, density = "comfortable", selection = "single",
		columns = {
			{ id = "name", label = "Character" },
			{ id = "level", label = "Level", type = "number", width = 88 },
			{ id = "role", label = "Role", type = "category", width = 124,
				create = function(cell)
					local badge = UI:Badge(cell, { color = "accentMuted", textColor = "heading" })
					badge:SetPoint("LEFT", 6, 0)
					return badge
				end,
				bind = function(cell, role) cell.widget:SetText(role) end },
			{ id = "online", label = "Online", type = "boolean", width = 92,
				format = function(v) return v and "Yes" or "No" end },
		},
		rows = {
			{ id = 1, name = "Elowen", level = 60, role = "Healer", online = true },
			{ id = 2, name = "Bram", level = 58, role = "Tank", online = true },
			{ id = 3, name = "Thistle", level = 51, role = "Damage", online = false },
			{ id = 4, name = "Rowan", level = 60, role = "Damage", online = true },
			{ id = 5, name = "Mira", level = 54, role = "Healer", online = false },
		},
	})
	ns.Gallery.market, ns.Gallery.roster = market, roster
	roster:SetPoint("TOPLEFT", 614, -52)
	roster:Sort("level", "desc")
	roster:SetFilter("online", true)
	roster:Select(1)
	local elapsed = 0
	page:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < 1 then return end
		elapsed = 0
		local p = market.prefs
		if p.search == "" and not next(p.filters) and #p.sort == 0 then
			auctions[1].price = auctions[1].price + 1
			market:RefreshRow(1)
		end
	end)
end)

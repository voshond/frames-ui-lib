local Helpers = require("helpers")

--[[
A texture has one alpha in the client: SetVertexColor's alpha and SetAlpha
write the same value, the last call wins (FUL-49 lab, Forever 1.60.1.71542).
tests/helpers.lua makes the mock follow it. Each texture here must keep the
alpha it is meant to draw with.
]]
local function State(region) return region.__state end

local function Setup()
	local FUI = Helpers.LoadLibrary()
	local UI = FUI:New("Alpha")
	UI.theme.colors.halfRed = { 1, 0, 0, 0.6 }
	return FUI, UI
end

describe("One alpha per texture #alpha", function()
	it("keeps the Table's row line, stripe and column line alphas", function()
		local _, UI = Setup()
		local t = UI:Table(UIParent, {
			rowLines = true, stripes = true,
			columns = { { id = "name", min = 80, max = 250 } },
			rows = { { id = 1, name = "Bee" }, { id = 2, name = "Ant" } },
		})
		local row = t.list:GetRow(t.keys[2])
		assert.equals(0.35, row.line:GetAlpha())
		assert.equals(0.045, row.stripe:GetAlpha())
		assert.is_true(row.stripe:IsShown())
		local rail = t.headers.name.rail
		assert.equals(0.35, rail.line:GetAlpha())
		UI:SetTheme({ preset = "gold" })
		assert.equals(0.35, row.line:GetAlpha())
		assert.equals(0.045, row.stripe:GetAlpha())
		assert.equals(0.35, rail.line:GetAlpha())
	end)

	it("keeps the Diamond core at the colour's alpha", function()
		local _, UI = Setup()
		local mark = UI:Diamond(UIParent, { size = 10, color = "halfRed" })
		assert.same({ 1, 0, 0, 0.6 }, State(mark.body).vertexColor)
		assert.equals(0.6, mark.body:GetAlpha())
		assert.equals(0.6, mark.core:GetAlpha())
		mark:SetColor("accent")
		assert.equals(UI.theme.colors.accent[4] or 1, mark.core:GetAlpha())
	end)

	it("dims the ColorSwatch fill when disabled and keeps the colour's own alpha", function()
		local _, UI = Setup()
		local swatch = UI:ColorSwatch(UIParent, { label = "Tint", color = { 1, 0, 0, 0.6 } })
		assert.equals(1, swatch.fill:GetAlpha())
		assert.equals(0.6, State(swatch.fill).colorTexture[4])
		swatch:SetEnabled(false)
		assert.equals(0.35, swatch.fill:GetAlpha())
		assert.equals(0.6, State(swatch.fill).colorTexture[4])
		swatch:SetEnabled(true)
		assert.equals(1, swatch.fill:GetAlpha())
	end)

	it("folds an Icon's colour alpha and the disabled dim into one alpha", function()
		local _, UI = Setup()
		for _, compact in ipairs({ false, true }) do
			local icon = UI:Icon(UIParent, { size = 36, color = "halfRed", compact = compact })
			assert.equals(0.6, icon.texture:GetAlpha())
			icon:SetEnabled(false)
			assert.is_true(math.abs(0.3 - icon.texture:GetAlpha()) < 1e-6)
			assert.same({ 1, 0, 0 }, { State(icon.texture).vertexColor[1], State(icon.texture).vertexColor[2], State(icon.texture).vertexColor[3] })
			icon:SetEnabled(true)
			assert.equals(0.6, icon.texture:GetAlpha())
		end
	end)
end)

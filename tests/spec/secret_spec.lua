local Helpers = require("helpers")

describe("Secret values and combat lockdown #secret", function()
	local function Setup()
		local FUI = Helpers.LoadLibrary()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(200, 100)
		return FUI, frame
	end

	it("makes secrets the client accepts and refuses arithmetic on", function()
		local _, frame = Setup()
		local r, g, b, a = Helpers.SecretColor(1, 0.5, 0, 0.25)
		for _, value in ipairs({ r, g, b, a }) do assert.is_true(issecretvalue(value)) end
		assert.has_error(function() return a * 2 end)
		assert.has_error(function() return a < 1 end)

		local texture = frame:CreateTexture()
		assert.has_no_error(function() texture:SetVertexColor(r, g, b, a) end)
		assert.is_true(Helpers.IsSecret(select(4, texture:GetVertexColor())))
	end)

	it("gives a frame a secret size and a secret scale", function()
		local _, frame = Setup()
		Helpers.SetSecretSize(frame, 120, 40)
		assert.is_true(issecretvalue(frame:GetWidth()))
		assert.is_true(issecretvalue(frame:GetHeight()))

		local child = CreateFrame("Frame", nil, frame)
		Helpers.SetSecretScale(frame, 0.8)
		assert.is_true(issecretvalue(frame:GetScale()))
		assert.has_error(function() child:GetEffectiveScale() end)
	end)

	it("toggles combat lockdown with its events", function()
		local _, frame = Setup()
		local seen = {}
		frame:RegisterEvent("PLAYER_REGEN_DISABLED")
		frame:RegisterEvent("PLAYER_REGEN_ENABLED")
		frame:SetScript("OnEvent", function(_, event) seen[#seen + 1] = event .. ":" .. tostring(InCombatLockdown()) end)

		assert.is_false(InCombatLockdown())
		Helpers.SetCombat(true)
		assert.is_true(InCombatLockdown())
		Helpers.SetCombat(false)
		assert.is_false(InCombatLockdown())
		assert.same({ "PLAYER_REGEN_DISABLED:true", "PLAYER_REGEN_ENABLED:false" }, seen)
	end)

	it("reports the protected calls lockdown drops and leaves combat after", function()
		local _, frame = Setup()
		local button = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
		local level = button:GetFrameLevel()
		local blocked = Helpers.InCombat(function()
			button:SetFrameLevel(level + 5)
			frame:SetFrameLevel(level + 5)
		end)
		assert.is_false(InCombatLockdown())
		assert.equals(1, #blocked)
		assert.is_not_nil(blocked[1].call:find("SetFrameLevel", 1, true))
		assert.equals(level, button:GetFrameLevel())
		assert.equals(level + 5, frame:GetFrameLevel())

		assert.has_error(function() Helpers.InCombat(function() error("boom") end) end)
		assert.is_false(InCombatLockdown())
	end)
end)

describe("Context refresh in combat #secret", function()
	it("defers RefreshAll, SetTheme and screen changes, then flushes once", function()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local applied = 0
		UI:Register({ Apply = function() applied = applied + 1 end })
		local reported = {}
		FUI.OnDeferred = function(context, reason) reported[#reported + 1] = { context, reason } end
		local before = FUI.deferred

		Helpers.SetCombat(true)
		UI:RefreshAll()
		UI:SetTheme({ preset = "gold" })
		Helpers.Mock.FireEvent("UI_SCALE_CHANGED")
		assert.equals(0, applied)
		assert.equals(3, FUI.deferred - before)
		assert.same({ { UI, "refresh" }, { UI, "theme" }, { UI, "screen" } }, reported)

		Helpers.SetCombat(false)
		assert.equals(1, applied)
		Helpers.Mock.FireEvent("PLAYER_REGEN_ENABLED")
		assert.equals(1, applied)
		UI:RefreshAll()
		assert.equals(2, applied)
		FUI.OnDeferred = nil
	end)

	it("applies no box and calls no protected method in lockdown", function()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local button = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
		button:SetSize(120, 40)
		local box = UI:Box(button, { instant = true })
		local apply, applies = box.Apply, 0
		box.Apply = function(...) applies = applies + 1; return apply(...) end
		local blocked = Helpers.InCombat(function()
			UI:SetTheme({ preset = "bagsmith" })
			Helpers.Mock.FireEvent("DISPLAY_SIZE_CHANGED")
		end)
		assert.equals(0, #blocked)
		assert.equals(1, applies)
	end)
end)

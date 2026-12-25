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

describe("A caller's overlay on a protected host #secret", function()
	local function Setup()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local button = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
		button:SetSize(120, 40)
		local overlay = CreateFrame("Frame", nil, button)
		overlay:SetAllPoints()
		overlay:SetFrameLevel(button:GetFrameLevel() + 10)
		return FUI, UI, button, overlay
	end

	-- Builds and restyles a box and a rail on `button` in lockdown.
	local function Drive(UI, button, overlay)
		local box, rail
		local blocked = Helpers.InCombat(function()
			box = UI:Box(button, { overlay = overlay, shadow = "inner", inset = true, instant = true, hoverHalo = {} })
			box:SetGlow(true, "accent")
			box:SetLight(true, "accent")
			box:SetHoverHalo(true)
			box:SetColors("accent", "danger")
			box:Apply()
			rail = UI:Rail(button, {
				axis = "h", ends = "tee", instant = true, overlay = overlay,
				from = { button, "TOPLEFT", 0, -20 }, to = { button, "TOPRIGHT", 0, -20 },
			})
			rail:SetGlow(true, "accent")
			rail:Apply()
		end)
		return box, rail, blocked
	end

	for _, case in ipairs({ { "a frame", true }, { "false", false } }) do
		it("makes and re-levels no frame with overlay = " .. case[1], function()
			local _, UI, button, own = Setup()
			local overlay = case[2] and own or false
			local box, rail, blocked
			local made, levels = Helpers.CountFrameCalls(function()
				box, rail, blocked = Drive(UI, button, overlay)
			end)
			assert.equals(0, made)
			assert.equals(0, levels)
			assert.equals(0, #blocked)
			local top = overlay or button
			for _, texture in ipairs({ box.corners.tl, box.edges.top, select(2, next(box.glows)), rail.textures.fromPiece }) do
				assert.equals(top, texture:GetParent())
			end
			assert.equals(overlay and "BORDER" or "OVERLAY", box.corners.tl.__state.layer)
			assert.equals(button, box.fill:GetParent())
		end)
	end

	it("still makes its own overlay frame without the option", function()
		local _, UI, button, own = Setup()
		local made = Helpers.CountFrameCalls(function()
			local box = UI:Box(button, {})
			assert.is_true(box.corners.tl:GetParent() ~= button)
		end)
		assert.equals(1, made)
		assert.same({ 0, 1 }, { Helpers.CountFrameCalls(function() own:SetFrameLevel(5) end) })
	end)
end)

describe("Raw colours #secret", function()
	local function Setup()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(120, 40)
		local box = UI:Box(frame, { instant = true, overlay = false })
		box:SetGlow(true, "accent")
		return FUI, UI, box
	end

	-- Counts SetVertexColor on `textures` without the mock's own call log.
	-- SetAlpha is stubbed too: its call log is the mock's garbage, not the library's.
	local function CountTints(textures, run)
		local count = 0
		local function Tint() count = count + 1 end
		local function Noop() end
		for _, texture in pairs(textures) do
			rawset(texture, "SetVertexColor", Tint)
			rawset(texture, "SetAlpha", Noop)
		end
		run()
		for _, texture in pairs(textures) do
			rawset(texture, "SetVertexColor", nil)
			rawset(texture, "SetAlpha", nil)
		end
		return count
	end

	it("takes a secret glow colour in lockdown: only tints, no garbage, no token or Motion", function()
		local FUI, UI, box = Setup()
		local r, g, b, a = Helpers.SecretColor(1, 0.2, 0, 1)
		local color, motion = UI.Color, FUI.Motion.Color
		local function Refused() error("raw setter used a token or Motion") end
		local tints, garbage
		local blocked = Helpers.InCombat(function()
			UI.Color, FUI.Motion.Color = Refused, Refused
			box:SetGlowColor(r, g, b, a)
			tints = CountTints(box.glows, function()
				garbage = Helpers.Allocated(function() box:SetGlowColor(r, g, b, a) end)
			end)
			UI.Color, FUI.Motion.Color = color, motion
		end)
		assert.equals(0, #blocked)
		assert.is_true(tints > 0 and tints <= Helpers.STEP_CALLS, tints .. " tints")
		assert.is_true(garbage <= Helpers.STEP_BYTES, garbage .. " B")
		-- One alpha per texture: the opacity, set after the secret colour, replaces its alpha.
		for _, glow in pairs(box.glows) do
			assert.is_true(Helpers.IsSecret(glow.__state.vertexColor[1]))
			assert.equals(UI.theme.glow.opacity, Helpers.GlowAlpha(glow))
		end
	end)

	it("takes secret line and fill colours and keeps them over a theme change", function()
		local _, UI, box = Setup()
		Helpers.InCombat(function()
			box:SetBorderColorRGBA(Helpers.SecretColor(1, 0, 0, 1))
			box:SetFillColorRGBA(Helpers.SecretColor(0, 0, 0, 0.8))
			UI:SetTheme({ preset = "gold" })
		end)
		assert.is_true(Helpers.IsSecret(box.corners.tl.__state.vertexColor[1]))
		assert.is_true(Helpers.IsSecret(box.edges.top.__state.vertexColor[4]))
		assert.is_true(Helpers.IsSecret(box.fill.__state.vertexColor[4]))
		assert.is_false(Helpers.IsSecret(select(2, next(box.glows)).__state.vertexColor[4]))

		box:SetColors("panel", "border")
		assert.same(UI.theme.colors.border, box.corners.tl.__state.vertexColor)
		assert.same(UI.theme.colors.panel, box.fill.__state.vertexColor)
	end)

	it("keeps a raw glow colour on the mixed glow and over Apply until SetGlow", function()
		local _, UI, box = Setup()
		box:SetGlowMix(true, "accent", 0.5, 1)
		box:SetGlowColor(Helpers.SecretColor(0, 1, 0, 1))
		box:Apply()
		for _, list in ipairs({ box.glows, box.innerGlow.glows }) do
			for _, glow in pairs(list) do assert.is_true(Helpers.IsSecret(glow.__state.vertexColor[2])) end
		end
		for _, glow in pairs(box.innerGlow.glows) do assert.equals(0.5, glow.__state.alpha) end
		box:SetGlow(true, "accent")
		for _, glow in pairs(box.glows) do assert.same(UI.theme.colors.accent[1], glow.__state.vertexColor[1]) end
	end)
end)

describe("Known pixel metrics #secret", function()
	local GETTERS = { "GetEffectiveScale", "GetScale", "GetWidth", "GetHeight", "GetSize", "GetRect" }

	-- Scale and size reads on `regions` while `run` runs.
	local function CountReads(regions, run)
		local count = 0
		for _, region in ipairs(regions) do
			for _, name in ipairs(GETTERS) do
				local original = region[name]
				rawset(region, name, function(...)
					count = count + 1
					return original(...)
				end)
			end
		end
		local ok, err = pcall(run)
		for _, region in ipairs(regions) do
			for _, name in ipairs(GETTERS) do rawset(region, name, nil) end
		end
		assert(ok, err)
		return count
	end

	local function Setup()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local parent = CreateFrame("Frame", nil, UIParent)
		local host = CreateFrame("Frame", nil, parent)
		host:SetSize(120, 40)
		local size, texel = UI:BorderSize(host, nil, 1)
		return FUI, UI, parent, host, size, texel
	end

	it("applies with no scale or size read when the caller passes metrics", function()
		local _, UI, parent, host, size, texel = Setup()
		assert.same({ UI:BorderSize(host) }, { size, texel })
		local box
		local reads = CountReads({ host, parent }, function()
			box = UI:Box(host, { instant = true, metrics = { size = size, texel = texel, width = 120, height = 40 } })
			box:SetLight(true, "accent")
			box:SetGlow(true, "accent")
			box:Apply()
			box:SetMetrics(size, texel, 140, 40)
		end)
		assert.equals(0, reads)
		assert.same({ size, texel }, { box:GetMetrics() })
		assert.equals(box.metrics.texel * UI.theme.border.inset, box:GetInset())
	end)

	it("restyles a host with a secret scale and size in lockdown", function()
		local _, UI, parent, host, size, texel = Setup()
		local box = UI:Box(host, { instant = true, overlay = false, metrics = { size = size, texel = texel, width = 120, height = 40 } })
		box:SetLight(true, "accent")
		Helpers.SetSecretScale(parent, 1)
		Helpers.SetSecretSize(host, 120, 40)
		assert.has_error(function() UI:BorderSize(host) end)
		local blocked = Helpers.InCombat(function()
			box:SetGlow(true, "accent")
			box:Apply()
		end)
		assert.equals(0, #blocked)
	end)

	it("reads the scale again on every Apply without metrics", function()
		local _, UI, _, host = Setup()
		local box = UI:Box(host, { instant = true })
		assert.equals(1, CountReads({ host }, function() box:Apply() end))
		assert.equals(1, CountReads({ host }, function() box:Apply() end))
	end)
end)

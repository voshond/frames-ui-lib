local Helpers = require("helpers")

describe("Gallery addon #gallery", function()
	it("opens with /fui and builds every page", function()
		local ns = Helpers.LoadGallery()
		assert.equals("/fui", SLASH_FRAMESUIGALLERY1)
		SlashCmdList.FRAMESUIGALLERY("")
		local gallery = ns.Gallery
		assert.is_true(gallery.window:IsShown())
		assert.equals("pieces", gallery.current)
		for _, key in ipairs(gallery.order) do
			assert.has_no_error(function() SlashCmdList.FRAMESUIGALLERY(key) end, key)
			assert.equals(key, gallery.current)
			assert.equals(key, gallery.tabs:GetValue())
		end
		SlashCmdList.FRAMESUIGALLERY(gallery.order[#gallery.order])
		assert.is_false(gallery.window:IsShown())
	end)

	it("updates the custom glow from both sliders", function()
		local ns = Helpers.LoadGallery()
		ns.Gallery:Show("glow")
		local inner, outer = unpack(ns.Gallery.glowSliders)
		assert.has_no_error(function()
			inner:Change(0.75)
			outer:Change(0.25)
		end)
		assert.equals(0.75, inner:GetValue())
		assert.equals(0.25, outer:GetValue())
	end)

	it("runs the protected-frame lab probes in combat with a secret colour", function()
		local ns = Helpers.LoadGallery()
		ns.Gallery:Show("lab")
		local lab = ns.Gallery.lab
		local function Answers()
			local answers = {}
			for _, result in ipairs(lab.results) do answers[result.question] = result.answer end
			return answers
		end
		assert.is_true(lab.button:IsProtected())
		assert.is_false(ns.Gallery.window:GetFrame():IsProtected())

		lab.Run()
		assert.equals("allowed", Answers()["SetFrameLevel, the protected button (control)"])

		Helpers.Mock.inCombat = true
		local Secret = Helpers.Mock.Secret
		_G.UnitHealthPercent = function() return CreateColor(Secret(0.2), Secret(0.6), Secret(1), Secret(0.5)) end
		lab.Run()
		local answers = Answers()
		assert.equals("true", answers.InCombatLockdown)
		assert.is_not_nil(answers["SetFrameLevel, the protected button (control)"]:find("^blocked"))
		assert.equals("accepted", answers["SetVertexColor takes a secret curve result"])
		assert.equals("secret", answers["GetVertexColor alpha after it"])
		assert.is_not_nil(answers["SetAlpha on a secret vertex alpha"]:find("^accepted"))
		local saved = FramesUIGalleryResults.lab
		assert.equals(#lab.results, #saved.lines)
		assert.equals("SetVertexColor takes a secret curve result: accepted", saved.lines[6])
		assert.is_not_nil(saved.build:find("^%d+%.%d+%.%d+%.%d+$"))
		assert.equals(ns.Gallery.ResultsText(saved), lab.box:GetText())

		-- Read-only: typing puts the results back; Copy selects them.
		lab.box.edit:SetText("typed")
		lab.box:OnTextChanged("typed", true)
		assert.equals(ns.Gallery.ResultsText(saved), lab.box:GetText())
		-- The mock keeps no keyboard focus: record the two calls instead.
		local calls = {}
		for _, name in ipairs({ "SetFocus", "HighlightText" }) do
			rawset(lab.box.edit, name, function() calls[#calls + 1] = name end)
		end
		lab.box.copy:GetFrame():Click()
		assert.same({ "SetFocus", "HighlightText" }, calls)
		Helpers.Mock.inCombat = false
	end)

	it("switches every page between the grey, gold and bagsmith themes", function()
		local ns = Helpers.LoadGallery()
		for _, key in ipairs(ns.Gallery.order) do ns.Gallery:Show(key) end
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "gold" }) end)
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "bagsmith" }) end)
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "grey" }) end)
	end)
end)

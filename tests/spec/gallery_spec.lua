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
			assert.equals(key, gallery.nav:GetValue())
		end
		SlashCmdList.FRAMESUIGALLERY(gallery.order[#gallery.order])
		assert.is_false(gallery.window:IsShown())
	end)

	it("starts in Bagsmith and opens pages through the left navigation", function()
		local ns = Helpers.LoadGallery()
		local gallery = ns.Gallery
		gallery:Show("pieces")
		assert.same(LibStub("FramesUI-1.0"):New("Expected", { preset = "bagsmith" }).theme.colors, ns.UI.theme.colors)
		gallery.themeButton.frame:RunScript("OnClick", "LeftButton")
		assert.equals("Theme: grey", gallery.themeButton.text:GetText())
		local nav = gallery.nav
		local pane = gallery.layout:GetPane("nav")
		assert.equals("nav", gallery.layout.panes[1].spec.key)
		assert.equals(pane:GetHeight(), nav:GetHeight())
		assert.equals(pane:GetWidth(), nav:GetWidth())
		assert.is_true(nav.opts.items[1].header)
		local listed = {}
		for _, item in ipairs(nav.opts.items) do
			if not item.header then listed[item.id] = item end
		end
		for _, key in ipairs(gallery.order) do assert.is_not_nil(listed[key]) end
		nav:Pick(listed.settings)
		assert.equals("Frames/Player", gallery.settingsNav:GetValue())
		assert.equals(nav, gallery.nav)
		nav:Pick(listed.tables)
		assert.equals("tables", gallery.current)
		assert.equals(gallery.layout:GetPane("page"), gallery.pages.tables.area:GetFrame():GetParent())
		assert.equals(gallery.pages.tables.area:GetContent(), gallery.pages.tables.frame:GetParent())
	end)

	it("scrolls a page taller than the window, and no other", function()
		local ns = Helpers.LoadGallery()
		local gallery = ns.Gallery
		gallery:Show("symbols")
		assert.is_true(gallery.pages.symbols.area:GetRange() > 0)
		gallery:Show("fields")
		assert.equals(0, gallery.pages.fields.area:GetRange())
		assert.is_false(gallery.pages.symbols.area:GetFrame():IsShown())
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
		local before = Answers()
		assert.equals("allowed", before["SetFrameLevel, the protected button (control)"])
		assert.equals("0.500", before["GetAlpha on a plain texture after SetAlpha(0.5)"])
		assert.equals("1.000", before["GetAlpha on plain swatch B, colour alpha 0.5 then SetAlpha(1)"])
		assert.equals("0.500", before["GetAlpha on plain swatch D, colour alpha 0.5 alone"])
		assert.equals("1.000", before["G1 glow GetAlpha (opacity 1.0), accent token"])
		assert.equals("0.500", before["G2 glow GetAlpha (opacity 0.5), accent token"])

		Helpers.Mock.inCombat = true
		local Secret = Helpers.Mock.Secret
		_G.UnitHealthPercent = function() return CreateColor(Secret(0.2), Secret(0.6), Secret(1), Secret(0.5)) end
		lab.Run()
		local answers = Answers()
		assert.equals("true", answers.InCombatLockdown)
		assert.is_not_nil(answers["SetFrameLevel, the protected button (control)"]:find("^blocked"))
		assert.equals("accepted", answers["SetVertexColor takes a secret curve result"])
		assert.equals("secret", answers["GetVertexColor alpha after it"])
		assert.is_not_nil(answers["SetAlpha(1) on a secret vertex alpha"]:find("^accepted"))
		-- A secret glow colour leaves the glow textures' opacity as it was.
		assert.equals("accepted", answers["G1 SetGlowColor takes it"])
		assert.equals("accepted", answers["G2 SetGlowColor takes it"])
		assert.equals("1.000", answers["G1 glow GetAlpha (opacity 1.0), after SetGlowColor"])
		assert.equals("0.500", answers["G2 glow GetAlpha (opacity 0.5), after SetGlowColor"])
		local saved = FramesUIGalleryResults.lab
		assert.equals(#lab.results, #saved.lines)
		local index
		for i, result in ipairs(lab.results) do
			if result.question == "SetVertexColor takes a secret curve result" then index = i end
		end
		assert.equals("SetVertexColor takes a secret curve result: accepted", saved.lines[index])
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

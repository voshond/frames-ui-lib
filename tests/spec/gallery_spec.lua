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
		assert.equals(gallery.layout:GetPane("page"), gallery.pages.tables.frame:GetParent())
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

	it("switches every page between the grey, gold and bagsmith themes", function()
		local ns = Helpers.LoadGallery()
		for _, key in ipairs(ns.Gallery.order) do ns.Gallery:Show(key) end
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "gold" }) end)
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "bagsmith" }) end)
		assert.has_no_error(function() ns.UI:SetTheme({ preset = "grey" }) end)
	end)
end)

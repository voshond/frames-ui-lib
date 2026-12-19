local Helpers = require("helpers")
local Mock, Loader = Helpers.Mock, Helpers.Loader

local function ManifestFiles()
	local files = {}
	for line in io.lines("FramesUI/files.txt") do
		if line ~= "" and not line:match("^#") then files[#files + 1] = line end
	end
	return files
end

local function XmlFiles()
	local files = {}
	for file in Helpers.ReadFile("FramesUI/lib.xml"):gmatch('<Script file="([^"]+)"') do
		files[#files + 1] = (file:gsub("\\", "/"))
	end
	return files
end

describe("FramesUI-1.0 library #library", function()
	it("lists the same files in lib.xml and files.txt, and every one exists", function()
		assert.same(ManifestFiles(), XmlFiles())
		for _, file in ipairs(ManifestFiles()) do
			assert.is_not_nil(io.open("FramesUI/" .. file), file)
		end
	end)

	it("adds no global but LibStub", function()
		Mock.Install()
		Mock.InstallUI()
		local before = {}
		for key in pairs(_G) do before[key] = true end
		Loader.LoadToc("tests/fixtures/Host/Host.toc", "Host")
		local added = {}
		for key in pairs(_G) do
			if not before[key] then added[#added + 1] = key end
		end
		assert.same({ "LibStub" }, added)
	end)

	it("keeps one copy when two addons embed the same version", function()
		local FUI = Helpers.LoadLibrary()
		local Atlas = FUI.Atlas
		Loader.LoadToc("tests/fixtures/Host/Host.toc", "Other")
		assert.equals(FUI, LibStub("FramesUI-1.0"))
		assert.equals(Atlas, FUI.Atlas)
		assert.is_nil(FUI.__building)
		assert.is_not_nil(LibStub("Polymorph-1.0", true))
	end)

	it("takes over from an older copy another addon loaded first", function()
		local FUI = Helpers.LoadLibrary()
		local minor = FUI.MINOR
		LibStub.minors["FramesUI-1.0"] = minor - 1
		FUI.Widgets = {}
		Loader.LoadToc("tests/fixtures/Host/Host.toc", "Other")
		assert.equals(FUI, LibStub("FramesUI-1.0"))
		assert.equals(minor, LibStub.minors["FramesUI-1.0"])
		assert.is_not_nil(FUI.Widgets.TextBox)
		assert.is_not_nil(FUI.Widgets.SplitPanel)
		assert.is_nil(FUI.__building)
	end)

	-- MINOR 37 (Goldrush's copy): its boxes have no PlaceInside, which the
	-- newer Highlight calls on them.
	it("keeps the widgets an older copy built working after it takes over", function()
		local FUI, old = Helpers.LoadUpgrade("4548dd9", function(OldFUI)
			local UI = OldFUI:New("Old")
			local frame = CreateFrame("Frame", nil, UIParent)
			frame:SetSize(100, 40)
			return {
				UI = UI,
				box = UI:Box(frame, { shadow = "outer", hoverHalo = { style = "wide" } }),
				button = UI:Button(UIParent, { text = "Go" }),
				icon = UI:IconButton(UIParent, { icon = "Interface\\Buttons\\UI-StopButton", variant = "ghost" }),
				close = UI:CloseButton(UIParent, { target = frame }),
				rail = UI:Rail(frame, {
					axis = "h", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 },
					ends = "tee", shadow = "inner",
				}),
			}
		end)
		assert.is_true(FUI.MINOR > 37)
		local UI = old.UI
		old.rail:SetGlow(true, "accent", "inner", 0.8)
		for _, member in ipairs({ old.box, old.button, old.icon, old.close, old.rail }) do
			assert.is_true(member:IsA(FUI.Class))
			member:Apply()
		end
		assert.equals(FUI.Widgets.Box.PlaceInside, old.box.PlaceInside)
		assert.equals(FUI.Widgets.IconButton, getmetatable(old.icon))
		old.box:SetShape({ corners = "sharp" })
		old.box:SetGlow(true, "accent")
		old.box:SetLight(true)
		old.box:SetHoverHalo(true)
		old.box:SetBorderColorRGBA(1, 0, 0, 1)
		old.button:SetText("Again")
		old.button.frame:GetScript("OnEnter")(old.button.frame)
		old.icon.frame:GetScript("OnEnter")(old.icon.frame)
		UI:SetTheme({ preset = "gold" })
		UI:RefreshAll()
		-- The old context makes new widgets with the new classes.
		assert.is_true(UI:Button(UIParent, { text = "New" }):IsA(FUI.Widgets.Button))
		for _, member in ipairs({ old.box, old.button, old.icon, old.close, old.rail }) do member:Release() end
	end)

	it("finds its art next to its own files", function()
		local ns = Helpers.LoadGallery()
		local FUI = LibStub("FramesUI-1.0")
		assert.equals("Interface\\AddOns\\FramesUI_Gallery\\Libs\\FramesUI\\Art\\", FUI.mediaPath)
		assert.equals("Interface\\AddOns\\FramesUI_Gallery\\Libs\\FramesUI\\Art\\Rails", FUI:Media("Rails"))
		assert.equals("Interface\\AddOns\\FramesUI_Gallery\\Libs\\FramesUI\\Fonts\\RobotoCondensed-Bold.ttf",
			FUI:FontFile("RobotoCondensed-Bold.ttf"))
		assert.equals("Fonts\\FRIZQT__.TTF", FUI:FontFile("Fonts\\FRIZQT__.TTF"))
		assert.is_not_nil(ns.UI)
	end)

	it("gives each addon its own theme", function()
		local FUI = Helpers.LoadLibrary()
		local grey = FUI:New("Grey")
		local gold = FUI:New("Gold", { preset = "gold", border = { size = 24 } })
		assert.same({ 0.5, 0.5, 0.5, 1 }, grey:Color("border"))
		assert.same({ 0.48, 0.38, 0.19, 1 }, gold:Color("border"))
		assert.equals(12, grey.theme.border.size)
		assert.equals(24, gold.theme.border.size)
		assert.is_true(gold:BorderSize() > grey:BorderSize())
		-- Overrides never leak into the shared defaults.
		assert.equals(12, FUI.Theme.defaults.border.size)
		assert.has_error(function() grey:Color("nope") end)
	end)

	it("builds widgets by class name from a context", function()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local button = UI:Button(UIParent, { text = "Go" })
		assert.is_true(button:IsA(FUI.Widgets.Button))
		assert.is_true(button:IsA(FUI.Widget))
		assert.is_nil(UI.NotAWidget)
	end)

	it("drops released widgets from its refresh list and keeps creation order", function()
		local FUI = Helpers.LoadLibrary()
		local UI = FUI:New("Host")
		local texts = {}
		for index = 1, 10 do texts[index] = UI:Text(UIParent, { text = tostring(index) }) end
		for index = 1, 10, 2 do texts[index]:Release() end
		UI:RefreshAll()
		assert.same({ texts[2], texts[4], texts[6], texts[8], texts[10] }, UI.order)
		for index = 2, 10, 2 do texts[index]:Release() end
		assert.same({}, UI.order)
	end)
end)

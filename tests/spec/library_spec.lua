local Helpers = require("helpers")
local Mock, Loader = Helpers.Mock, Helpers.Loader

-- The files a TOC lists, as paths from the repository root.
local function TocFiles(toc)
	local dir, files = toc:match("^(.*)/[^/]+$"), {}
	for line in io.lines(toc) do
		if line ~= "" and not line:match("^#") then files[#files + 1] = dir .. "/" .. line:gsub("\\", "/") end
	end
	return files
end

-- Every Lua file under dir, sorted.
local function LuaFiles(dir)
	local files = {}
	for file in io.popen("find " .. dir .. " -name '*.lua'"):lines() do files[#files + 1] = file end
	table.sort(files)
	return files
end

local function Sorted(list)
	local copy = { unpack(list) }
	table.sort(copy)
	return copy
end

-- Goldrush's embedded copy (MINOR 37) and AccountManager's (MINOR 33,
-- the oldest on the client), from git.
local OLD_COPY = "4548dd9"
local OLDEST_COPY = "123533c"

describe("FramesUI-1.0 library #library", function()
	it("lists every Lua file of each addon in its TOC, Finish and End last", function()
		local core, widgets = TocFiles(Helpers.CORE_TOC), TocFiles(Helpers.WIDGETS_TOC)
		assert.same(LuaFiles("FramesUI"), Sorted(core))
		assert.same(LuaFiles("FramesUI_Widgets"), Sorted(widgets))
		assert.equals("FramesUI/Core/Finish.lua", core[#core])
		assert.equals("FramesUI_Widgets/Begin.lua", widgets[1])
		assert.equals("FramesUI_Widgets/End.lua", widgets[#widgets])
	end)

	it("keeps widget files out of the core", function()
		for _, file in ipairs(TocFiles(Helpers.CORE_TOC)) do
			assert.is_nil(file:find("Components/", 1, true), file)
		end
	end)

	it("adds no global but LibStub", function()
		Helpers.Install()
		local before = {}
		for key in pairs(_G) do before[key] = true end
		Loader.LoadToc(Helpers.CORE_TOC, "FramesUI")
		LibStub("FramesUI-1.0"):New("Host"):Text(UIParent, { text = "x" })
		local added = {}
		for key in pairs(_G) do
			if not before[key] then added[#added + 1] = key end
		end
		assert.same({ "LibStub" }, added)
	end)

	it("loads no widget file for boxes, rails, glow and compact borders", function()
		local FUI = Helpers.LoadCore()
		local UI = FUI:New("UnitFrames")
		local frame = CreateFrame("Button", nil, UIParent)
		frame:SetSize(120, 40)
		local box = UI:Box(frame, { instant = true, shadow = "outer" })
		box:SetGlow(true, "accent", "inner", 0.5)
		box:SetGlowMix(true, "danger", 0.25, 1)
		box:SetLight(true, "accent")
		UI:Rail(frame, { axis = "h", from = { frame, "TOPLEFT", 0, -20 }, to = { frame, "TOPRIGHT", 0, -20 } })
		UI:Piece(frame, { name = "cross.h3", at = { frame, "TOPLEFT", 40, -20 } })
		local cell = UI:BorderSize(frame)
		UI:CompactBorder(frame, { size = 24, borderSize = cell, glow = true, fill = "panel" }):SetColor("accent")
		UI:RefreshAll()
		UI:SetTheme({ preset = "gold" })
		assert.equals(0, Helpers.widgetLoads)
		assert.equals("pending", FUI.__widgets)
		assert.is_nil(FUI.Widget)
		assert.is_nil(UI.notAField)
		assert.equals(0, Helpers.widgetLoads)
	end)

	it("loads the widgets once, with the first widget a context makes", function()
		local FUI = Helpers.LoadCore()
		local UI = FUI:New("Host")
		local button = UI:Button(UIParent, { text = "Go" })
		assert.equals(1, Helpers.widgetLoads)
		assert.is_true(button:IsA(FUI.Widget))
		assert.equals("loaded", FUI.__widgets)
		assert.is_nil(FUI.__building)
		UI:OpenMenu({ { text = "One" } })
		FUI:New("Other"):Panel(UIParent, { width = 100, height = 80 })
		assert.is_false(FUI:LoadWidgets())
		assert.equals(1, Helpers.widgetLoads)
	end)

	it("loads the widgets for a context method they add", function()
		local FUI = Helpers.LoadCore()
		local UI = FUI:New("Host")
		assert.is_not_nil(UI:NavItemRow({ height = 20 }))
		assert.equals(1, Helpers.widgetLoads)
	end)

	it("names the missing addon when the widgets can't load", function()
		local FUI = Helpers.LoadCore(false)
		local UI = FUI:New("Host")
		local ok, err = pcall(function() UI:Button(UIParent, { text = "Go" }) end)
		assert.is_false(ok)
		assert.is_not_nil(tostring(err):find("FramesUI_Widgets addon (MISSING)", 1, true))
	end)

	it("keeps one copy when the widgets load again", function()
		local FUI = Helpers.LoadLibrary()
		local Button = FUI.Widgets.Button
		Loader.LoadToc(Helpers.WIDGETS_TOC, "Again")
		assert.equals(FUI, LibStub("FramesUI-1.0"))
		assert.equals(Button, FUI.Widgets.Button)
		assert.is_nil(FUI.__building)
		assert.is_not_nil(LibStub("Polymorph-1.0", true))
	end)

	-- MINOR 37 (Goldrush's copy), loaded after the core: it loses, its files
	-- return at once, and its addon's widgets come from FramesUI_Widgets.
	it("serves an older embedded copy that loads after it", function()
		local FUI = Helpers.LoadOldAfterCore(OLD_COPY)
		assert.equals(FUI, LibStub("FramesUI-1.0"))
		assert.equals(52, LibStub.minors["FramesUI-1.0"])
		assert.equals(0, Helpers.widgetLoads)
		local UI = LibStub("FramesUI-1.0"):New("Old", { preset = "gold" })
		local panel = UI:Panel(UIParent, { width = 200, height = 120, title = "Old" })
		UI:Button(panel:GetContent(), { text = "Go", variant = "primary" })
		UI:RefreshAll()
		assert.equals(1, Helpers.widgetLoads)
		assert.is_true(panel:IsA(FUI.Widgets.Panel))
	end)

	-- MINOR 33 (AccountManager's copy), on both sides of the core.
	it("works beside the oldest embedded copy, loaded before or after it", function()
		local FUI = Helpers.LoadOldAfterCore(OLDEST_COPY)
		assert.equals(52, LibStub.minors["FramesUI-1.0"])
		local UI = FUI:New("AccountManager")
		UI:Panel(UIParent, { width = 200, height = 120, title = "Old" })
		assert.equals(1, Helpers.widgetLoads)

		local old
		FUI, old = Helpers.LoadUpgrade(OLDEST_COPY, function(OldFUI)
			local OldUI = OldFUI:New("AccountManager")
			local panel = OldUI:Panel(UIParent, { width = 200, height = 120, title = "Old" })
			return { UI = OldUI, panel = panel, button = OldUI:Button(panel:GetContent(), { text = "Go" }) }
		end)
		assert.equals(1, Helpers.widgetLoads)
		assert.is_nil(FUI.__upgradedFrom)
		assert.equals(FUI.Widgets.Panel, getmetatable(old.panel))
		old.UI:SetTheme({ preset = "gold" })
		old.button:SetText("Again")
		assert.is_true(old.UI:Button(UIParent, { text = "New" }):IsA(FUI.Widgets.Button))
	end)

	-- MINOR 37 (Goldrush's copy): its boxes have no PlaceInside, which the
	-- newer Highlight calls on them. Its widget classes keep their old
	-- methods until FramesUI_Widgets loads, right after the core.
	it("keeps the widgets an older copy built working after it takes over", function()
		local FUI, old = Helpers.LoadUpgrade(OLD_COPY, function(OldFUI)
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
		assert.equals(1, Helpers.widgetLoads)
		assert.equals("loaded", FUI.__widgets)
		assert.is_nil(FUI.__upgradedFrom)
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
		assert.equals("Interface\\AddOns\\FramesUI\\Art\\", FUI.mediaPath)
		assert.equals("Interface\\AddOns\\FramesUI\\Art\\Rails", FUI:Media("Rails"))
		assert.equals("Interface\\AddOns\\FramesUI\\Fonts\\RobotoCondensed-Bold.ttf",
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

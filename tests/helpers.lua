-- Shared helpers for specs and proofs: a fresh mocked client with the
-- library, or the gallery, loaded.
local Mock = require("wowmock")
local Loader = require("wowmock.loader")

local Helpers = { Mock = Mock, Loader = Loader }

-- Client functions the mock leaves out. debugstack names the calling file
-- the way the client does, so the library finds its art.
Mock.Extend("FramesUI", {
	globals = { "SLASH_FRAMESUIGALLERY1", "FramesUIGalleryResults" },
	install = function()
		_G.debugstack = function(level)
			local info = debug.getinfo((level or 1) + 1, "Sl")
			local source = info and info.source:gsub("^@", "") or "?"
			return string.format('[string "@Interface/AddOns/%s"]:%d: in main chunk', source, info and info.currentline or 0)
		end
		_G.GetPhysicalScreenSize = function() return 1920, 1080 end
		_G.GetTickTime = function() return 0.016 end
		_G.tinsert = table.insert
		-- Modifier keys, held while Helpers.keys says so.
		Helpers.keys = {}
		_G.IsShiftKeyDown = function() return Helpers.keys.shift == true end
		_G.IsControlKeyDown = function() return Helpers.keys.control == true end
	end,
})

--[[
GameTooltip as a recorder: the mock's has no SetOwner or setters. Returns
the stub; stub.calls lists { method, args... } in order.
]]
function Helpers.StubTooltip()
	local stub = { calls = {}, shown = false }
	local function Record(name)
		return function(self, ...)
			self.calls[#self.calls + 1] = { name, ... }
			if name == "Show" then self.shown = true elseif name == "Hide" then self.shown = false end
		end
	end
	for _, name in ipairs({ "SetOwner", "SetText", "AddLine", "SetHyperlink", "SetItemByID", "SetSpellByID", "Show", "Hide" }) do
		stub[name] = Record(name)
	end
	_G.GameTooltip = stub
	return stub
end

--[[
Client calls the library makes from `file` (a path fragment, such as
"Components/VirtualList", or a list of them: Helpers.LIBRARY is both
addons) while `run` runs: method calls on mocked objects, counted by a
debug hook.
]]
Helpers.LIBRARY = { "FramesUI/", "FramesUI_Widgets/" }

--[[
Loose limits for hot paths (a scroll step, a combat event, a hover). They
are far above today's cost and far below a redraw or a rebuild, so only a
real regression trips them. One-time work (creating, opening, settings
changes) has no limit: scripts/performance-probe.lua reports its cost.
]]
Helpers.STEP_CALLS = 16   -- a colour change, or one list row's bind
Helpers.CHECK_CALLS = 4   -- finding that nothing changed, or one value set
Helpers.STEP_BYTES = 256  -- per call

local function FromFile(source, file)
	if type(file) == "string" then return source:find(file, 1, true) ~= nil end
	for _, fragment in ipairs(file) do
		if source:find(fragment, 1, true) then return true end
	end
	return false
end

function Helpers.CountClientCalls(file, run)
	local count = 0
	-- Every mocked method is one checked wrapper; its implementation is a
	-- tail call of it, which the hook sees as a second call.
	local wrapper = debug.getinfo(UIParent.Show, "S")
	if jit then jit.off() end
	debug.sethook(function()
		local callee = debug.getinfo(2, "S")
		if not (callee and callee.source == wrapper.source and callee.linedefined == wrapper.linedefined) then return end
		local caller = debug.getinfo(3, "S")
		if caller and FromFile(caller.source, file) then count = count + 1 end
	end, "c")
	local ok, err = pcall(run)
	debug.sethook()
	if jit then jit.on() end
	assert(ok, err)
	return count
end

-- C_Texture.GetAtlasInfo knows the atlases the library and the gallery use
-- (tests/proof/atlases.lua), as the client does.
local ATLASES = dofile("tests/proof/atlases.lua").atlases

--[[
Blizzard's ColorPickerFrame as Forever has it (Blizzard_ColorPickerFrame,
Classic/ColorPickerFrame.lua and .xml, on wow-ui-source's forever branch):

- SetupColorPickerAndShow stores the callbacks and previousValues, sets the
  colour (OnColorSelect runs swatchFunc while the opacity slider still
  holds the last value), then shows; OnShow sets the opacity slider, whose
  OnValueChanged runs opacityFunc when the value changed.
- The callbacks get no arguments; they read GetColorRGB and GetColorAlpha
  (the opacity slider's value: opacity is alpha). cancelFunc gets
  previousValues ({ r, g, b, a }).
- Okay hides it and runs swatchFunc and opacityFunc; Cancel hides it and
  runs cancelFunc.

Specs move it as a user would: SetColorRGB (the wheel), SetOpacity (the
slider), Okay() and Cancel() (its buttons).
]]
local function InstallColorPicker()
	local picker = CreateFrame("ColorSelect", nil, UIParent)
	local slider = CreateFrame("Slider", nil, picker)
	slider:SetMinMaxValues(0, 1)
	slider:SetValue(1)
	local rgb = { 1, 1, 1 }
	picker:Hide()

	local function SetOpacity(value)
		if slider:GetValue() == value then return end
		slider:SetValue(value)
		if picker.opacityFunc then picker.opacityFunc() end
	end

	function picker:SetColorRGB(r, g, b)
		rgb = { r, g, b }
		if self.swatchFunc then self.swatchFunc() end
	end
	function picker:GetColorRGB() return rgb[1], rgb[2], rgb[3] end
	function picker:GetColorAlpha() return slider:GetValue() end
	function picker:GetPreviousValues()
		local previous = self.previousValues
		return previous.r, previous.g, previous.b, previous.a
	end
	function picker:SetupColorPickerAndShow(info)
		self.swatchFunc = info.swatchFunc
		self.hasOpacity = info.hasOpacity
		self.opacityFunc = info.opacityFunc
		self.opacity = info.opacity
		self.previousValues = { r = info.r, g = info.g, b = info.b, a = info.opacity }
		self.cancelFunc = info.cancelFunc
		self.extraInfo = info.extraInfo
		self:SetColorRGB(info.r, info.g, info.b)
		self:Show()
	end
	picker:SetScript("OnShow", function(self)
		if self.hasOpacity then SetOpacity(self.opacity) end
	end)
	function picker:SetOpacity(value) SetOpacity(value) end
	function picker:Okay()
		self:Hide()
		self.swatchFunc()
		if self.opacityFunc then self.opacityFunc() end
	end
	function picker:Cancel()
		self:Hide()
		if self.cancelFunc then self.cancelFunc(self.previousValues) end
	end
	_G.ColorPickerFrame = picker
	_G.OpacitySliderFrame = slider
end

-- The library's two addons. Helpers.widgetLoads counts the client's loads
-- of FramesUI_Widgets.
Helpers.CORE_TOC = "FramesUI/FramesUI.toc"
Helpers.WIDGETS_TOC = "FramesUI_Widgets/FramesUI_Widgets.toc"

--[[
C_AddOns.LoadAddOn as the client has it for the library's load-on-demand
addon: the first call loads its files, later calls return true at once.
widgets = false makes it a missing addon.
]]
local function InstallAddOns(widgets)
	Helpers.widgetLoads = 0
	C_AddOns.LoadAddOn = function(name)
		if name ~= "FramesUI_Widgets" then return true end
		if widgets == false then return false, "MISSING" end
		if not Mock.loadedAddons[name] then
			Helpers.widgetLoads = Helpers.widgetLoads + 1
			Loader.LoadToc(Helpers.WIDGETS_TOC, name)
		end
		return true
	end
end

local function Install(widgets)
	Mock.Install()
	Mock.InstallUI()
	InstallColorPicker()
	InstallAddOns(widgets)
	for name, atlas in pairs(ATLASES) do
		Mock.atlasInfo[name] = {
			width = atlas.width, height = atlas.height, uv = { atlas.left, atlas.right, atlas.top, atlas.bottom },
		}
	end
end

Helpers.Install = Install

-- The FramesUI addon as the client loads it at login, with ADDON_LOADED
-- after its files.
local function LoadCoreToc()
	Loader.LoadToc(Helpers.CORE_TOC, "FramesUI")
	Mock.FireEvent("ADDON_LOADED", "FramesUI")
end

--[[
The core alone (FramesUI), as at login: the widgets wait for the first
widget a context makes. widgets = false leaves FramesUI_Widgets out, as a
client without it.
]]
function Helpers.LoadCore(widgets)
	Install(widgets)
	LoadCoreToc()
	local FUI = LibStub("FramesUI-1.0")
	FUI.motion = false
	return FUI
end

-- The core and its widgets, loaded.
function Helpers.LoadLibrary()
	local FUI = Helpers.LoadCore()
	FUI:LoadWidgets()
	return FUI
end

--[[
An older copy of the library, from git at `commit`, loaded first as the
addon "Old" embeds it; build(OldFUI) makes widgets with it. Then this copy
loads over it as "Host" embeds it. Returns the library and build's result.
]]
function Helpers.LoadUpgrade(commit, build)
	Install()
	local dir = os.tmpname()
	os.remove(dir)
	assert(os.execute(string.format("mkdir -p '%s' && git archive %s FramesUI | tar -x -C '%s'", dir, commit, dir)))
	local toc = io.open(dir .. "/Old.toc", "w")
	toc:write("## Interface: 16001\n## Title: Old\n\nFramesUI\\lib.xml\n")
	toc:close()
	Loader.LoadToc(dir .. "/Old.toc", "Old")
	local old = LibStub("FramesUI-1.0")
	old.motion = false
	old:SetMediaPath(dir .. "/FramesUI")
	local built = build(old)
	LoadCoreToc()
	os.execute(string.format("rm -rf '%s'", dir))
	return LibStub("FramesUI-1.0"), built
end

--[[
An older embedded copy from git at `commit`, loaded after the core as the
addon "Old" embeds it (it loses to the core). Returns the library and the
old copy's addon folder, removed by the caller with Helpers.RemoveDir.
]]
function Helpers.LoadOldAfterCore(commit)
	local FUI = Helpers.LoadCore()
	local dir = os.tmpname()
	os.remove(dir)
	assert(os.execute(string.format("mkdir -p '%s' && git archive %s FramesUI | tar -x -C '%s'", dir, commit, dir)))
	local toc = io.open(dir .. "/Old.toc", "w")
	toc:write("## Interface: 16001\n## Title: Old\n\nFramesUI\\lib.xml\n")
	toc:close()
	Loader.LoadToc(dir .. "/Old.toc", "Old")
	os.execute(string.format("rm -rf '%s'", dir))
	return FUI
end

-- The gallery addon after the FramesUI addon it depends on. Returns its
-- namespace ({ UI, Gallery }).
function Helpers.LoadGallery()
	Install()
	LoadCoreToc()
	local ns = Loader.LoadToc("FramesUI_Gallery/FramesUI_Gallery.toc", "FramesUI_Gallery")
	LibStub("FramesUI-1.0").motion = false
	return ns
end

--[[
Secret values as the restricted client hands them out (wowmock's fakes: no
arithmetic, no comparison; issecretvalue knows them). Specs pass them where
the client may: a curve colour, an engine-given size, a scale.
]]
Helpers.Secret = Mock.Secret
Helpers.IsSecret = Mock.IsSecret

-- r, g, b, a as four secrets, like a colour curve result in combat.
function Helpers.SecretColor(r, g, b, a)
	return Mock.Secret(r), Mock.Secret(g), Mock.Secret(b), Mock.Secret(a or 1)
end

-- A size the engine gives `frame` (anchoring to a secret-sized region).
function Helpers.SetSecretSize(frame, width, height)
	Mock.SetEngineSize(frame, Mock.Secret(width), Mock.Secret(height))
end

-- A secret scale on `frame`: GetScale and the effective scale of everything
-- below it refuse arithmetic.
function Helpers.SetSecretScale(frame, scale)
	frame.__state.scale = Mock.Secret(scale)
end

--[[
Combat lockdown on or off, with the event the client fires. In lockdown
the mock drops protected calls on protected frames and logs them in
Mock.blockedCalls.
]]
function Helpers.SetCombat(on)
	Mock.inCombat = on
	Mock.FireEvent(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

-- Runs `run` in lockdown and leaves it after (also when `run` fails).
-- Returns the protected calls the client would have dropped.
function Helpers.InCombat(run)
	Mock.blockedCalls = {}
	Helpers.SetCombat(true)
	local ok, err = pcall(run)
	Helpers.SetCombat(false)
	assert(ok, err)
	return Mock.blockedCalls
end

-- CreateFrame calls and SetFrameLevel calls (on frames that exist before)
-- while `run` runs: what a protected host must not see in combat.
function Helpers.CountFrameCalls(run)
	local made, levels = 0, 0
	local create = _G.CreateFrame
	_G.CreateFrame = function(...)
		made = made + 1
		return create(...)
	end
	local wrapped = {}
	for _, object in ipairs(Mock.objects) do
		local setLevel = object.SetFrameLevel
		if setLevel then
			rawset(object, "SetFrameLevel", function(...)
				levels = levels + 1
				return setLevel(...)
			end)
			wrapped[#wrapped + 1] = object
		end
	end
	local ok, err = pcall(run)
	_G.CreateFrame = create
	for _, object in ipairs(wrapped) do rawset(object, "SetFrameLevel", nil) end
	assert(ok, err)
	return made, levels
end

-- Bytes of Lua memory `run` allocates, with the collector stopped and the
-- JIT off: trace recording allocates on its own now and then.
function Helpers.Allocated(run)
	if jit then jit.off() end
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	run()
	local after = collectgarbage("count")
	collectgarbage("restart")
	if jit then jit.on() end
	return (after - before) * 1024
end

--[[
Bytes of Lua memory the library allocates per run of `run`, over `times`
runs (100). The mock's setters are stubbed out on every object while it
runs: their call logs and state tables are the mock's garbage, not the
client's. run runs twice first (a toggle's both states), so first uses
pay nothing, then twice more under the stubs after a full collect: the
mock's layout cache is then built, and a piece name made by concatenation
exists again (a string costs once per collector cycle, not per call).
]]
local SETTERS = {
	"ClearAllPoints", "Hide", "SetAllPoints", "SetAlpha", "SetBlendMode", "SetColorTexture", "SetDrawLayer",
	"SetFrameLevel", "SetHeight", "SetPoint", "SetShown", "SetSize", "SetTexCoord", "SetTexture", "SetTextColor",
	"SetVertexColor", "SetWidth", "Show", "SetFont", "SetText", "SetDesaturated", "SetGradient",
}
local function Noop() end
local function Repeat(run, times)
	for _ = 1, times do run() end
end

function Helpers.LibraryAllocated(run, times)
	times = times or 100
	Repeat(run, 2)
	local objects = Mock.objects
	for _, object in ipairs(objects) do
		for _, name in ipairs(SETTERS) do rawset(object, name, Noop) end
	end
	-- Off and flushed: traces compiled before would still run, and their exits allocate.
	if jit then
		jit.off()
		jit.flush()
	end
	collectgarbage("collect")
	local warm, warmError = pcall(Repeat, run, 2)
	collectgarbage("stop")
	local before = collectgarbage("count")
	local ok, err = pcall(Repeat, run, times)
	local after = collectgarbage("count")
	collectgarbage("restart")
	if jit then jit.on() end
	for _, object in ipairs(objects) do
		for _, name in ipairs(SETTERS) do rawset(object, name, nil) end
	end
	assert(warm, warmError)
	assert(ok, err)
	return (after - before) * 1024 / times
end

-- The alpha the client draws a glow texture with (one value with its
-- vertex alpha, as the client and wowmock keep it).
function Helpers.GlowAlpha(glow)
	return glow:GetAlpha()
end

-- Every texture region created on a frame (in creation order).
function Helpers.Textures(frame)
	local textures = {}
	for _, object in ipairs(Mock.objects) do
		if object.__type == "Texture" and object:GetParent() == frame then textures[#textures + 1] = object end
	end
	return textures
end

function Helpers.ReadFile(path)
	local file = assert(io.open(path, "rb"))
	local bytes = file:read("*a")
	file:close()
	return bytes
end

return Helpers

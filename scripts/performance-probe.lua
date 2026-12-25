--[[
Offline census of FramesUI in the mocked client: per operation, the Lua
bytes the library allocates (the mock's setters stubbed out; a create also
counts its new objects' mock state), the client calls it makes and the
objects it creates.
Not a client CPU test: run it on two checkouts to compare a change. It only
reports numbers. It has no budgets, and no number here is a target.
Run from the repository root:

  luajit scripts/performance-probe.lua

tests/perf-baseline.txt holds its output before the unit-frame work;
release timings in milliseconds vary from run to run.
]]
dofile("tests/wut.lua")
package.path = "tests/?.lua;" .. package.path
-- The call counts come from a debug hook, which compiled code skips.
if jit then jit.off() end
local Helpers = require("helpers")
local Mock = Helpers.Mock
local FUI = Helpers.LoadLibrary()
local UI = FUI:New("Probe")

-- The mock client prints to its chat frame.
local function Print(text) io.stdout:write(text, "\n") end

local WATCHED = {
	ClearAllPoints = true, CreateTexture = true, GetEffectiveScale = true, Hide = true, SetBlendMode = true,
	SetColorTexture = true, SetFont = true, SetFrameLevel = true, SetPoint = true, SetShown = true, SetSize = true,
	SetTexCoord = true, SetTextColor = true, SetTexture = true, SetVertexColor = true, Show = true,
}

-- Every widget method goes through one mock wrapper, which tail-calls its
-- implementation under the same name. Count the wrapper only, and only when
-- the library calls it: the mock's SetShown calls Show or Hide itself.
local WRAPPER = debug.getinfo(UIParent.SetPoint, "S")
local function ClientCall(info)
	if info.source ~= WRAPPER.source or info.linedefined ~= WRAPPER.linedefined then return false end
	local caller = debug.getinfo(4, "S")
	return not caller or caller.source ~= WRAPPER.source
end

local function Census()
	local counts = {}
	for _, object in ipairs(Mock.objects) do counts[object.__type] = (counts[object.__type] or 0) + 1 end
	return counts
end

local function Sorted(map, format)
	local lines = {}
	for key, value in pairs(map) do lines[#lines + 1] = string.format(format, key, value) end
	table.sort(lines)
	return table.concat(lines, " ")
end

-- Runs `run` `times` times for the bytes the library allocates (the mock's
-- setters stubbed, see Helpers.LibraryAllocated), once more under the call hook.
local function Measure(label, run, times)
	times = times or 100
	local bytes = Helpers.LibraryAllocated(run, times)
	local before = Census()
	local calls, total = {}, 0
	debug.sethook(function()
		local info = debug.getinfo(2, "nS")
		if info and WATCHED[info.name] and ClientCall(info) then
			calls[info.name] = (calls[info.name] or 0) + 1
			total = total + 1
		end
	end, "c")
	run()
	debug.sethook()
	local made = {}
	for kind, count in pairs(Census()) do
		local each = count - (before[kind] or 0)
		if each >= 1 then made[kind] = each end
	end
	-- Frames of any kind (Frame, Button), and textures, apart from the rest.
	local frames, textures, other = 0, made.Texture or 0, {}
	for kind, each in pairs(made) do
		if kind ~= "Texture" and kind ~= "FontString" then frames = frames + each end
		if kind ~= "Texture" and kind ~= "Frame" and kind ~= "Button" then other[kind] = each end
	end
	Print(string.format("%-36s %7.0f B %5d calls %4g frames %4g textures  %s",
		label, bytes, total, frames, textures, Sorted(other, "%s=%g")))
	Print("    " .. Sorted(calls, "%s=%d"))
end

local parent = CreateFrame("Frame", nil, UIParent)
parent:SetSize(400, 300)
local function Host()
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(120, 40)
	return frame
end

for _, motion in ipairs({ false, true }) do
	FUI.motion = motion
	Print("== motion " .. tostring(motion))
	Measure("create Box", function() UI:Box(Host(), {}) end, 20)
	Measure("create Box, shadow and inset", function() UI:Box(Host(), { shadow = "outer", inset = true }) end, 20)
	Measure("create Button", function() UI:Button(parent, { text = "Save" }) end, 20)
	Measure("create Icon", function() UI:Icon(parent, { texture = 134400, size = 24 }) end, 20)
	Measure("create Icon, overlay = false", function() UI:Icon(parent, { texture = 134400, size = 24, overlay = false }) end, 20)

	local on = false
	local button = UI:Button(parent, { text = "Save" })
	Measure("Button hover", function() on = not on; button:SetState("hover", on) end)
	Measure("Button selected (glow)", function() on = not on; button:SetSelected(on) end)
	for _, instant in ipairs({ false, true }) do
		local box = UI:Box(Host(), { shadow = "outer", instant = instant })
		local suffix = instant and ", instant" or ""
		Measure("Box:SetColors, new" .. suffix, function()
			on = not on
			box:SetColors(on and "surface" or "panel", on and "accent" or "border")
		end)
		Measure("Box:SetColors, same" .. suffix, function() box:SetColors("panel", "border") end)
		Measure("Box:SetGlow, toggle" .. suffix, function() on = not on; box:SetGlow(on, "accent") end)
		Measure("Box:SetGlow, same" .. suffix, function() box:SetGlow(true, "accent") end)
	end
	local box = UI:Box(Host(), { shadow = "outer" })
	box:SetGlow(true)
	Measure("Box:Apply, nothing changed", function() box:Apply() end)
end

--[[
Unit frames: a Box straight on a unit button (no Widget, so no SetSize on
a protected host), instant colours, an outer shadow and a hover halo, and
compact aura icons. A raid of 40 frames with 7 auras each.
]]
FUI.motion = false
Print("== unit frames")
local UNIT_BOX = { instant = true, shadow = "outer", halo = "outer", hoverHalo = { style = "wide", intensity = 0.4 } }
local function UnitButton(width, height)
	local frame = CreateFrame("Button", nil, parent)
	frame:SetSize(width or 200, height or 48)
	return frame
end
local function UnitBox(button) return UI:Box(button or UnitButton(), UNIT_BOX) end
local function Glowing(box)
	box:SetGlow(true, "accent", "outer")
	return box
end
Measure("unit box: create", function() UnitBox() end, 20)
Measure("unit box: create with glow", function() Glowing(UnitBox()) end, 20)
local unit, on = Glowing(UnitBox()), false
Measure("unit box: Apply, nothing changed", function() unit:Apply() end)
local known = UnitButton()
local knownSize, knownTexel = UI:BorderSize(known)
local metricsBox = Glowing(UI:Box(known, {
	instant = true, shadow = "outer", halo = "outer", hoverHalo = UNIT_BOX.hoverHalo,
	metrics = { size = knownSize, texel = knownTexel, width = 200, height = 48 },
}))
Measure("unit box: Apply, same, metrics", function() metricsBox:Apply() end)
Measure("unit box: SetColors, new", function()
	on = not on
	unit:SetColors(on and "surface" or "panel", on and "accent" or "border")
end)
Measure("unit box: SetColors, same", function() unit:SetColors("panel", "border") end)
Measure("unit box: glow toggle", function() on = not on; unit:SetGlow(on, "accent", "outer") end)
Measure("unit box: hover toggle", function() on = not on; unit:SetHoverHalo(on) end)
local cell = UI:BorderSize(parent)
-- One icon with edges first, so the first measured size pays no first use.
UI:Icon(parent, { compact = true, size = 40, borderSize = cell, texture = 134400 })
for _, size in ipairs({ 16, 24, 40 }) do
	Measure("compact icon " .. size .. ": create", function()
		UI:Icon(parent, { compact = true, size = size, borderSize = cell, texture = 134400 })
	end, 20)
end
local aura = UI:Icon(parent, { compact = true, size = 24, borderSize = cell, texture = 134400 })
Measure("compact icon 24: SetBorderColor", function() on = not on; aura:SetBorderColor(on and "accent" or "border") end)

local RAID, AURAS = 40, 7
local raid
Measure(string.format("raid %d: create (%d icons)", RAID, RAID * AURAS), function()
	raid = {}
	for index = 1, RAID do
		local button = UnitButton(90, 36)
		local member = { box = UnitBox(button), auras = {} }
		for slot = 1, AURAS do
			member.auras[slot] = UI:Icon(button, { compact = true, size = 16, borderSize = cell, texture = 134400 })
		end
		raid[index] = member
	end
end, 1)
local function ColourPass()
	on = not on
	for _, member in ipairs(raid) do
		member.box:SetColors(on and "surface" or "panel", on and "accent" or "border")
		member.box:SetGlow(on, "accent", "outer")
		for _, icon in ipairs(member.auras) do icon:SetBorderColor(on and "accent" or "border") end
	end
end
-- The first glow makes the glow pieces; measure the passes after it.
ColourPass()
Measure(string.format("raid %d: colour pass", RAID), ColourPass, 10)
Measure(string.format("raid %d: hover sweep", RAID), function()
	for _, member in ipairs(raid) do
		member.box:SetHoverHalo(true)
		member.box:SetHoverHalo(false)
	end
end, 10)

--[[
Unit-frame chrome: the Box as unit frames draw it, instant, with no shadow
or fill, on the frame's own border child and with known metrics; aura
borders with UI:CompactBorder on the aura button's cover.
]]
Print("== unit-frame chrome")
local function ChromeFrame()
	local button = UnitButton(200, 48)
	local border = CreateFrame("Frame", nil, button)
	border:SetAllPoints()
	return button, border
end
local function ChromeBox(button, border)
	return UI:Box(button, {
		instant = true, shadow = false, fill = false, overlay = border,
		metrics = { size = knownSize, texel = knownTexel, width = 200, height = 48 },
	})
end
local chromeFrames = {}
for index = 1, 25 do chromeFrames[index] = { ChromeFrame() } end
local made = 0
Measure("chrome box: create", function()
	made = made + 1
	local frame = chromeFrames[made]
	ChromeBox(frame[1], frame[2])
end, 20)
local chrome = ChromeBox(ChromeFrame())
chrome:SetGlow(true, "accent")
Measure("chrome box: SetGlowColor", function() chrome:SetGlowColor(1, 0.1, 0, 1) end)
Measure("chrome box: SetBorderColorRGBA", function() chrome:SetBorderColorRGBA(1, 0.1, 0, 1) end)
Measure("chrome box: Apply, same", function() chrome:Apply() end)
local auraButton = CreateFrame("Button", nil, parent)
local auraCover = CreateFrame("Frame", nil, auraButton)
for _, size in ipairs({ 16, 40 }) do
	Measure("compact border " .. size .. ": create", function()
		UI:CompactBorder(auraCover, { anchor = auraButton, size = size, borderSize = cell, tint = false })
	end, 20)
end
local chromeUI = FUI:New("Chrome")
for index = 1, RAID do
	local button, border = ChromeFrame()
	chromeUI:Box(button, {
		instant = true, shadow = false, fill = false, overlay = border,
		metrics = { size = knownSize, texel = knownTexel, width = 200, height = 48 },
	})
end
Measure(string.format("raid %d: refresh, same settings", RAID), function() chromeUI:RefreshAll() end, 10)

for _, count in ipairs({ 500, 2000, 8000 }) do
	local texts = {}
	for index = 1, count do texts[index] = UI:Text(parent, { text = "x" }) end
	local started = os.clock()
	for index = 1, count do texts[index]:Release() end
	Print(string.format("release %d Text widgets: %.1f ms", count, (os.clock() - started) * 1000))
end

-- Keep the hook out of CPU measurements. Include all component calls in
-- each scroll step and count frames separately from texture regions.
local function TableProbe()
	local columns, rows = {}, {}
	for i = 1, 10 do columns[i] = { id = "n" .. i, type = "number" } end
	for i = 1, 10000 do
		local row = { id = i }
		for j = 1, 10 do row[columns[j].id] = (i * 7919 + j) % 10000 end
		rows[i] = row
	end
	local function Frames()
		local counts = Census()
		return (counts.Frame or 0) + (counts.Button or 0) + (counts.EditBox or 0) + (counts.ScrollFrame or 0)
	end
	local before = Frames()
	local grid = UI:Table(UIParent, { width = 1200, height = 420, columns = columns, rows = rows })
	local made = Frames()
	local function Step(i) grid.list.area:ScrollTo(i * 28, true) end
	local start = os.clock()
	for i = 1, 100 do Step(i) end
	local scroll = (os.clock() - start) * 10
	local calls = Helpers.CountClientCalls("Components/", function() Step(101) end)
	local extra = Frames() - made
	start = os.clock()
	grid:Sort("n1")
	local sort = (os.clock() - start) * 1000
	grid:Sort("n1", "clear")
	start = os.clock()
	grid:SetFilter("n1", { min = 5000 })
	Print(("Table 10000x10: %d frames, %d pooled rows, +%d scroll frames, %d component calls/step, %.3f ms/step, %.2f ms sort, %.2f ms filter")
		:format(made - before, #grid.list.rows, extra, calls, scroll, sort, (os.clock() - start) * 1000))
end
TableProbe()

--[[
Offline census of FramesUI in the mocked client: per operation, the Lua
bytes it allocates, the client calls it makes and the objects it creates.
Not a client CPU test: run it on two checkouts to compare a change.
Run from the repository root:

  luajit scripts/performance-probe.lua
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

-- Runs `run` `times` times for the bytes, once more under the call hook.
local function Measure(label, run, times)
	times = times or 100
	local before = Census()
	collectgarbage("collect")
	collectgarbage("stop")
	local start = collectgarbage("count")
	for _ = 1, times do run() end
	local bytes = (collectgarbage("count") - start) * 1024 / times
	collectgarbage("restart")
	local calls, total = {}, 0
	debug.sethook(function()
		local info = debug.getinfo(2, "n")
		if info and WATCHED[info.name] then
			calls[info.name] = (calls[info.name] or 0) + 1
			total = total + 1
		end
	end, "c")
	run()
	debug.sethook()
	local made = {}
	for kind, count in pairs(Census()) do
		local each = (count - (before[kind] or 0)) / (times + 1)
		if each >= 1 then made[kind] = each end
	end
	Print(string.format("%-36s %7.0f B %5d calls  %s", label, bytes, total, Sorted(made, "%s=%g")))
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

FUI.motion = false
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

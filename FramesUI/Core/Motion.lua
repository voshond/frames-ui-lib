local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
The only place that calls Polymorph. Every call gives the final state;
motion only decides how it gets there, so a widget looks right with motion
off, in a hidden frame, or without Polymorph.
]]
local Motion = {}
FUI.Motion = Motion

local Poly = LibStub("Polymorph-1.0", true)
local EASE, HIDE_EASE = "outCubic", "inQuad"

-- owner -> { [channel] = true } for values defined on its Polymorph handle.
local defined = setmetatable({}, { __mode = "k" })
local NONE = {}

-- channel -> { name -> channel .. name }: the names on the Polymorph handle,
-- joined once, so no call or step joins strings.
-- channel -> the targets table handed to Polymorph, reused: set, to and
-- define read it and keep none of it.
local targets = setmetatable({}, { __index = function(all, channel)
	local target = {}
	all[channel] = target
	return target
end })
-- Tween and spring options, reused for the same reason.
local TWEEN, SPRING = { ease = EASE }, {}
local keys = setmetatable({}, { __index = function(all, channel)
	local named = setmetatable({}, { __index = function(list, name)
		local key = channel .. name
		list[name] = key
		return key
	end })
	all[channel] = named
	return named
end })

local function Animates(owner)
	return FUI.motion and Poly ~= nil and owner:IsVisible()
end

-- Whether a first call defines its values on Polymorph, or only writes them.
local function Defines(owner, opts)
	return FUI.motion and Poly ~= nil and (not opts.lazy or owner:IsVisible())
end

--[[
Moves named numbers of `owner` (a frame, texture or font string) to
`values` ({ name = number }); write(values) puts all of them on screen at
every step. channel keeps one owner's sets apart (a fill and a border).
write must do the same on every call: Polymorph keeps the first one.

opts.spring: a Polymorph spring ({ stiffness, damping }) instead of the
theme's tween. opts.instant: jump there. opts.lazy: a first call while the
owner is hidden writes without defining, so the first value seen has
nothing to come from (colours, which most widgets never change).
Once the channel is defined, write is not used: it may be nil.
]]
function Motion.Values(context, owner, channel, values, write, opts)
	opts = opts or NONE
	local channels = defined[owner]
	local known = channels and channels[channel]
	if not known and not Defines(owner, opts) then
		write(values)
		return
	end
	local handle = Poly(owner)
	local names = keys[channel]
	local target = targets[channel]
	-- Another owner on this channel may have other names: Polymorph rejects those.
	wipe(target)
	for name, value in pairs(values) do target[names[name]] = value end
	if not known then
		channels = channels or {}
		defined[owner] = channels
		channels[channel] = true
		local current = {}
		handle:define(target, function(_, all)
			for name in pairs(values) do current[name] = all[names[name]] end
			write(current)
		end)
		write(values)
		return
	end
	if opts.instant or not Animates(owner) then
		handle:set(target)
	elseif opts.spring then
		SPRING.spring = opts.spring
		handle:to(target, SPRING)
	else
		TWEEN.duration = context.theme.motion.duration
		handle:to(target, TWEEN)
	end
end

local COLOR, COLOR_INSTANT = { lazy = true }, { lazy = true, instant = true }
-- The colour handed to Motion.Values, reused: it copies the numbers out.
local rgba = {}

--[[
Moves a colour of `owner` to `color`. channel names the colour, so one
owner can animate several; write(r, g, b, a) puts it on screen. instant:
jump there. A channel that never animated then writes straight through,
without Polymorph or a table per call (unit frames' borders).
]]
function Motion.Color(context, owner, channel, color, write, instant)
	local r, g, b, a = color[1], color[2], color[3], color[4] or 1
	local channels = defined[owner]
	local known = channels and channels[channel]
	if not known and (instant or not Defines(owner, COLOR)) then
		write(r, g, b, a)
		return
	end
	-- Polymorph keeps the first writer, so later calls need none.
	local adapter = not known and function(v) write(v.R, v.G, v.B, v.A) end or nil
	-- A first call defines: its writer keeps the names, so it gets a table of its own.
	local values = known and rgba or {}
	values.R, values.G, values.B, values.A = r, g, b, a
	Motion.Values(context, owner, channel, values, adapter, instant and COLOR_INSTANT or COLOR)
end

-- Shows a frame, sliding or fading it in where motion is on.
function Motion.Show(frame, away)
	if FUI.motion and Poly then
		Poly(frame):show(away or "fade")
	else
		frame:Show()
	end
end

-- Hides a frame after a quick fade (or slide) out where motion is on.
function Motion.Hide(context, frame, away)
	if FUI.motion and Poly and frame:IsVisible() then
		Poly(frame):hide(away or "fade", { duration = context.theme.motion.duration, ease = HIDE_EASE })
	else
		frame:Hide()
	end
end

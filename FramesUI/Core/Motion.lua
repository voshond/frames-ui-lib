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
local EASE = "outCubic"

-- owner -> { [channel] = true } for colours defined on its Polymorph handle.
local defined = setmetatable({}, { __mode = "k" })

local function Animates(owner)
	return FUI.motion and Poly ~= nil and owner:IsVisible()
end

local function Names(channel)
	return channel .. "R", channel .. "G", channel .. "B", channel .. "A"
end

--[[
Moves a colour of `owner` (a frame, texture or font string) to `color`.
channel names the colour, so one owner can animate several (a fill and a
border); write(r, g, b, a) puts it on screen.
]]
function Motion.Color(context, owner, channel, color, write)
	local r, g, b, a = color[1], color[2], color[3], color[4] or 1
	local channels = defined[owner]
	local known = channels and channels[channel]
	if not known and not Animates(owner) then
		write(r, g, b, a)
		return
	end
	local nr, ng, nb, na = Names(channel)
	local handle = Poly(owner)
	if not known then
		-- The first colour has nothing to come from.
		channels = channels or {}
		defined[owner] = channels
		channels[channel] = true
		handle:define({ [nr] = r, [ng] = g, [nb] = b, [na] = a }, function(_, v)
			write(v[nr], v[ng], v[nb], v[na])
		end)
		write(r, g, b, a)
		return
	end
	local target = { [nr] = r, [ng] = g, [nb] = b, [na] = a }
	if Animates(owner) then
		handle:to(target, { duration = context.theme.motion.duration, ease = EASE })
	else
		handle:set(target)
	end
end

-- Shows a frame, sliding or fading it in where motion is on.
function Motion.Show(frame, away)
	if FUI.motion and Poly then
		Poly(frame):show(away or "fade")
	else
		frame:Show()
	end
end

function Motion.Hide(frame, away)
	if FUI.motion and Poly and frame:IsVisible() then
		Poly(frame):hide(away or "fade")
	else
		frame:Hide()
	end
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
Highlights from unit-frames:

- The wash (unit-frames' mouseover highlight): a light colour over a box's
  fill, exactly where the fill is. The chamfers are partly transparent, so a
  wash reaching further would show past the corners.
- The glow (unit-frames' frame glow, drawn under the frame): Box:SetGlow,
  in the border's own shape.

The wash fades in and out through Motion, unless the owner is instant.
]]
local Pieces = FUI.Pieces
local Motion = FUI.Motion

local Highlight = {}
FUI.Highlight = Highlight

-- Lists (NavList, VirtualList) light hover and selection from this edge
-- unless their opts.beamEdge says otherwise; false keeps the flat wash.
Highlight.LIST_EDGE = "left"

function Highlight.ListEdge(opts)
	if opts.beamEdge == nil then opts.beamEdge = Highlight.LIST_EDGE end
end

-- wash -> its colour writer, made the first time it is set.
local writers = setmetatable({}, { __mode = "k" })
-- The colour a wash moves to; Motion.Color reads it at once.
local target = {}

local function Writer(wash)
	local write = writers[wash]
	if not write then
		write = function(r, g, b, a) wash:SetVertexColor(r, g, b, a) end
		writers[wash] = write
	end
	return write
end

function Highlight.Wash(box)
	local wash = Pieces.Texture(box.host, "wash")
	wash:SetColorTexture(1, 1, 1, 1)
	wash:SetVertexColor(1, 1, 1, 0)
	Highlight.PlaceWash(wash, box)
	return wash
end

-- Where the box's fill is, also on a box without one, and it follows the
-- box's shape (Box:SetShape).
function Highlight.PlaceWash(wash, box)
	box:PlaceInside(wash)
end

-- token: a colour token or table, the theme's "hover" by default.
-- instant: jump there, no fade (the owner's opts.instant).
function Highlight.SetWash(context, wash, shown, token, instant)
	local color = context:Color(token or "hover")
	target[1], target[2], target[3], target[4] = color[1], color[2], color[3], shown and (color[4] or 1) or 0
	Motion.Color(context, wash, "wash", target, Writer(wash), instant)
end

-- Flat by default. A beam lights the whole edge with a hotspot at its centre.
function Highlight.RowTexture(texture, edge, style)
	texture:SetAllPoints()
	if edge then
		Pieces.SetBeam(texture, edge, style)
	else
		texture:SetColorTexture(1, 1, 1, 1)
	end
end

-- Keep the theme hue while making the strong beam more visible.
function Highlight.RowColor(context, texture, token, edge, style)
	local r, g, b, a = context:ColorRGBA(token)
	if edge and style == "strong" then a = math.min(1, a * 2) end
	texture:SetVertexColor(r, g, b, a)
end

local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
The two highlights of unit-frames:

- The wash (unit-frames' mouseover highlight): a light colour over a box's
  fill, inside the border's inset. The chamfers are partly transparent, so a
  wash reaching further would show past the corners.
- The glow (unit-frames' Glow.lua): a soft additive halo just outside a
  frame, from the same art (scripts/generate-glow.lua). Its corners and edges
  are eight textures cut from it, laid out like the border's pieces, so the
  glow reaches its size outside the frame and no size is read.

Both fade in and out through Motion.
]]
local Pieces = FUI.Pieces
local Motion = FUI.Motion

local Highlight = {}
FUI.Highlight = Highlight

function Highlight.Wash(box)
	local wash = Pieces.Texture(box.host, "wash")
	wash:SetColorTexture(1, 1, 1, 1)
	wash:SetVertexColor(1, 1, 1, 0)
	Highlight.PlaceWash(wash, box)
	return wash
end

-- Call again after the box's border size changes (from OnApply).
function Highlight.PlaceWash(wash, box)
	local inset = box:GetInset()
	wash:ClearAllPoints()
	wash:SetPoint("TOPLEFT", box.host, "TOPLEFT", inset, -inset)
	wash:SetPoint("BOTTOMRIGHT", box.host, "BOTTOMRIGHT", -inset, inset)
end

-- token: a colour token or table, the theme's "hover" by default.
function Highlight.SetWash(context, wash, shown, token)
	local color = context:Color(token or "hover")
	local target = { color[1], color[2], color[3], shown and (color[4] or 1) or 0 }
	Motion.Color(context, wash, "wash", target, function(r, g, b, a) wash:SetVertexColor(r, g, b, a) end)
end

-- Glow.tga: 64 texels, its halo reaching REACH texels in from each side
-- and uniform along the edges between.
local SIZE, REACH = 64, 31
-- Corners: the frame's point, the outward direction, texture coordinates.
local CORNERS = {
	{ "TOPLEFT", -1, 1, 0, REACH, 0, REACH },
	{ "TOPRIGHT", 1, 1, SIZE - REACH, SIZE, 0, REACH },
	{ "BOTTOMLEFT", -1, -1, 0, REACH, SIZE - REACH, SIZE },
	{ "BOTTOMRIGHT", 1, -1, SIZE - REACH, SIZE, SIZE - REACH, SIZE },
}
-- Edges: the corners they run between, horizontal or not, texture coordinates.
local EDGES = {
	{ 1, 2, true, REACH, SIZE - REACH, 0, REACH },
	{ 3, 4, true, REACH, SIZE - REACH, SIZE - REACH, SIZE },
	{ 1, 3, false, 0, REACH, REACH, SIZE - REACH },
	{ 2, 4, false, SIZE - REACH, SIZE, REACH, SIZE - REACH },
}

-- A glow around `frame`, invisible until SetGlow shows it.
function Highlight.Glow(frame)
	local glow = { frame = frame, corners = {}, textures = {} }
	local file = FUI:Media("Glow")
	local function Texture(left, right, top, bottom)
		local texture = frame:CreateTexture(nil, "BACKGROUND")
		texture:SetDrawLayer("BACKGROUND", -8)
		texture:SetTexture(file)
		texture:SetTexCoord(left / SIZE, right / SIZE, top / SIZE, bottom / SIZE)
		texture:SetBlendMode("ADD")
		texture:SetVertexColor(1, 1, 1, 0)
		glow.textures[#glow.textures + 1] = texture
		return texture
	end
	for index, corner in ipairs(CORNERS) do
		glow.corners[index] = Texture(corner[4], corner[5], corner[6], corner[7])
	end
	for _, edge in ipairs(EDGES) do
		local texture = Texture(edge[4], edge[5], edge[6], edge[7])
		local from, to = glow.corners[edge[1]], glow.corners[edge[2]]
		texture:SetPoint("TOPLEFT", from, edge[3] and "TOPRIGHT" or "BOTTOMLEFT")
		texture:SetPoint("BOTTOMRIGHT", to, edge[3] and "BOTTOMLEFT" or "TOPRIGHT")
	end
	return glow
end

-- Shows or hides the glow in a colour token (the theme's "accent" by
-- default), at the theme's glow size and opacity.
function Highlight.SetGlow(context, glow, shown, token)
	local theme = context.theme.glow
	for index, corner in ipairs(CORNERS) do
		local texture = glow.corners[index]
		texture:ClearAllPoints()
		texture:SetPoint(corner[1], glow.frame, corner[1], corner[2] * theme.size, corner[3] * theme.size)
		texture:SetSize(theme.size, theme.size)
	end
	local color = context:Color(token or "accent")
	local alpha = shown and (color[4] or 1) * theme.opacity or 0
	Motion.Color(context, glow.corners[1], "glow", { color[1], color[2], color[3], alpha }, function(r, g, b, a)
		for _, texture in ipairs(glow.textures) do texture:SetVertexColor(r, g, b, a) end
	end)
end

function Highlight.HideGlow(glow)
	for _, texture in ipairs(glow.textures) do texture:Hide() end
end

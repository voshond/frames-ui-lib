local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A straight rail: a line of size-wide art between two ends, drawn on a host
frame. Rails are lines inside or between boxes: header rails, dividers,
segment separators, a tab's link to its header.

	UI:Rail(frame, {
		axis = "h",
		from = { frame, "TOPLEFT", 0, -28 },    -- the rail's left end, top edge
		to = { frame, "TOPRIGHT", 0, -28 },     -- its right end, top edge
		ends = "tee",                           -- or { "tee", "fade" }
		shadow = "inner",
		shine = true,                           -- a brighter line, for a rail that is a top edge itself
		shadowColor = "category",               -- the shadow as added light in a colour token: a halo
		instant = true,                         -- colours and glow jump, never animate (unit frames)
		overlay = false,                        -- as Box: lines on the host, or a frame of the caller's
	})
	rail:SetGlow(true, "accent", "inner", 0.8) -- inner is below or right of the line
	rail:SetLight(true, "accent")               -- light running just below the line (right of a vertical one)

A horizontal rail spans from the top-left corner of its first end piece to
the top-right corner of its last; a vertical one from the top-left to the
bottom-left. It is size wide, like a box edge, so a rail placed where a box
edge would be lines up with the box's walls.

End styles:
- "tee": the rail meets a continuous line there (a box wall or another rail)
  and the end piece turns that line into a junction. It goes on top of the
  line, which stays whole. bases gives the texel of that line in its cell:
  3 for left and top walls and for rails, 12 for right and bottom walls.
- "cap": the line stops with a rounded halo.
- "fade": the line fades out over one piece.
- "none": the line runs to the end with no piece (it joins a box's "join"
  corner, or another rail that continues it).
]]
local Pieces = FUI.Pieces
local Motion = FUI.Motion

local Rail = FUI.Class:Extend("Rail")
FUI.Widgets.Rail = Rail

local END_STYLES = { tee = true, cap = true, fade = true }

-- End piece names: axis, end ("from" or "to"), style, base texel.
local function EndPiece(axis, side, style, base)
	if style == "none" then return nil end
	if not END_STYLES[style] then error("FramesUI: unknown rail end " .. tostring(style), 3) end
	local horizontal = axis == "h"
	if style == "tee" then
		if horizontal then
			return "tee.v" .. base .. (side == "from" and ".e" or ".w")
		end
		return "tee.h" .. base .. (side == "from" and ".s" or ".n")
	end
	local direction
	if horizontal then direction = side == "from" and "e" or "w" else direction = side == "from" and "s" or "n" end
	return (style == "cap" and "end." or "fade.") .. direction
end

-- The pieces that draw the line: they take the border colour.
local LINES = { "fromPiece", "toPiece", "strip" }

local nextId = 0

function Rail:New(context, host, opts)
	nextId = nextId + 1
	local rail = setmetatable({ context = context, host = host, opts = opts, id = nextId }, self)
	assert(opts.axis == "h" or opts.axis == "v", "FramesUI: a rail needs axis \"h\" or \"v\"")
	assert(opts.from and opts.to, "FramesUI: a rail needs from and to anchors")
	rail.borderToken = opts.border or "border"
	rail:Upgrade()
	context:Register(rail)
	rail:Apply()
	return rail
end

local TABLES = { "textures", "signature", "glows", "outline", "parts", "names" }

-- Makes what the rail lacks: everything for a new rail, the newer fields
-- for one an older copy built (see Box:Upgrade).
function Rail:Upgrade()
	for _, key in ipairs(TABLES) do
		if not self[key] then self[key] = {} end
	end
	if not self.channel then self.channel = "rail" .. self.id end
	if not self.snapped then self.snapped = { from = {}, to = {} } end
	self.writeLines = function(r, g, b, a)
		local textures = self.textures
		for _, key in ipairs(LINES) do
			local texture = textures[key]
			if texture then texture:SetVertexColor(r, g, b, a) end
		end
	end
	if not self.writeGlow then Pieces.InitGlow(self, "railGlow" .. self.id) end
end

-- The drawn size and one texel (see Pieces.Metrics).
function Rail:GetMetrics()
	return Pieces.Metrics(self.host, self.opts.size or self.context.theme.border.size)
end

function Rail:Texture(key, layer)
	local texture = self.textures[key]
	if not texture then
		texture = Pieces.Texture(self.host, layer, self.opts.overlay)
		self.textures[key] = texture
	end
	return texture
end

local function Ends(opts)
	local ends = opts.ends or "cap"
	if type(ends) == "string" then return ends, ends end
	return ends[1] or "cap", ends[2] or "cap"
end

--[[
An anchor's offsets on whole physical pixels of the host. Line art is
sampled NEAREST: a rail half a pixel off shows the texel beside its line,
so a vertical rail at a column's edge drew its dark halo and no line.
]]
local function Snap(value, unit)
	return math.floor((value or 0) / unit + 0.5) * unit
end

local function Bases(opts)
	local bases = opts.bases
	if not bases then return 3, 12 end
	return bases[1] or 3, bases[2] or 12
end

-- Places the end piece of one side; returns its texture or nil.
function Rail:ApplyEnd(side, style, base, size, texel)
	local name = EndPiece(self.opts.axis, side, style, base)
	local key = side .. "Piece"
	if not name then
		if self.textures[key] then self.textures[key]:Hide() end
		self:ApplyShadow(side .. "Shadow")
		return nil
	end
	local texture = self:Texture(key, style == "tee" and "overlay" or "line")
	Pieces.SetLayer(texture, style == "tee" and "overlay" or "line")
	Pieces.SetRail(texture, name .. self:Variant())
	local anchor = side == "from" and self.opts.from or self.opts.to
	local at = self.snapped[side]
	local point = side == "from" and "TOPLEFT" or (self.opts.axis == "h" and "TOPRIGHT" or "BOTTOMLEFT")
	texture:ClearAllPoints()
	texture:SetPoint(point, anchor[1], anchor[2], at[1], at[2])
	texture:SetSize(size, size)
	texture:Show()
	self:ApplyShadow(side .. "Shadow", texture, name, texel)
	return texture
end

-- Only horizontal rails can be shiny.
function Rail:Variant()
	return (self.opts.shine and self.opts.axis == "h") and ".shine" or ""
end

-- Before directional glows, the glow shadow covered both sides of rail ends.
local function ShadowTier(tier, name)
	if tier == "glow" and (name:match("^end%.") or name:match("^fade%.") or name:match("^tee%.")) then
		return "glowBoth"
	end
	return tier
end

function Rail:ApplyShadow(key, target, name, texel)
	local tier = self.opts.shadow
	local shadow = self.textures[key]
	if not tier or not name then
		if shadow then shadow:Hide() end
		return
	end
	shadow = shadow or self:Texture(key, "railShadow")
	Pieces.SetShadow(shadow, ShadowTier(tier, name), name)
	Pieces.PlaceShadow(shadow, target, texel)
	if self.opts.shadowColor then
		-- A halo, added like a box's glow.
		local color = self.context:Color(self.opts.shadowColor)
		shadow:SetBlendMode("ADD")
		shadow:SetVertexColor(color[1], color[2], color[3], (color[4] or 1) * self.context.theme.glow.opacity)
	else
		shadow:SetBlendMode("BLEND")
		shadow:SetVertexColor(0, 0, 0, 1)
	end
	shadow:Show()
end

-- Light running along the line on its inner side (below it, or right of a
-- vertical rail): the pieces' light tier, tinted and added beside the line.
-- The same light again does nothing (Apply skips it).
function Rail:SetLight(shown, token)
	self.lightShown = shown == true
	if token then self.lightToken = token end
	if not self.released then self:Apply() end
end

-- One light per piece that is drawn: its end pieces and its strip.
local LIGHTS = { fromPiece = "fromLight", toPiece = "toLight", strip = "stripLight" }

function Rail:ApplyLight(names, texel)
	for key, lightKey in pairs(LIGHTS) do
		local target, name = self.textures[key], names[key]
		local light = self.textures[lightKey]
		if self.lightShown and target and name and target:IsShown() then
			light = light or self:Texture(lightKey, "light")
			Pieces.SetShadow(light, "light", name)
			Pieces.PlaceShadow(light, target, texel)
			light:SetBlendMode("ADD")
			light:SetVertexColor(self.context:ColorRGBA(self.lightToken or "accent"))
			light:Show()
		elseif light then
			light:Hide()
		end
	end
end

Rail.SetGlow = Pieces.SetGlow
Rail.SetGlowColor = Pieces.SetGlowColor
Rail.SetGlowMix = Pieces.SetGlowMix
Rail.ApplyGlow = Pieces.ApplyGlow

-- An Apply with nothing changed (metrics, ends, anchors, options, light,
-- theme) returns at once (see Pieces.Changed).
function Rail:Apply()
	if self.released then return end
	local opts = self.opts
	local size, texel = self:GetMetrics()
	local horizontal = opts.axis == "h"
	local fromStyle, toStyle = Ends(opts)
	local fromBase, toBase = Bases(opts)
	local from, to = opts.from, opts.to
	if not Pieces.Changed(self.signature, size, texel, self.context.theme, opts.axis, opts.shadow, opts.shine,
		opts.shadowColor, self.lightShown, self.lightToken, self.hidden, fromStyle, toStyle, fromBase, toBase,
		from[1], from[2], from[3], from[4], to[1], to[2], to[3], to[4]) then
		return
	end
	local unit = FUI.Pixel.Unit(self.host)
	local snapped = self.snapped
	snapped.from[1], snapped.from[2] = Snap(from[3], unit), Snap(from[4], unit)
	snapped.to[1], snapped.to[2] = Snap(to[3], unit), Snap(to[4], unit)
	local first = self:ApplyEnd("from", fromStyle, fromBase, size, texel)
	local last = self:ApplyEnd("to", toStyle, toBase, size, texel)

	local strip = self:Texture("strip", "line")
	strip:ClearAllPoints()
	if first then
		strip:SetPoint("TOPLEFT", first, horizontal and "TOPRIGHT" or "BOTTOMLEFT")
	else
		strip:SetPoint("TOPLEFT", from[1], from[2], snapped.from[1], snapped.from[2])
	end
	if last then
		strip:SetPoint("BOTTOMRIGHT", last, horizontal and "BOTTOMLEFT" or "TOPRIGHT")
	else
		local x, y = snapped.to[1], snapped.to[2]
		if horizontal then y = y - size else x = x + size end
		strip:SetPoint("BOTTOMRIGHT", to[1], to[2], x, y)
	end
	Pieces.SetStrip(strip, opts.axis, self:Variant())
	strip:Show()
	self:ApplyShadow("stripShadow", strip, Pieces.StripShadow(opts.axis), texel)
	local names = self.names
	names.fromPiece = first and EndPiece(opts.axis, "from", fromStyle, fromBase)
	names.toPiece = last and EndPiece(opts.axis, "to", toStyle, toBase)
	names.strip = Pieces.StripShadow(opts.axis)
	self:ApplyLight(names, texel)
	for key in pairs(LIGHTS) do
		local name = names[key]
		local part = self.parts[key]
		if name and not part then
			part = {}
			self.parts[key] = part
		end
		if part then part.name, part.target, part.texel = name, self.textures[key], texel end
		self.outline[key] = name and part or nil
	end
	self.glowPlaced = false
	self:ApplyGlow()
	self:ApplyColors()
	if self.hidden then
		for _, texture in pairs(self.textures) do texture:Hide() end
	end
end

function Rail:ApplyColors()
	Motion.Color(self.context, self.host, self.channel, self.context:Color(self.borderToken), self.writeLines, self.opts.instant)
end

function Rail:SetColor(token)
	self.borderToken = token
	if not self.released then self:ApplyColors() end
end

function Rail:SetShown(shown)
	self.hidden = not shown
	if shown then
		-- Hiding skipped Apply: show everything again.
		self.signature.n = nil
		self:Apply()
	else
		for _, glow in pairs(self.glows) do glow:Hide() end
		if self.innerGlow then
			for _, glow in pairs(self.innerGlow.glows) do glow:Hide() end
		end
		for _, texture in pairs(self.textures) do texture:Hide() end
	end
end

function Rail:Release()
	if self.released then return end
	self:SetShown(false)
	self.released = true
	self.context:Unregister(self)
end

--[[
One loose piece at an anchor (its top-left corner), for junctions no rail
end makes: a cross where two rails meet, a corner of a custom outline.
Names are the atlas pieces ("cross.h3", "chamfer.tl", "corner.br", ...).

	UI:Piece(frame, { name = "cross.h3", at = { frame, "TOPLEFT", 80, -40 }, shadow = "inner" })
]]
local Piece = FUI.Class:Extend("Piece")
FUI.Widgets.Piece = Piece

function Piece:New(context, host, opts)
	local piece = setmetatable({ context = context, host = host, opts = opts }, self)
	local overlay = opts.name:match("^tee%.") or opts.name:match("^cross%.")
	piece.texture = Pieces.Texture(host, overlay and "overlay" or "line")
	if opts.shadow then piece.shadow = Pieces.Texture(host, "railShadow") end
	context:Register(piece)
	piece:Apply()
	return piece
end

function Piece:Apply()
	if self.released then return end
	local opts = self.opts
	local size, texel = Pieces.Metrics(self.host, opts.size or self.context.theme.border.size)
	local at = opts.at
	Pieces.SetRail(self.texture, opts.name)
	local base = opts.name:gsub("%.shine$", ""):gsub("%.solid$", "")
	self.texture:ClearAllPoints()
	self.texture:SetPoint("TOPLEFT", at[1], at[2], at[3] or 0, at[4] or 0)
	self.texture:SetSize(size, size)
	self.texture:SetVertexColor(self.context:ColorRGBA(opts.border or "border"))
	if self.shadow then
		Pieces.SetShadow(self.shadow, ShadowTier(opts.shadow, base), base)
		Pieces.PlaceShadow(self.shadow, self.texture, texel)
		self.shadow:SetVertexColor(0, 0, 0, 1)
	end
end

function Piece:SetShown(shown)
	self.texture:SetShown(shown)
	if self.shadow then self.shadow:SetShown(shown) end
end

function Piece:Release()
	if self.released then return end
	self.released = true
	self.texture:Hide()
	if self.shadow then self.shadow:Hide() end
	self.context:Unregister(self)
end

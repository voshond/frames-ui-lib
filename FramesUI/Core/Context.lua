local FUI = LibStub("FramesUI-1.0")
if not FUI.__building then return end

--[[
A context is one addon's handle on the library: its theme, and the widgets
and borders made through it. Addons share the library code but never a
theme.

	local UI = FUI:New("Golddigger", { preset = "gold", border = { size = 12 } })
	UI:Button(parent, opts)      -- any class in FUI.Widgets, by name
	UI:SetTheme({ preset = "grey" })

The first name a context lacks (UI:Panel, UI:OpenMenu) loads the widgets
(FUI:LoadWidgets) and looks again. Box, Rail, Piece and CompactBorder are
in the core: a context that only draws them never loads a widget file.
]]
local Theme = FUI.Theme

-- Kept across upgrades, like the classes: older contexts use the new methods.
local Context = FUI.Refill(FUI.Context)
FUI.Context = Context

-- class -> its UI:Name(parent, opts) constructor, made once.
local constructors = setmetatable({}, { __mode = "k" })

-- A constructor or method by name: PascalCase. Fields (theme, stale,
-- pendingRefresh) are lower case and never load the widgets.
local function Lookup(key)
	local method = Context[key]
	if method ~= nil then return method end
	return nil, FUI.Widgets[key]
end

function Context.__index(context, key)
	local method, class = Lookup(key)
	if method ~= nil then return method end
	if not class and type(key) == "string" and key:find("^%u") and FUI:LoadWidgets() then
		method, class = Lookup(key)
		if method ~= nil then return method end
	end
	if not class then return nil end
	local new = constructors[class]
	if not new then
		new = function(self, parent, opts) return class:New(self, parent, opts) end
		constructors[class] = new
	end
	return new
end

local function BuildTheme(spec)
	spec = spec or {}
	local overrides = {}
	for key, value in pairs(spec) do
		if key ~= "preset" then overrides[key] = value end
	end
	return Theme.Build(spec.preset or "grey", overrides)
end

--[[
Loads FramesUI_Widgets once, if this copy still waits for its widgets.
Returns true when it loaded them now. An addon may call it from its own
load-on-demand settings part, before its first window. Errors when the
client can't load them (the addon is missing or disabled): a context
can't make widgets without them.
]]
function FUI:LoadWidgets()
	if self.__widgets ~= "pending" then return false end
	local LoadAddOn = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
	local loaded, reason = LoadAddOn("FramesUI_Widgets")
	if not loaded or self.__widgets == "pending" then
		error("FramesUI: can't load the FramesUI_Widgets addon (" .. tostring(reason or "not loaded") .. ")", 2)
	end
	return true
end

-- Taking over from an older copy: its widgets and boxes now call this
-- copy's methods (Class.lua), so each one that has an Upgrade fills in the
-- fields this copy's methods read and the older copy never made.
function FUI:UpgradeMembers()
	if not self.__upgradedFrom then return end
	for _, context in ipairs(self.contexts) do
		for _, member in ipairs(context.order) do
			if member.Upgrade and not member.released then member:Upgrade() end
		end
	end
	self.__upgradedFrom = nil
end

-- Every context, across library upgrades, for screen changes.
FUI.contexts = FUI.contexts or {}

function FUI:New(name, theme)
	assert(type(name) == "string", "FramesUI: New(name, theme) needs the addon's name")
	local context = setmetatable({ name = name, members = {}, order = {} }, Context)
	context.theme = BuildTheme(theme)
	table.insert(FUI.contexts, context)
	return context
end

--[[
Combat lockdown: a refresh (RefreshAll, SetTheme, a screen change) never
applies in it, since Apply sizes and levels frames that may be protected.
The context waits and refreshes once when combat ends. Each deferred
refresh counts in FUI.deferred and calls FUI.OnDeferred(context, reason),
if an addon set it (reason: "refresh", "theme" or "screen"), so the wait
can show.
]]
FUI.deferred = FUI.deferred or 0

-- Borders are drawn on whole pixels, so a new UI scale or resolution
-- redraws them.
local screen = FUI.screenEvents or CreateFrame("Frame")
FUI.screenEvents = screen
screen:RegisterEvent("UI_SCALE_CHANGED")
screen:RegisterEvent("DISPLAY_SIZE_CHANGED")
screen:RegisterEvent("PLAYER_REGEN_ENABLED")
screen:SetScript("OnEvent", function(_, event)
	for _, context in ipairs(FUI.contexts) do
		setmetatable(context, Context)
		if event ~= "PLAYER_REGEN_ENABLED" then
			context:RefreshAll("screen")
		elseif context.pendingRefresh then
			context:RefreshAll()
		end
	end
end)

-- Replaces the theme and restyles every widget and border of this context.
function Context:SetTheme(theme)
	self.theme = BuildTheme(theme)
	self:RefreshAll("theme")
end

-- Widgets and borders restyle through Apply(); released ones unregister.
function Context:Register(member)
	if self.members[member] then return end
	self.members[member] = true
	self.order[#self.order + 1] = member
end

--[[
A released member stays in order until half of order is released ones;
then one pass drops them all. Releasing many widgets costs no scan each.
]]
function Context:Unregister(member)
	if not self.members[member] then return end
	self.members[member] = nil
	self.stale = (self.stale or 0) + 1
	if self.stale * 2 > #self.order then self:Compact() end
end

-- Drops released members from order, keeping the rest in creation order.
function Context:Compact()
	local order, members, kept = self.order, self.members, {}
	for _, member in ipairs(order) do
		if members[member] and not kept[member] then kept[member] = true; kept[#kept + 1] = member end
	end
	for index = 1, #order do order[index] = kept[index] end
	self.stale = 0
end

-- In creation order, so a parent restyles before its children. In combat
-- lockdown it waits for the end of combat (see above).
function Context:RefreshAll(reason)
	if InCombatLockdown() then
		self.pendingRefresh = true
		FUI.deferred = FUI.deferred + 1
		if FUI.OnDeferred then FUI.OnDeferred(self, reason or "refresh") end
		return
	end
	self.pendingRefresh = nil
	-- Only with released members: a refresh with none allocates nothing.
	if (self.stale or 0) > 0 then self:Compact() end
	for _, member in ipairs(self.order) do member:Apply() end
end

-- A colour from a token name or a colour table; unknown tokens are an error
-- so typos show at once.
function Context:Color(token)
	if type(token) == "table" then return token end
	local color = self.theme.colors[token]
	if not color then error("FramesUI: unknown colour token " .. tostring(token), 2) end
	return color
end

function Context:ColorRGBA(token)
	local color = self:Color(token)
	return color[1], color[2], color[3], color[4] or 1
end

-- Font file, size and flags of a text style ("body", "h1", ...).
function Context:Font(style)
	local fonts = self.theme.fonts
	local spec = self.theme.text[style]
	local size = fonts[spec and spec.font or style] or fonts.body
	local face = fonts.faces[spec and spec.face or "regular"] or fonts.faces.regular
	return FUI:FontFile(face), size, fonts.flags
end

function Context:Spacing(key)
	if type(key) == "number" then return key end
	return self.theme.spacing[key] or 0
end

-- The drawn border size and one texel on a region (UIParent by default):
-- a nominal size (the theme's by default) rounded to whole physical pixels
-- per texel. scale: the region's effective scale, if the caller knows it.
-- A Box takes the result as its metrics (Box:SetMetrics).
function Context:BorderSize(region, nominal, scale)
	return FUI.Pieces.Metrics(region or UIParent, nominal or self.theme.border.size, scale)
end

--[[
The glow reach step (Box:SetGlowReach) nearest a glow size setting in UI
units (unit-frames' 4 to 32), for a border of this texel (BorderSize's
second value): a step reaches 11 x step - 3 texels, up to step
Pieces.MAX_GLOW_REACH. shortSide, the frame's shorter side in units, caps
it so the grown corners of one side never meet.
]]
function Context:GlowReach(size, texel, shortSide)
	local reach = math.max(1, math.min(FUI.Pieces.MAX_GLOW_REACH, math.floor((size / texel + 3) / 11 + 0.5)))
	if shortSide then reach = math.min(reach, FUI.Pieces.GlowReachCap(shortSide / texel)) end
	return reach
end

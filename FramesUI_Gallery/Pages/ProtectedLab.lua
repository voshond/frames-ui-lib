local _, ns = ...

--[[
The protected-frame lab: what FramesUI may do on a protected unit button in
combat. The lab button is a SecureUnitButtonTemplate on UIParent (a parent
of a protected frame turns protected too, so it stays off the gallery).
The probes run 1 second after combat starts and on "Run probes"; the
answers go to SavedVariables (FramesUIGalleryResults.lab, see
Gallery.SaveResults) and into the page's results box.

Target an enemy before the pull: UnitHealthPercent with a colour curve
returns a secret colour only while the target's health is restricted.
]]
local Lab = { results = {} }
ns.Gallery.lab = Lab

-- The curve's one colour: the secret result has a known value, so each
-- secret swatch has a plain twin. The swatches and glows sit on opaque
-- black, so a pixel is colour x alpha. A and B get SetAlpha(1) after the
-- colour (alpha 0.5), C and D the colour alone. The client keeps one alpha
-- per texture, the last call wins: A and B draw at 1, twice as strong as C
-- and D. If the two multiplied, all four would match. The glows G1 and G2
-- draw at opacity 1 and 0.5.
local R, G, B, A = 0.2, 0.6, 1, 0.5
local SWATCH_ALPHA = 1
local GLOW_OPACITIES = { 1, 0.5 }

local blockedCall -- the last ADDON_ACTION_BLOCKED / FORBIDDEN call

local function Describe(value)
	if issecretvalue(value) then return "secret" end
	if type(value) == "number" then return string.format("%.3f", value) end
	return tostring(value)
end

-- Runs `run`; returns why it failed (an error or a blocked call), or nil.
local function Failure(run)
	blockedCall = nil
	local ok, err = pcall(run)
	if not ok then return "error: " .. tostring(err) end
	if blockedCall then return "blocked: " .. tostring(blockedCall) end
end

local function Add(question, answer)
	Lab.results[#Lab.results + 1] = { question = question, answer = answer }
end

local function ProbeFrames()
	local button = Lab.button
	local made
	local failure = Failure(function() made = CreateFrame("Frame", nil, button) end)
	Add("CreateFrame, parent is the protected button",
		failure or (made and made:GetParent() == button and "allowed" or "dropped: no frame"))

	-- Levels alternate between two values, so every run changes the level.
	local function SetLevel(question, frame)
		local base = button:GetFrameLevel()
		if issecretvalue(base) then return Add(question, "level is secret") end
		local target = frame:GetFrameLevel() == base + 2 and base + 3 or base + 2
		failure = Failure(function() frame:SetFrameLevel(target) end)
		Add(question, failure or (frame:GetFrameLevel() == target and "allowed" or "dropped silently"))
	end
	SetLevel("SetFrameLevel, child made before combat", Lab.child)
	if made then SetLevel("SetFrameLevel, child made now", made) end
	SetLevel("SetFrameLevel, the protected button (control)", button)
end

-- Plain textures, set at build time and read back now.
local function ProbePlainAlpha()
	Add("GetAlpha on a plain texture after SetAlpha(0.5)", Describe(Lab.alphaProbe:GetAlpha()))
	Add("GetAlpha on plain swatch B, colour alpha 0.5 then SetAlpha(1)", Describe(Lab.plainSwatch:GetAlpha()))
	Add("GetAlpha on plain swatch D, colour alpha 0.5 alone", Describe(Lab.referenceSwatch:GetAlpha()))
end

-- The Box glow textures after Pieces.ApplyGlow set their opacity.
local function ProbeGlowAlpha(when)
	for index, box in ipairs(Lab.glows) do
		local _, glow = next(box.glows)
		Add(string.format("G%d glow GetAlpha (opacity %.1f), %s", index, GLOW_OPACITIES[index], when),
			glow and Describe(glow:GetAlpha()) or "no glow texture")
	end
end

local function ProbeColour()
	local unit = UnitExists("target") and "target" or "player"
	local color
	local failure = Failure(function() color = UnitHealthPercent(unit, false, Lab.curve) end)
	if failure or not color then
		Add("UnitHealthPercent with a colour curve", failure or "no result")
		return
	end
	local r, g, b, a = color:GetRGBA()
	local secret = issecretvalue(r) or issecretvalue(a)
	local input = secret and "" or " (input not secret: target an enemy in combat)"

	local swatch = Lab.secretSwatch
	failure = Failure(function() swatch:SetVertexColor(r, g, b, a) end)
	Add("SetVertexColor takes a secret curve result", (failure or "accepted") .. input)
	Lab.fullSwatch:SetVertexColor(r, g, b, a)
	local _, _, _, readAlpha = swatch:GetVertexColor()
	Add("GetVertexColor alpha after it", Describe(readAlpha))

	failure = Failure(function() swatch:SetAlpha(SWATCH_ALPHA) end)
	Add("SetAlpha(1) on a secret vertex alpha",
		(failure or "accepted: A should match B, C should match D") .. input)
	Add("GetAlpha after it", Describe(swatch:GetAlpha()))

	for index, box in ipairs(Lab.glows) do
		failure = Failure(function() box:SetGlowColor(r, g, b, a) end)
		Add("G" .. index .. " SetGlowColor takes it", (failure or "accepted") .. input)
	end
	ProbeGlowAlpha("after SetGlowColor")
end

local function ProbeScale()
	for _, entry in ipairs({ { "button", Lab.button }, { "child", Lab.child } }) do
		local name, frame = entry[1], entry[2]
		local ok, scale = pcall(frame.GetEffectiveScale, frame)
		Add("GetEffectiveScale, " .. name, ok and Describe(scale) or "error: " .. tostring(scale))
		local width = frame:GetWidth()
		Add("GetWidth, " .. name, Describe(width))
	end
end

function Lab.Run()
	Lab.results = {}
	Add("InCombatLockdown", tostring(InCombatLockdown()))
	if not Lab.button then
		Add("Lab button", "not made: open the page out of combat")
	else
		ProbeFrames()
		ProbePlainAlpha()
		ProbeGlowAlpha("accent token")
		ProbeColour()
		ProbeScale()
	end
	local lines = {}
	for index, result in ipairs(Lab.results) do lines[index] = result.question .. ": " .. result.answer end
	local entry = ns.Gallery.SaveResults("lab", lines)
	if Lab.box then Lab.box:ShowResults(entry) end
	print("FramesUI lab: results saved, /fui lab shows them")
end

-- The secure button and its non-protected child with the swatches and glows:
-- built out of combat only (CreateFrame with a Secure template is refused in it).
local function BuildButton(UI)
	if Lab.button or InCombatLockdown() then return end
	local button = CreateFrame("Button", "FramesUIGalleryLabButton", UIParent, "SecureUnitButtonTemplate")
	button:SetAttribute("unit", "player")
	button:SetSize(470, 60)
	button:SetPoint("TOP", UIParent, "CENTER", 0, -320)
	Lab.button = button

	local child = CreateFrame("Frame", nil, button)
	child:SetAllPoints()
	Lab.child = child
	local backdrop = child:CreateTexture(nil, "BACKGROUND")
	backdrop:SetColorTexture(0, 0, 0, 1)
	backdrop:SetAllPoints()
	-- Read back only, never shown.
	local probe = child:CreateTexture(nil, "ARTWORK")
	probe:SetColorTexture(1, 1, 1, 1)
	probe:SetAlpha(0.5)
	probe:Hide()
	Lab.alphaProbe = probe
	local function Swatch(x, label)
		local texture = child:CreateTexture(nil, "ARTWORK")
		texture:SetColorTexture(1, 1, 1, 1)
		texture:SetSize(60, 30)
		texture:SetPoint("LEFT", x, 0)
		local text = child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		text:SetText(label)
		text:SetPoint("CENTER", texture)
		return texture
	end
	Lab.secretSwatch = Swatch(15, "A")
	local plain = Swatch(85, "B")
	plain:SetVertexColor(R, G, B, A)
	plain:SetAlpha(SWATCH_ALPHA)
	Lab.plainSwatch = plain
	Lab.fullSwatch = Swatch(155, "C")
	local reference = Swatch(225, "D")
	reference:SetVertexColor(R, G, B, A)
	Lab.referenceSwatch = reference

	-- No fill and no shadow: only the line and the additive glow on black.
	Lab.glows = {}
	for index, opacity in ipairs(GLOW_OPACITIES) do
		local host = CreateFrame("Frame", nil, child)
		host:SetSize(50, 30)
		host:SetPoint("LEFT", 315 + (index - 1) * 80, 0)
		local box = UI:Box(host, { fill = false, shadow = false, instant = true })
		box:SetGlow(true, "accent", "outer", opacity)
		local text = child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		text:SetText("G" .. index)
		text:SetPoint("CENTER", host)
		Lab.glows[index] = box
	end

	local curve = C_CurveUtil.CreateColorCurve()
	curve:AddPoint(0, CreateColor(R, G, B, A))
	curve:AddPoint(1, CreateColor(R, G, B, A))
	Lab.curve = curve
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event, _, call)
	if event == "PLAYER_REGEN_DISABLED" then
		if Lab.box then C_Timer.After(1, Lab.Run) end
	else
		blockedCall = call or event
	end
end)

local function Build(UI, page)
	local title = UI:Heading(page, { text = "Protected-frame lab", level = 1 })
	title:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Text(page, {
		text = "Target an enemy and start combat: the probes run 1 second later. The lab button sits below this window.",
		style = "muted",
	})
	intro:SetPoint("TOPLEFT", title:GetFrame(), "BOTTOMLEFT", 0, -6)
	local swatches = UI:Text(page, {
		text = "On black, colour alpha 0.5: A secret colour then SetAlpha 1, B plain colour then SetAlpha 1, "
			.. "C secret colour alone, D plain colour alone. The last alpha call wins: A and B twice as strong as C and D. "
			.. "G1 and G2: Box glows at opacity 1 and 0.5.",
		style = "muted",
	})
	swatches:SetPoint("TOPLEFT", intro:GetFrame(), "BOTTOMLEFT", 0, -6)
	local run = UI:Button(page, { text = "Run probes", size = "sm", width = 120, onClick = function() Lab.Run() end })
	run:SetPoint("TOPLEFT", swatches:GetFrame(), "BOTTOMLEFT", 0, -12)

	local box = ns.Gallery.ResultsBox(UI, page, 560, 330)
	box:SetPoint("TOPLEFT", run:GetFrame(), "BOTTOMLEFT", 0, -12)
	box:ShowResults(FramesUIGalleryResults and FramesUIGalleryResults.lab)
	Lab.box = box

	BuildButton(UI)
	page:HookScript("OnShow", function()
		BuildButton(UI)
		if Lab.button and not InCombatLockdown() then Lab.button:Show() end
	end)
	page:HookScript("OnHide", function()
		if Lab.button and not InCombatLockdown() then Lab.button:Hide() end
	end)
end

ns.Gallery:AddPage("lab", "Lab", Build)

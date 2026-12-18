local _, ns = ...

--[[
The protected-frame lab: what FramesUI may do on a protected unit button in
combat. The lab button is a SecureUnitButtonTemplate on UIParent (a parent
of a protected frame turns protected too, so it stays off the gallery).
The probes run 1 second after combat starts and on "Run probes"; each
answer shows on the page and prints to chat ("FramesUI lab: ...").

Target an enemy before the pull: UnitHealthPercent with a colour curve
returns a secret colour only while the target's health is restricted.
]]
local Lab = { results = {} }
ns.Gallery.lab = Lab

-- The curve's one colour: the secret result has a known value, so swatch A
-- (secret, SetAlpha 0.5) can be compared with swatch B (plain, SetAlpha 0.5).
local R, G, B, A = 0.2, 0.6, 1, 0.5
local SWATCH_ALPHA = 0.5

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
	Add("SetAlpha on a secret vertex alpha",
		(failure or "accepted: A should match B, C is twice as strong") .. input)
	Add("GetAlpha after it", Describe(swatch:GetAlpha()))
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
		ProbeColour()
		ProbeScale()
	end
	for index, result in ipairs(Lab.results) do
		local row = Lab.rows[index]
		if row then row:SetText(result.question .. ": " .. result.answer) end
		print("FramesUI lab: " .. result.question .. ": " .. result.answer)
	end
	for index = #Lab.results + 1, #Lab.rows do Lab.rows[index]:SetText("") end
end

-- The secure button and its non-protected child with the swatches: built
-- out of combat only (CreateFrame with a Secure template is refused in it).
local function BuildButton()
	if Lab.button or InCombatLockdown() then return end
	local button = CreateFrame("Button", "FramesUIGalleryLabButton", UIParent, "SecureUnitButtonTemplate")
	button:SetAttribute("unit", "player")
	button:SetSize(240, 40)
	button:SetPoint("TOP", UIParent, "CENTER", 0, -320)
	Lab.button = button

	local child = CreateFrame("Frame", nil, button)
	child:SetAllPoints()
	Lab.child = child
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
	local plain = Swatch(90, "B")
	plain:SetVertexColor(R, G, B, A)
	plain:SetAlpha(SWATCH_ALPHA)
	Lab.fullSwatch = Swatch(165, "C")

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
		if Lab.rows then C_Timer.After(1, Lab.Run) end
	else
		blockedCall = call or event
	end
end)

local ROWS = 16

local function Build(UI, page)
	local title = UI:Heading(page, { text = "Protected-frame lab", level = 1 })
	title:SetPoint("TOPLEFT", 0, 0)
	local intro = UI:Text(page, {
		text = "Target an enemy and start combat: the probes run 1 second later. The lab button sits below this window.",
		style = "muted",
	})
	intro:SetPoint("TOPLEFT", title:GetFrame(), "BOTTOMLEFT", 0, -6)
	local swatches = UI:Text(page, {
		text = "Swatches: A secret colour with SetAlpha 0.5, B plain colour with SetAlpha 0.5, C secret colour alone.",
		style = "muted",
	})
	swatches:SetPoint("TOPLEFT", intro:GetFrame(), "BOTTOMLEFT", 0, -6)
	local run = UI:Button(page, { text = "Run probes", size = "sm", width = 120, onClick = function() Lab.Run() end })
	run:SetPoint("TOPLEFT", swatches:GetFrame(), "BOTTOMLEFT", 0, -12)

	Lab.rows = {}
	local previous = run:GetFrame()
	for index = 1, ROWS do
		local row = UI:Text(page, { text = "" })
		row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, index == 1 and -12 or -4)
		Lab.rows[index] = row
		previous = row:GetFrame()
	end

	BuildButton()
	page:HookScript("OnShow", function()
		BuildButton()
		if Lab.button and not InCombatLockdown() then Lab.button:Show() end
	end)
	page:HookScript("OnHide", function()
		if Lab.button and not InCombatLockdown() then Lab.button:Hide() end
	end)
end

ns.Gallery:AddPage("lab", "Lab", Build)

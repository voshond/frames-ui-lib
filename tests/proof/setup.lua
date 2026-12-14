--[[
wowproof setup: renders the mocked gallery to .proof/. Textures under
Interface\AddOns\ come from this repository, Blizzard's from the
Gethe/wow-ui-textures commit the test library pins (cached in .proof-art/).
]]
local WUT_DIR = dofile("tests/wut.lua")
package.path = "./tests/?.lua;./?.lua;./?/init.lua;" .. package.path

local Helpers = require("helpers")
local Proof = require("wowproof")
local MockState = require("wowproof.adapters.mock_state")
local Raster = require("wowproof.raster")
local BlizzardArt = require("wowproof.sources.wow_ui_textures")
local ClientFiles = require("wowproof.sources.wago_casc")
local AtlasTable = require("wowproof.sources.atlas_table")

local Mock = Helpers.Mock

local ADDON_PREFIX = "interface\\addons\\"
local TEXTURE_EXTENSIONS = { "", ".tga", ".png" }
local ART_DIR = os.getenv("FUI_PROOF_ART") or ".proof-art"
local ART_FETCH = os.getenv("FUI_PROOF_ART_FETCH") ~= "0"
local ART_REF = (function()
	local file = assert(io.open(WUT_DIR .. "/clientdata/forever.json"))
	local pin = file:read("*a")
	file:close()
	return assert(pin:match('"art"%s*:%s*{%s*"ref"%s*:%s*"(%x+)"'), "no art ref in clientdata/forever.json")
end)()

local FONT_DIR = "FramesUI/Fonts"
local FONT_FAMILY = "Roboto Condensed"
local FONT_WEIGHTS = { Regular = 400, Medium = 500, Bold = 700 }

local Setup = { Helpers = Helpers, ArtDir = ART_DIR, ArtRef = ART_REF }

local function GithubToken()
	local token = os.getenv("GITHUB_TOKEN") or os.getenv("GH_TOKEN")
	if token and token ~= "" then return token end
	local pipe = io.popen("gh auth token 2>/dev/null")
	if not pipe then return nil end
	local output = (pipe:read("*a") or ""):gsub("%s+$", "")
	pipe:close()
	return output ~= "" and output or nil
end

-- Atlases the library uses (regenerate with .wut/scripts/atlas_catalog.py --scan).
local ATLASES = dofile("tests/proof/atlases.lua")

local blizzardArt = BlizzardArt({
	ref = ART_REF, dir = ART_DIR, fetch = ART_FETCH, token = ART_FETCH and GithubToken() or nil,
})

Setup.clientFiles = ClientFiles({ build = ATLASES.build, dir = ART_DIR, fetch = ART_FETCH })

function Setup.Texture(path)
	if type(path) == "string" and path:lower():sub(1, #ADDON_PREFIX) == ADDON_PREFIX then
		local file = path:sub(#ADDON_PREFIX + 1):gsub("\\", "/")
		for _, extension in ipairs(TEXTURE_EXTENSIONS) do
			local candidate = file .. extension
			if Raster.Exists(candidate) then return candidate end
		end
		return nil
	end
	return blizzardArt(path) or Setup.clientFiles(path)
end

-- The library's fonts by weight; game fonts fall back to the default family.
function Setup.Font(path)
	local weight = type(path) == "string" and path:match("RobotoCondensed%-(%a+)%.ttf$")
	if weight then return FONT_FAMILY, FONT_WEIGHTS[weight] or 400 end
	return nil
end

-- The client tiles backdrop edges on OnSizeChanged; the mock never resolves
-- sizes, so the Compare page's backdrops are tiled from the laid-out rects.
local function BackdropGeometry(frame, width, height)
	return setmetatable({
		GetWidth = function() return width end,
		GetHeight = function() return height end,
		GetEffectiveScale = function() return frame:GetEffectiveScale() end,
		GetEdgeSize = function() return frame:GetEdgeSize() end,
	}, { __index = frame })
end

function Setup.Settle(layout)
	for _, frame in ipairs(Mock.objects) do
		local state = frame.__state
		local rect = state.backdrop and state.backdropSizeScript and layout:Rect(frame)
		if rect then
			local scale = layout:Scale(frame)
			local repeats = state.backdropRepeat
			BackdropTemplateMixin.SetupTextureCoordinates(BackdropGeometry(frame, rect.width / scale, rect.height / scale))
			state.backdropRepeat = repeats
		end
	end
end

function Setup.Proof()
	return Proof.New({
		adapter = MockState({
			isSecret = Mock.IsSecret,
			reveal = function(value) return value.secretValue end,
			objects = function() return Mock.objects end,
			globals = _G,
		}),
		outDir = os.getenv("FUI_PROOF_DIR") or ".proof",
		title = "FramesUI proof",
		settle = Setup.Settle,
		assets = {
			textures = Setup.Texture,
			atlases = AtlasTable(ATLASES.atlases),
			fonts = { dirs = { FONT_DIR }, family = Setup.Font, default = FONT_FAMILY, defaultWeight = 400 },
		},
	})
end

return Setup

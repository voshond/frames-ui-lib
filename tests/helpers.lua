-- Shared helpers for specs and proofs: a fresh mocked client with the
-- library, or the gallery, loaded.
local Mock = require("wowmock")
local Loader = require("wowmock.loader")

local Helpers = { Mock = Mock, Loader = Loader }

-- Client functions the mock leaves out. debugstack names the calling file
-- the way the client does, so the library finds its art.
Mock.Extend("FramesUI", {
	globals = { "SLASH_FRAMESUIGALLERY1" },
	install = function()
		_G.debugstack = function(level)
			local info = debug.getinfo((level or 1) + 1, "Sl")
			local source = info and info.source:gsub("^@", "") or "?"
			return string.format('[string "@Interface/AddOns/%s"]:%d: in main chunk', source, info and info.currentline or 0)
		end
		_G.GetPhysicalScreenSize = function() return 1920, 1080 end
		_G.GetTickTime = function() return 0.016 end
		_G.tinsert = table.insert
	end,
})

-- C_Texture.GetAtlasInfo knows the atlases the library and the gallery use
-- (tests/proof/atlases.lua), as the client does.
local ATLASES = dofile("tests/proof/atlases.lua").atlases

local function Install()
	Mock.Install()
	Mock.InstallUI()
	for name, atlas in pairs(ATLASES) do
		Mock.atlasInfo[name] = {
			width = atlas.width, height = atlas.height, uv = { atlas.left, atlas.right, atlas.top, atlas.bottom },
		}
	end
end

-- The library alone, loaded as an addon named `host` would embed it.
function Helpers.LoadLibrary()
	Install()
	Loader.LoadToc("tests/fixtures/Host/Host.toc", "Host")
	local FUI = LibStub("FramesUI-1.0")
	FUI.motion = false
	return FUI
end

-- The gallery addon with its embedded library. Returns its namespace
-- ({ UI, Gallery }).
function Helpers.LoadGallery()
	Install()
	local ns = Loader.LoadToc("FramesUI_Gallery/FramesUI_Gallery.toc", "FramesUI_Gallery")
	LibStub("FramesUI-1.0").motion = false
	return ns
end

-- Every texture region created on a frame (in creation order).
function Helpers.Textures(frame)
	local textures = {}
	for _, object in ipairs(Mock.objects) do
		if object.__type == "Texture" and object:GetParent() == frame then textures[#textures + 1] = object end
	end
	return textures
end

function Helpers.ReadFile(path)
	local file = assert(io.open(path, "rb"))
	local bytes = file:read("*a")
	file:close()
	return bytes
end

return Helpers

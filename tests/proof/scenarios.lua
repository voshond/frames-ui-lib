local Helpers = require("helpers")

-- The mock's screen is 1080 pixels tall (tests/helpers.lua), so at this
-- scale one proof pixel is one screen pixel, and the border's texels land on
-- whole pixels as in the client.
local SCALE = 1080 / 768

-- A gallery page on a dark backdrop, in a theme preset.
local function Page(key, preset)
	return function()
		local ns = Helpers.LoadGallery()
		if preset then ns.UI:SetTheme({ preset = preset }) end
		ns.Gallery:Show(key)
		return ns.Gallery.window:GetFrame()
	end
end

return {
	{ name = "gallery-pieces", build = Page("pieces"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-compare", build = Page("compare"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-components", build = Page("components"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-sketch", build = Page("sketch"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-sketch-gold", build = Page("sketch", "gold"), options = { pad = 24, scale = SCALE } },
	{ name = "gallery-components-gold", build = Page("components", "gold"), options = { pad = 24, scale = SCALE } },
}

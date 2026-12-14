local Helpers = require("helpers")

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
	{ name = "gallery-pieces", build = Page("pieces"), options = { pad = 24, scale = 1 } },
	{ name = "gallery-compare", build = Page("compare"), options = { pad = 24, scale = 1 } },
	{ name = "gallery-components", build = Page("components"), options = { pad = 24, scale = 1 } },
	{ name = "gallery-sketch", build = Page("sketch"), options = { pad = 24, scale = 1 } },
	{ name = "gallery-sketch-gold", build = Page("sketch", "gold"), options = { pad = 24, scale = 1 } },
	{ name = "gallery-components-gold", build = Page("components", "gold"), options = { pad = 24, scale = 1 } },
}

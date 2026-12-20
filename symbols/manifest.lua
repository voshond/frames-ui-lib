--[[
The symbols scripts/bake-symbols.lua bakes into FramesUI/Art/Symbols.tga.

Sources are Material Symbols Rounded, weight 700, filled (Apache 2.0). A
symbol's name is its Material name (fonts.google.com/icons). Other SVGs go
into symbols/svg/ by hand, under a name Material doesn't use. The bake
downloads a missing source into symbols/svg/; commit it with the art.

grow thickens a symbol by that many pixels at its native size (a 20 pixel
cell): Blizzard's yellow glyphs are about twice as heavy as Material's thin
strokes, so plus, check and chevrons grow. Solid symbols need none.

A finish is the look baked over every symbol, after Blizzard's yellow
glyphs (common-dropdown-icon-*, common-button-list-plus):
- top, bottom: the fill's gradient, from the top-left to the bottom-right
  (tilt: how far it leans from top to bottom towards the diagonal)
- light: the edge facing the top-left, half a pixel; edge: the edge facing
  the bottom-right
- shadow: the alpha of a hard black shadow, half a pixel down and right
]]
return {
	source = "https://unpkg.com/@material-symbols/svg-700@0.51.0/rounded/%s.svg",
	finishes = {
		{
			name = "gold",
			top = "ffd60a", bottom = "e98f00", tilt = 0.35,
			light = "ffee88", lightAlpha = 0.7,
			edge = "7a4a00", edgeAlpha = 0.8,
			shadow = 0.8,
		},
		-- White, for SetVertexColor: a theme colour with the same relief.
		{
			name = "plain",
			top = "ffffff", bottom = "c4c4c4", tilt = 0.35,
			light = "ffffff", lightAlpha = 0.7,
			edge = "5a5a5a", edgeAlpha = 0.8,
			shadow = 0.8,
		},
	},
	symbols = {
		{ "chevron_left", grow = 1 },
		{ "chevron_right", grow = 1 },
		{ "keyboard_arrow_down", grow = 1 },
		{ "keyboard_arrow_up", grow = 1 },
		{ "add", grow = 1 },
		{ "remove", grow = 1 },
		{ "check", grow = 1 },
		{ "close", grow = 1 },
		{ "search", grow = 0.25 },
		{ "filter_alt" },
		{ "sort", grow = 0.25 },
		{ "refresh", grow = 0.25 },
		{ "edit" },
		{ "delete" },
		{ "settings" },
		{ "info" },
		{ "warning" },
		{ "visibility" },
		{ "lock" },
		{ "lock_open" },
		{ "mail" },
		{ "paid" },
		{ "backpack" },
		{ "home" },
		{ "person" },
		{ "group" },
		{ "schedule" },
		{ "star" },
		{ "favorite" },
		{ "trophy" },
		{ "swords" },
		{ "shield" },
		-- A scroll bar's thumb, sliced into ends and a middle that stretches.
		{ "scroll_thumb" },
		-- The open and close chevron of platform-fe's feedback ribbon.
		{ "ribbon_chevron_left", grow = 0.5 },
		{ "ribbon_chevron_right", grow = 0.5 },
		{ "more_vert" },
		-- Lucide, see FramesUI/Art/Lucide-LICENSE.txt.
		{ "list_filter", grow = 0.4 },
		-- Lucide 0.469.0 at its stroke of 2, no grow, so every stroke is the
		-- same. lucide_ marks the ones whose names Material already has.
		{ "maximize_2" },
		{ "expand" },
		{ "minimize_2" },
		{ "shrink" },
		{ "x" },
		{ "navigation" },
		{ "navigation_2" },
		{ "locate" },
		{ "locate_fixed" },
		{ "crosshair" },
		{ "rotate_ccw" },
		{ "house" },
		{ "pin" },
		{ "pin_off" },
		{ "map_pin_plus" },
		{ "map_pin" },
		{ "flag" },
		{ "puzzle" },
		{ "blocks" },
		{ "layout_grid" },
		{ "ellipsis" },
		{ "lucide_settings" },
		{ "settings_2" },
		{ "sliders_horizontal" },
		{ "plus" },
		{ "minus" },
		{ "zoom_in" },
		{ "zoom_out" },
		{ "panel_right_close" },
		{ "panel_right_open" },
		{ "lucide_chevron_left" },
		{ "lucide_chevron_right" },
	},
}

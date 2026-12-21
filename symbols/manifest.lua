--[[
The symbols scripts/bake-symbols.lua bakes into FramesUI/Art/Symbols.tga.

Sources are Lucide icons (lucide.dev, ISC) from lucide-static 0.469.0, all
at Lucide's stroke of 2 and never grown, so every symbol has the same
stroke. A new symbol's name is its Lucide name with "_" for "-"; the bake
downloads a missing source into symbols/svg/, commit it with the art. The
first set keeps the names it had as Material symbols, so callers did not
change. Other SVGs go into symbols/svg/ by hand.

grow thickens a symbol by that many pixels at its native size (a 20 pixel
cell). Only shapes that are not Lucide icons use it.

A finish is the look baked over every symbol, after Blizzard's yellow
glyphs (common-dropdown-icon-*, common-button-list-plus):
- top, bottom: the fill's gradient, from the top-left to the bottom-right
  (tilt: how far it leans from top to bottom towards the diagonal)
- light: the edge facing the top-left, half a pixel; edge: the edge facing
  the bottom-right
- shadow: the alpha of a hard black shadow, half a pixel down and right
]]
return {
	source = "https://unpkg.com/lucide-static@0.469.0/icons/%s.svg",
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
		-- Lucide under the names they had as Material symbols (close is x,
		-- home is house, keyboard_arrow_down is chevron-down...).
		{ "chevron_left" },
		{ "chevron_right" },
		{ "keyboard_arrow_down" },
		{ "keyboard_arrow_up" },
		{ "add" },
		{ "remove" },
		{ "check" },
		{ "close" },
		{ "search" },
		{ "filter_alt" },
		{ "sort" },
		{ "refresh" },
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
		{ "list_filter" },
		-- lucide_ marks the names the set above already has.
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

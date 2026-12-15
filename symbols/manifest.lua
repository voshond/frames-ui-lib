--[[
The symbols scripts/bake-symbols.lua bakes into FramesUI/Art/Symbols.tga.

Sources are Material Symbols Rounded, weight 700, filled (Apache 2.0). A
symbol's name is its Material name (fonts.google.com/icons). Other SVGs go
into symbols/svg/ by hand, under a name Material doesn't use. The bake
downloads a missing source into symbols/svg/; commit it with the art.

grow thickens a symbol by that many texels of the bake (a cell is 40
texels, drawn at half size): Blizzard's yellow glyphs are about twice as
heavy as Material's thin strokes, so plus, check and chevrons grow. Solid
symbols need none.

A finish is the look baked over every symbol, after Blizzard's yellow
glyphs (common-dropdown-icon-*, common-button-list-plus):
- top, bottom: the fill's gradient, from the top-left to the bottom-right
  (tilt: how far it leans from top to bottom towards the diagonal)
- light: the edge facing the top-left, one texel; edge: the edge facing the
  bottom-right
- shadow: the alpha of a hard black shadow, one texel down and right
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
		{ "chevron_left", grow = 2 },
		{ "chevron_right", grow = 2 },
		{ "keyboard_arrow_down", grow = 2 },
		{ "keyboard_arrow_up", grow = 2 },
		{ "add", grow = 2 },
		{ "remove", grow = 2 },
		{ "check", grow = 2 },
		{ "close", grow = 2 },
		{ "search", grow = 0.5 },
		{ "filter_alt" },
		{ "sort", grow = 0.5 },
		{ "refresh", grow = 0.5 },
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
		-- The open and close chevron of platform-fe's feedback ribbon.
		{ "ribbon_chevron_left", grow = 1 },
		{ "ribbon_chevron_right", grow = 1 },
	},
}

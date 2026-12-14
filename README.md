# frames-ui-lib

FramesUI-1.0 is a UI component library for World of Warcraft Forever addons
(Interface 16001). Its look is the tooltip border the addons already use,
extended into a border system with sharp corners, T junctions, inverted
corners, rail ends and shadows. Components (text, buttons, checkboxes,
panels, dividers, icons) are drawn with it. Animation goes through
[Polymorph](https://github.com/noelcserepy/polymorph).

## Repository

```
FramesUI/            the library; the only folder an addon embeds
  lib.xml            load order for TOC-based addons
  files.txt          the same order, for addons that build from file lists
  Libs/              LibStub and Polymorph-1.0 (v0.1.0)
  Core/              library setup, theme, contexts, state, motion
  Art/               generated border art (Rails.tga, Shadows.tga, Atlas.lua)
  Border/            boxes, rails and loose pieces
  Components/        widgets
FramesUI_Gallery/    demo addon: /fui shows every piece and component
scripts/             generate-art.lua, install.sh, proof.sh, run-tests.sh
tests/               specs and proof scenarios (wow-ui-testing)
```

## Embedding

Copy `FramesUI/` into the addon, for example to `Libs/FramesUI/`, and load it
before the addon's own files:

```
## Interface: 16001
Libs\FramesUI\lib.xml
MyAddon.lua
```

Each addon makes its own context. The context holds the addon's theme, so
addons that embed the library never share colours:

```lua
local UI = LibStub("FramesUI-1.0"):New("MyAddon", { preset = "gold" })

local panel = UI:Panel(UIParent, { width = 360, height = 240, title = "Auctions" })
panel:SetPoint("CENTER")
local post = UI:Button(panel:GetContent(), { text = "Post", variant = "primary", onClick = Post })
post:SetPoint("BOTTOMRIGHT")
UI:SetTheme({ preset = "grey" })   -- restyles every widget of this context
```

LibStub keeps the newest copy when several addons embed the library. A
breaking API change needs a new major version (`FramesUI-2.0`).

## Border system

The border is made of 14-texel cells drawn at the border size (theme
`border.size`, default 12, the edge size the addons use today). A line sits
2.5 texels inside its cell, with a black halo of two texels on each side.

- The chamfered corners and every straight line come from the client's own
  `Interface\Tooltips\UI-Tooltip-Border`. The library uses Backdrop's texture
  coordinates and edge tiling, so a FramesUI box is the tooltip backdrop
  pixel for pixel, and no Blizzard art is in this repository.
- `scripts/generate-art.lua` draws the pieces Blizzard lacks, in the same cell
  format and line profile: sharp corners, inverted corners for tabs, rail
  ends (cap and fade), tees and crosses, and two shadow tiers (inner and
  outer).
- Tees and crosses are overlays. They go on top of a continuous line and turn
  it into a junction, so a rail that meets a box wall never cuts the wall.

```lua
UI:Box(frame, { corners = { tl = "chamfer", tr = "chamfer", bl = "join", br = "join" },
	open = { bottom = true }, fill = "panel", shadow = "inner" })        -- a tab
UI:Rail(frame, { axis = "h", from = { frame, "TOPLEFT", 0, -32 },
	to = { frame, "TOPRIGHT", 0, -32 }, ends = "tee", shadow = "inner" }) -- a header rail
UI:Piece(frame, { name = "cross.h3", at = { frame, "TOPLEFT", 80, -32 } })
```

The gallery's Sketch page builds a window with a tab, a segmented control and
a divider from these parts. See `FramesUI/Border/Box.lua` and
`FramesUI/Border/Rail.lua` for every option.

## Components

| Component | Constructor |
| --- | --- |
| Text, Heading, Paragraph | `UI:Text(parent, { text, style })`, `UI:Heading(parent, { text, level })`, `UI:Paragraph(parent, { text, width })` |
| Divider | `UI:Divider(parent, { ends = "fade", orientation })` |
| Panel | `UI:Panel(parent, { width, height, title })`, then `:GetContent()`, `:GetHeader()` |
| Button, IconButton | `UI:Button(parent, { text, variant, size, icon, onClick })`, `UI:IconButton(parent, { icon, tooltip })` |
| Checkbox | `UI:Checkbox(parent, { label, checked, onChange })` |
| Icon | `UI:Icon(parent, { texture, size, count, borderColor })` |

Widgets have hover, pressed, selected and disabled states. Colours come from
theme tokens (`FramesUI/Core/Theme.lua`), and the presets are `grey` and
`gold`.

Planned next: inputs, search, pills, tabs, segmented controls, windows,
sidebars, scroll lists, icon grids, menus, sliders, tooltips and dialogs.

## Development

```sh
luajit scripts/generate-art.lua    # rebuild FramesUI/Art after changing the generator
scripts/run-tests.sh               # specs (fetches wow-ui-testing into .wut/)
scripts/proof.sh                   # renders the gallery pages to .proof/index.html
scripts/install.sh --host arch     # installs FramesUI_Gallery into the Forever client on arch
```

The specs need LuaJIT. The proofs also need `rsvg-convert` and ImageMagick,
and download Blizzard art into `.proof-art/`. In game, `/fui` opens the
gallery, and `/fui compare` opens a page directly.

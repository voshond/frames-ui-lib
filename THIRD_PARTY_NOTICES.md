# Third-party notices

`FramesUI/Libs/` holds copies of these libraries:

| Library | Version | License | Source |
| --- | --- | --- | --- |
| Polymorph-1.0 | v0.1.0 | MIT, Copyright (c) 2026 noelcserepy (`FramesUI/Libs/Polymorph/LICENSE`) | https://github.com/noelcserepy/polymorph |
| LibStub | minor 2 | Public domain | https://www.wowace.com/projects/libstub |

`FramesUI/Fonts/` holds Roboto Condensed (Regular, Medium, Bold) under the SIL
Open Font License 1.1 (`FramesUI/Fonts/RobotoCondensed-OFL.txt`), copied from
unit-frames.

`FramesUI/Art/Symbols.tga` is baked from Material Symbols Rounded (weight 700,
filled) by Google, under the Apache License 2.0
(`FramesUI/Art/MaterialSymbols-LICENSE.txt`). The source SVGs are in
`symbols/svg/`, from `@material-symbols/svg-700` 0.51.0
(https://github.com/marella/material-symbols). `scripts/bake-symbols.lua`
adds a gradient, edges and a shadow to them.

The atlas also includes Lucide icons (https://lucide.dev): list-filter in
`symbols/svg/list_filter.svg`, and the map button set from `lucide-static`
0.469.0 in the other files of `symbols/svg/` whose manifest entries follow
it. See `FramesUI/Art/Lucide-LICENSE.txt` for the license. The bake thickens
list-filter's strokes, keeps the others at Lucide's stroke of 2 and adds
both finishes.

No Blizzard art is in this repository or used by the library. The border
copies the line profile of `Interface\Tooltips\UI-Tooltip-Border` with
generated art. The proof renderer downloads Blizzard art for the gallery's
comparison page and icons into the ignored `.proof-art/` folder.

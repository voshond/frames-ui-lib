# Third-party notices

`FramesUI/Libs/` holds copies of these libraries:

| Library | Version | License | Source |
| --- | --- | --- | --- |
| Polymorph-1.0 | v0.1.0 | MIT, Copyright (c) 2026 noelcserepy (`FramesUI/Libs/Polymorph/LICENSE`) | https://github.com/noelcserepy/polymorph |
| LibStub | minor 2 | Public domain | https://www.wowace.com/projects/libstub |

`FramesUI/Fonts/` holds Roboto Condensed (Regular, Medium, Bold) under the SIL
Open Font License 1.1 (`FramesUI/Fonts/RobotoCondensed-OFL.txt`), copied from
unit-frames.

`FramesUI/Art/Symbols.tga` is baked from Lucide icons (https://lucide.dev),
under the ISC License (`FramesUI/Art/Lucide-LICENSE.txt`). The source SVGs
are in `symbols/svg/`, from `lucide-static` 0.469.0; the first set keeps
the file names it had as Material symbols. `scripts/bake-symbols.lua` keeps
Lucide's stroke of 2 and adds a gradient, edges and a shadow to them.
`scroll_thumb.svg` is drawn by hand; `ribbon_chevron_*.svg` come from
platform-fe's feedback ribbon.

No Blizzard art is in this repository or used by the library. The border
copies the line profile of `Interface\Tooltips\UI-Tooltip-Border` with
generated art. The proof renderer downloads Blizzard art for the gallery's
comparison page and icons into the ignored `.proof-art/` folder.

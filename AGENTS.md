# Working on frames-ui-lib

- Primitives (lists, rails, halos, badges, bars, icons, diagrams), widget
  options, theme capability and performance fixes belong here. When an
  addon (MagicMap, AccountManager, unit-frames) needs one, add it here and
  the addon uses it. A composition only one addon uses (MagicMap's quest
  row) stays in that addon; the gallery may show it as an example.
- Target: WoW Forever 1.60.1, Interface 16001, Lua 5.1. API reference:
  Gethe/wow-ui-source, branch `forever`. Never invent API signatures or
  texture paths.
- Style: tabs, PascalCase modules and methods. Every library file starts with
  `local FUI = LibStub("FramesUI-1.0")` and `if not FUI.__building then return end`.
- Raise `MINOR` in `FramesUI/Core/Init.lua` with every change an embedding
  addon can see (a new component, option or method). With equal minors
  LibStub keeps the first copy loaded, so an addon with an older copy
  (AccountManager) hides the new one.
- New library files go into both `FramesUI/lib.xml` and `FramesUI/files.txt`,
  in the same order, before `Core/Finish.lua`. A spec checks this.
- The library adds no global except LibStub. The gallery may add its slash
  command and window name.
- Widgets follow the lifecycle in `FramesUI/Components/Widget.lua`: `OnCreate`
  builds once, `OnApply` and `ApplyState` must be safe to run again (theme
  changes call them), `Release` hides and unregisters.
- Components name theme tokens, never raw colours.
- Only `Core/Motion.lua` calls Polymorph. Every widget must look right with
  `FUI.motion = false`.
- Never commit Blizzard art. All border art, shadows and the glow come from
  `scripts/generate-art.lua`. After changing it, run it and commit the new
  `FramesUI/Art/` files; the art spec compares them byte for byte.
- Never use text characters as icons or graphical controls. This includes
  "x", "X" and "×" for close buttons, arrows for navigation and dots for menus.
  Reuse the existing control or baked icon. Use `closable = true` on a Panel,
  `UI:CornerClose` on a frame with a Box, or `UI:CloseButton` in a header.
- For a missing icon, add its name to `symbols/manifest.lua`. Run
  `luajit scripts/bake-symbols.lua` to fetch Material Symbols Rounded and
  bake the atlas. For other sources, first save the licensed SVG in
  `symbols/svg/` and record its license in `THIRD_PARTY_NOTICES.md`.
  Repeat the bake after changes to the script, manifest or SVGs. Commit the
  source SVGs and `FramesUI/Art/Symbols.*` with the change. The spec checks
  the manifest because renderer versions can shift texels.
- Border sizes are nominal: draw with `Pieces.Metrics` / `Box:GetMetrics()`,
  which round each texel to whole physical pixels. Never use
  `theme.border.size` as a drawn size.
- wowproof ignores texture `SetScale` and draws nine-slice margins unscaled.
  Build art from plain textures with texture coordinates. Regenerated art
  shows at once: wowproof names its cached conversions by content hash.
- Don't edit `FramesUI/Libs/` (vendored) or `.wut/` (fetched).
- Visual changes: run `scripts/proof.sh [names]` and look at the PNGs in
  `.proof/`. It is wow-ui-testing's render CLI: `--tree` writes the frame
  tree as text, `--debug` draws region borders and anchor points, `--at N`
  renders N seconds of mock time later, `--list` names the scenarios.
  Proof renders don't draw an EditBox's text; the client does.
- Make border textures with `Pieces.Texture(host, layer)`: layers marked
  `top` go on the host's overlay frame, above its content.
- Line art is sampled `NEAREST` (`Pieces.SetRail`): texels are whole pixels,
  and linear filtering let a tee's base line show through at the junction.
- Blizzard atlases the library uses go in `tests/proof/atlases.lua`
  (`python3 -B .wut/scripts/atlas_catalog.py --fetch --scan 'FramesUI/**/*.lua'
  'FramesUI_Gallery/**/*.lua' --output tests/proof/atlases.lua`).
- Icons of game things (items, spells, quests) use `UI:Icon` with its
  default chamfered border, in lists and menus too. No bare icon textures,
  and no `corners = "sharp"` unless asked.
- Measure text with `Widget.TextWidth`; `GetStringWidth` can be stale right
  after `SetFont`.

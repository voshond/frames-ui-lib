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
- Raise `MINOR` in `FramesUI/Core/Init.lua` with every change an addon can
  see (a new component, option or method). With equal minors LibStub keeps
  the first copy loaded, so an addon with an older embedded copy
  (AccountManager) hides the new one.
- The library is two addons: `FramesUI` (the core, loaded at login) and
  `FramesUI_Widgets` (load on demand, loaded by the first widget a context
  makes). Code that unit frames or other runtime frames need (Box, Rail,
  glow, CompactBorder) goes in the core; it never calls a widget. New core
  files go into `FramesUI/FramesUI.toc` before `Core/Finish.lua`, new
  widget files into `FramesUI_Widgets/FramesUI_Widgets.toc` between
  `Begin.lua` and `End.lua`. A spec checks this.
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
  `luajit scripts/bake-symbols.lua` to fetch it from Lucide (`lucide-static`
  0.469.0, stroke 2, never grown) and bake the atlas. Every symbol has
  Lucide's stroke: no filled icons. For other sources, first save the
  licensed SVG in `symbols/svg/` and record its license in
  `THIRD_PARTY_NOTICES.md`.
  Repeat the bake after changes to the script, manifest or SVGs. Commit the
  source SVGs and `FramesUI/Art/Symbols.*` with the change. The spec checks
  the manifest because renderer versions can shift texels.
- Border sizes are nominal: draw with `Pieces.Metrics` / `Box:GetMetrics()`,
  which round each texel to whole physical pixels. Never use
  `theme.border.size` as a drawn size.
- wowproof ignores texture `SetScale` and draws nine-slice margins unscaled.
  Build art from plain textures with texture coordinates. Regenerated art
  shows at once: wowproof names its cached conversions by content hash.
- Specs don't limit the cost of one-time work (creating, opening, settings
  changes): no call, texture or byte budgets. Only hot paths (a frame, a
  scroll step, a combat event) get a limit, a loose one from
  `tests/helpers.lua` (`Helpers.STEP_CALLS`). An unchanged Apply redraws
  nothing: no client call when the metrics are known. To measure a change,
  compare `scripts/performance-probe.lua` on two checkouts.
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

## Client checks

A check only the client can answer gets a gallery lab page that writes its
results as plain text lines. `Gallery.SaveResults(key, lines)` keeps them in
SavedVariables (`FramesUIGalleryResults[key] = { build, time, lines }`), and
`Gallery.ResultsBox` shows them read-only with a Copy button (it selects the
text for Ctrl+C). Agents read them on arch after a /reload or logout:

	ssh arch 'cat "/mnt/data02/Games/Faugus/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/WTF/Account/"*/SavedVariables/FramesUI_Gallery.lua'

Or the owner pastes the box's text. Ask for one of the two, never for chat
lines or screenshots. Proof renders draw no EditBox text, so check the box
in game.

## Protected frames and secret values

The gallery's lab page (`/fui lab`, `FramesUI_Gallery/Pages/ProtectedLab.lua`)
asks the client what FramesUI may do on a `SecureUnitButtonTemplate` button
in combat. Its probes run 1 second after combat starts; target an enemy so
the colour curve result is secret. Its results are `FramesUIGalleryResults.lab`
and the page's copy box (see Client checks).

Client answers: Forever 1.60.1.71427, December 2026, in combat with an enemy
targeted, UI scale 0.85.

- `CreateFrame` with the protected button as parent: allowed.
- `SetFrameLevel` on a non-protected child of the protected button: allowed,
  for a child made before combat and one made in it. Only the protected
  button itself is blocked (ADDON_ACTION_BLOCKED).
- `SetVertexColor` takes a secret curve result (`UnitHealthPercent` with a
  colour curve). `GetVertexColor` then reads its alpha back secret.
- `SetAlpha` on a texture with a secret vertex alpha: accepted, and
  `GetAlpha` then reads back secret.
- `GetEffectiveScale` and `GetWidth` stay readable on the button and its
  child (0.850, 240) while nothing secret sets a scale or size.

Alpha (Forever 1.60.1.71542, 2026-12-20): a texture has one alpha.
`SetVertexColor`'s alpha and `SetAlpha` write the same value and the last
call wins; they do not multiply. Up to MINOR 47, `Pieces.ApplyGlow` set the
opacity and then the vertex colour, so every Box, Rail and compact glow drew
at full strength (out of combat, the lab's 0.5 glow read 1.000). Since
v1.48.0 a token glow puts colour alpha x opacity into its vertex alpha, and
a raw (secret) glow colour got `SetAlpha(opacity)` after it (no arithmetic
on a secret). Since MINOR 52 the raw colour goes in as
`SetVertexColor(r, g, b, opacity)`: the same alpha in one call. The specs'
mock follows the client through `tests/helpers.lua`.

In combat with v1.48.0 (12:38, a Young Wolf targeted, lab on opaque black):

- `SetAlpha(0.5)` on a plain texture reads back 0.502, and so does a texture
  that only got `SetVertexColor(r, g, b, 0.5)`. Colour alpha 0.5 then
  `SetAlpha(1)` reads 1.000.
- `SetAlpha(1)` after a secret vertex alpha takes effect: swatches A
  (secret) and B (plain) both measure #3b9cf6; C and D (colour alpha 0.5
  alone) both measure #1d4e7b, half as strong.
- Box glows: G1 (opacity 1) reads 1.000 and G2 (0.5) reads 0.502 with the
  accent token. After `SetGlowColor` with the secret colour both read
  secret, and G2's glow measures about half of G1's (#0d1b29 against
  #15314a, through stream compression).
- BugGrabberDB: no FramesUI error; only the lab's expected
  ADDON_ACTION_BLOCKED on the protected button's `SetFrameLevel`.

So: never read a colour or alpha back and do arithmetic on it; keep colours
the library sets in its own state. The caller's overlay (`overlay = frame`
or `false`) and known metrics (`metrics`, `Box:SetMetrics`) are not needed
against taint: they save frames and scale reads per apply.

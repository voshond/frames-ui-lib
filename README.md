# frames-ui-lib

FramesUI-1.0 is a UI component library for World of Warcraft Forever addons
(Interface 16001). Its look is the tooltip border the addons already use,
extended into a border system with sharp corners, T junctions, inverted
corners, rail ends and shadows. Components (text, buttons, checkboxes,
panels, dividers, icons) are drawn with it. Animation goes through
[Polymorph](https://github.com/noelcserepy/polymorph).

## Repository

```
FramesUI/            the FramesUI addon: the library's core, loaded at login
  FramesUI.toc       its load order
  Libs/              LibStub and Polymorph-1.0 (v0.1.0)
  Core/              library setup, theme, contexts, state, motion
  Art/               generated art (Rails.tga, Shadows.tga, Fill.tga, Icons.tga, Atlas.lua)
                     and baked symbols (Symbols.tga, Symbols.lua)
  Fonts/             Roboto Condensed Regular, Medium and Bold (OFL)
  Border/            boxes, rails, loose pieces, compact borders
FramesUI_Widgets/    the load-on-demand addon with the widgets
  FramesUI_Widgets.toc
  Components/        widgets
FramesUI_Gallery/    demo addon: /fui shows every piece and component
symbols/             manifest.lua and the SVG sources of the baked symbols
scripts/             generate-art.lua, bake-symbols.lua, install.sh, proof.sh, run-tests.sh,
                     fetch-framesui.sh (addons copy it), release.sh,
                     package.sh (the release ZIP), performance-probe.lua
tests/               specs and proof scenarios (wow-ui-testing)
```

## Using FramesUI in an addon

FramesUI is two addons. The client loads and compiles them once, however
many addons use them:

- `FramesUI` is the core: Box, Rail, Piece, CompactBorder, glow, light,
  themes and contexts. It loads at login (about 5200 lines).
- `FramesUI_Widgets` is load on demand: every widget (Panel, Button, Text,
  Table and the rest, about 9500 lines). It loads the first time a context
  makes a widget, so it costs nothing at login for an addon that only draws
  borders.

To use it:

1. Declare the dependency in the TOC, and load nothing of FramesUI
   yourself:

   ```
   ## Interface: 16001
   ## Dependencies: FramesUI
   MyAddon.lua
   ```

2. Make a context as before. `UI:Box`, `UI:Rail`, `UI:Piece` and
   `UI:CompactBorder` need the core only. The first other name
   (`UI:Panel`, `UI:Button`, `UI:OpenMenu`) calls `FUI:LoadWidgets()`,
   which loads `FramesUI_Widgets` and then makes the widget. A client
   without it gets an error that names the addon.
3. Make widgets from settings windows, slash commands or other code that
   runs after login, not from the main chunk or `PLAYER_LOGIN`: that would
   load the widgets at login again. An addon may call
   `LibStub("FramesUI-1.0"):LoadWidgets()` itself, for example from its
   own load-on-demand settings part.
4. For specs and a dev client, copy `scripts/fetch-framesui.sh` into the
   addon's `scripts/` and write `.framesui-version` at its root: the
   release's full commit SHA with its tag as a comment. The script fetches
   `FramesUI/` and `FramesUI_Widgets/` into `.framesui/` (git-ignore it).
   Specs load `.framesui/FramesUI/FramesUI.toc` before the addon and load
   `.framesui/FramesUI_Widgets/FramesUI_Widgets.toc` when
   `C_AddOns.LoadAddOn("FramesUI_Widgets")` is called (see this
   repository's `tests/helpers.lua`). CI runs `bash scripts/fetch-framesui.sh
   --check` after the fetch.

   ```
   53d7dbeba16af41182f8327e6f8e58a4b16be197 # v1.52.0
   ```

5. Never load FramesUI from inside the addon's own folder. Players get it in
   one of two ways:

   - The addon's ZIP holds the folders `FramesUI` and `FramesUI_Widgets`
     beside its own, at the commit it pins. UnitFrames ships this way.
   - They install `FramesUI-v1.<MINOR>.<patch>.zip` from this repository's
     releases into `Interface/AddOns`.

   Two addons that ship it share one folder, and the one installed last
   wins. So check the MINOR: `LibStub("FramesUI-1.0").MINOR` can be older
   than the one the addon pins.

`FRAMES_UI_SRC=<frames-ui-lib checkout>` takes the commit from a local
repository, to try unreleased work.

### Older embedded copies

Releases before v1.53.0 were embedded: each addon loaded its own full copy
through `Libs\FramesUI\lib.xml`. Those copies keep working beside the
FramesUI addon, and LibStub keeps the newest (MINOR 53 and up):

- An older copy that loads after FramesUI loses: its files return at once,
  and its addon's widgets come from `FramesUI_Widgets` when it makes the
  first one. The client still compiles that copy, so switch the addon to
  the dependency.
- An older copy that loads before FramesUI made its own widgets. FramesUI
  takes over its classes and loads `FramesUI_Widgets` right after its own
  files (on its `ADDON_LOADED`), so no widget runs old methods on the new
  core. The widgets then load at login.

Releases are tagged `v1.<MINOR>.<patch>`: `1` is the major version of
`FramesUI-1.0`, `MINOR` the LibStub minor in `FramesUI/Core/Init.lua`.
`bash scripts/release.sh` tags the head of `main` and makes the GitHub
release with the installable ZIP; a change an addon can see raises `MINOR`
first. `bash scripts/package.sh <commit> <version> <directory>` builds the ZIP alone.

Each addon makes its own context. The context holds the addon's theme, so
addons never share colours:

```lua
local UI = LibStub("FramesUI-1.0"):New("MyAddon", { preset = "gold" })

local panel = UI:Panel(UIParent, { width = 360, height = 240, title = "Auctions" })
panel:SetPoint("CENTER")
local post = UI:Button(panel:GetContent(), { text = "Post", variant = "primary", onClick = Post })
post:SetPoint("BOTTOMRIGHT")
UI:SetTheme({ preset = "grey" })   -- restyles every widget of this context
```

A breaking API change needs a new major version (`FramesUI-2.0`).

## Border system

The border uses the cell format and line profile of Blizzard's
`Interface\Tooltips\UI-Tooltip-Border`: 14-texel cells, a one-texel line 2.5
texels inside the cell, and a black halo of alpha 136 then 51 on each side.
`scripts/generate-art.lua` draws every piece in that format with one flat
grey: chamfered and sharp corners, straight lines, inverted corners for tabs,
rail ends (cap and fade), tees and crosses, and two shadow tiers (inner and
outer). Blizzard's own cells bake brighter corners and grey bands into the
edges, which show as steps and stripes once pieces meet, so the library
doesn't use them.

- Like the tooltip border, a box can have a shiny top (`shine = true`): its top
  edge and top corners in 247 grey. Panels and buttons have it by default.
  Only the outermost top line shines: rails inside a box (a panel's header
  rail, a SplitPanel's rails) are regular. A horizontal rail still takes
  `shine = true` for a line that is a top edge itself.
- A tab's bottom corners are `"join"` (sharp) or `"joinChamfer"` (the chamfer's
  cut): the wall turns outwards into the header rail.
- A side tab has an open left (or right) edge, and its corners on that side
  turn along the wall it stands on. It overlaps the panel by one cell, the
  panel's wall column. Its `tl` corner is `"through"`: the top line runs on
  through the cell, as the panel's own top line. Its `bl` corner is
  `"joinChamfer"`, and the bottom line turns down into the panel's wall. The
  panel gives that cell to the tab: its `tr` corner is `false`, and
  `edgeStart = { right = tabHeight }` starts its wall under the tab. Alone,
  against the screen's edge, both corners on the open side are `"through"`.
  `box:SetShape` switches between the two shapes. A Button with
  `variant = "tab"` keeps the panel's fill and line in every state, so tab
  and panel read as one shape; give the panel no header row, or its rail
  hangs in the tab's open column.
- `halo = "outer"` keeps the line's black halo outside the box only. Buttons
  and checkboxes use it, so the halo never darkens a bright fill's edge.
- Each texel is drawn as a whole number of physical pixels. Theme `border.size`
  (default 12, the edge size of the addons' tooltip borders) is the nominal
  size: it gives one pixel per texel up to about 1.75 pixels per UI unit, and
  two on a 4K screen. The border redraws when the UI scale or resolution
  changes.
- A shadow or glow stops at its piece's edge where the line runs on, and the
  art itself continues past that edge, so pieces meet without a seam.
- Lines, rails, glows and inner shadows draw on an overlay frame 10 levels
  above their host, as unit-frames lifts its borders. A bar or icon inside a
  box never covers the border. The fill, wash and outer shadow stay under the
  host's content.
- `inset = true` adds a soft inner shadow under the line; buttons,
  checkboxes and fields have it. `bevel = true` shades the fill lighter at the
  top (off by default).
- `instant = true` makes colours, glow and light jump instead of animating,
  for unit frames. `SetColors`, `SetGlow`, `SetLight` and `SetShown` do
  nothing when nothing changes, so a frame can call them on every event.
- `thin = true` lets a box be shorter than two cells (about 17 to 27
  texels): its top and bottom corners overlap and draw the walls, so it has
  no side edges. A ProgressBar's track is one.
- `overlay = false` draws the lines on the host's own OVERLAY layer, with no
  overlay frame: one frame less per box, for hosts with no child frames (aura
  icons without a cooldown swipe). `UI:Icon` takes it too.
- Tees and crosses are overlays. They go on top of a continuous line and turn
  it into a junction, so a rail that meets a box wall never cuts the wall.

```lua
UI:Box(frame, { corners = { tl = "chamfer", tr = "chamfer", bl = "join", br = "join" },
	open = { bottom = true }, fill = "panel", shadow = "inner" })        -- a tab
UI:Rail(frame, { axis = "h", from = { frame, "TOPLEFT", 0, -32 },
	to = { frame, "TOPRIGHT", 0, -32 }, ends = "tee", shadow = "inner" }) -- a header rail
UI:Piece(frame, { name = "cross.h3", at = { frame, "TOPLEFT", 80, -32 } })

-- A side tab on a panel's right wall, and alone against the screen's edge.
local panel = UI:Box(drawer, { corners = { tr = false }, edgeStart = { right = 64 }, shadow = "outer" })
local tab = UI:Box(tabFrame, { corners = { tl = "through", bl = "joinChamfer" }, open = { left = true },
	shadow = "outer" })
tab:SetShape({ corners = { tl = "through", bl = "through" }, open = { left = true } })
```

The gallery's Sketch page builds a window with a tab, a segmented control and
a divider from these parts, and a drawer with a side tab, open and closed.
See `FramesUI/Border/Box.lua` and `FramesUI/Border/Rail.lua` for every
option.

## Components

| Component | Constructor |
| --- | --- |
| Text, Heading, Paragraph | `UI:Text(parent, { text, style })`, `UI:Heading(parent, { text, level })`, `UI:Paragraph(parent, { text, width })` |
| Divider | `UI:Divider(parent, { ends = "fade", orientation })` |
| Panel | `UI:Panel(parent, { width, height, title })`, then `:GetContent()`, `:GetHeader()` |
| Button, IconButton | `UI:Button(parent, { text, variant, size, icon, onClick })`, `UI:IconButton(parent, { icon, tooltip })` |
| ButtonSkin | `UI:ButtonSkin(TradeFrameTradeButton, { variant, size, height, width })`, then `:SetVariant(v)`, `:Release()`; a Button's look on an existing button (a UIPanelButtonTemplate). Its owner keeps its scripts, clicks, label, tooltip and other regions; only the stock art hides, and Release shows it again. Styling the same button again reuses its hooks and art |
| CloseButton, CornerClose | `UI:CloseButton(parent, { target })` (a small square), `UI:CornerClose(card, { target })` (cut into the card's top-right corner by rails); `closable = true` on a Panel picks one |
| Checkbox | `UI:Checkbox(parent, { label, checked, onChange })`, with Blizzard's addon-list tick (`checkmark-minimal`); `compact = true` (with `size`, `fill`) draws the box alone from four line pieces, without a Box, for list rows; `:SetChecked(value, silent)` |
| Icon | `UI:Icon(parent, { texture, size, count, borderColor, corners, tooltip })` (chamfered border by default; at least 20 units for the whole border), or `{ symbol, finish, color, border = false }` for a baked symbol; `tooltip` is `{ hyperlink }`, `{ itemID }`, `{ spellID }`, `{ title, text }` or a `function(tooltip, icon)`, shown in GameTooltip on hover (`tooltipAnchor`), then `:SetTooltip(spec)`; `compact = true` (with `size`, `borderSize`) draws the icon and four chamfered corners from line pieces, without a Box, for list rows |
| Badge | `UI:Badge(parent, { text, color, textColor, height, style })`, then `:SetText(text)` (resizes it, nothing more), `:SetColor(color, textColor)`; a small label on a bevelled fill with its corners cut by a pixel, as wide as its text: levels, counts, chain steps |
| ProgressBar | `UI:ProgressBar(parent, { width, value, max, color, segments, milestones, text, thin })`, then `:SetValue(value, max)`, `:GetValue()`, `:SetColor(color)`, `:SetText(text)`, `:SetSegments(n)`, `:SetMilestones(list)`; the Slider's track, thin (18 texels) unless it shows text, filled by Blizzard's raid health bar texture, tinted (no StatusBar); `segments` divides it, `milestones` marks values and lights them once reached |
| Input, SearchBox | `UI:Input(parent, { width, text, placeholder, onChange, onSubmit, onArrow, onEnter, onEscape })` (onEnter/onEscape returning false keep the field as it is), `UI:SearchBox(parent, { width, placeholder, scopes = { { value, label } }, scope, onChange, onScopeChange })`, then `:SetScope(v)`, `:GetScope()`; the scope picker is a compact Select in the field's right end, behind a divider |
| Select | `UI:Select(parent, { options, value, onChange, maxRows })`, or `multiple = true` with `values`; an option with `font = path` shows its label in that font (row and button), `texture = path` (tinted by `textureColor`) a strip of that art behind it, for media pickers; `bare = true` (no border of its own) and `anchor = frame` (the list hangs under it) for a Select inside another control |
| SelectionCard | `UI:SelectionCard(parent, { title, description, badges, width, contentHeight = 64, indicator, padding, onClick })`, then `:GetContent()`, `:SetTitle(t)`, `:SetDescription(t)`, `:SetBadges(list)`, `:SetSelected(b)`, `:SetEnabled(b)`; a card in a Button's box with a content frame for the caller's preview, a title row with Badges and a selection indicator, and an optional wrapped description |
| ChoiceGroup | `UI:ChoiceGroup(parent, { control = "button" \| "card", options = { { value, label, title, description, badges, icon, width, tooltip, disabled } }, value, multiple, values, columns, wrap, width, spacing, rowSpacing, card, button, onBind, onUnbind, onChange })`, then `:SetValue(v)`, `:GetValue()`, `:IsSelected(v)`, `:SetOptions(options)`, `:GetControl(v)`, `:GetControls()`, `:Rebind()`, `:SetEnabled(b)`; Buttons or SelectionCards in equal columns or wrapping rows, chosen by value |
| SegmentButton | `UI:SegmentButton(parent, { options, value, width, onChange })`, then `:SetValue(value)`, `:GetValue()` |
| Slider | `UI:Slider(parent, { label, min, max, step, value, width, format, tooltip, onChange })`, then `:SetValue(v)`, `:GetValue()`, `:SetRange(min, max)`, `:SetEnabled(b)`; a value field (Enter commits, Escape reverts) over a track that drags, clicks and takes the wheel |
| ColorSwatch | `UI:ColorSwatch(parent, { label, color = { r, g, b, a }, hasAlpha, tooltip, onChange })`, then `:SetColor(c)`, `:GetColor()`, `:SetEnabled(b)`, `:Close()` (puts away the picker it owns, keeping the colour); a click opens Blizzard's ColorPickerFrame (live changes, Cancel restores, one owner at a time) |
| NavList | `UI:NavList(parent, { items = { { id, text, header, depth, collapsed } }, value, rowHeight = 20, width, height, backing, onSelect, onToggle })`, then `:SetItems(items)`, `:Select(id)` (no callback; expands hidden parents), `:GetValue()`, `:SetCollapsed(id, collapsed)`, `:IsCollapsed(id)`; gold category headers on a rail with a halo, pinned while their section scrolls on an opaque `backing` (a fill token; the theme's background by default); items with deeper items get a chevron that collapses them; rows are reused as it scrolls |
| Toggle | `UI:Toggle(parent, { label, value, tooltip, onChange })`, then `:SetValue(v)`, `:GetValue()`, `:SetEnabled(b)`; a switch smaller than a SegmentButton, green on and red off, its knob sliding on the theme's spring |
| Tabs | `UI:Tabs(panel, { tabs = { { value, label } }, value, right, size, onChange })` on a Panel's header rail, as tall as a button of `size` |
| SplitPanel | `UI:SplitPanel(parent, { orientation, panes = { { key, size, min, max, fixed, padding } }, padding, railEnds, onResize })`, then `:GetPane(key)`, `:Split(key, opts)`, `:SetSizes(saved)`, `:SetPaneShown(key, shown)` (a hidden pane and its rail go away; the others take the room), `:IsPaneShown(key)`; a `fixed` pane's rails don't drag and only `SetSizes` sizes it |
| Table | [UI:Table](#virtual-tables) uses VirtualList rows with a fixed header, column menus and preferences. |
| VirtualList | `UI:VirtualList(parent, { width, height, rowTypes = { [type] = { height (a number or function(item, list)), header, highlight, create(row, list), bind(row, item, list) } }, items (`item.height` overrides), selected, onClick, onRightClick, onDoubleClick, onEnter, onLeave, onToggle })`, then `:SetItems(items)`, `:ScrollToItem(item)`, `:SetSelected(item)`, `:SetCollapsed(item, collapsed)`, `:RefreshItem(item)`, `:Rebind()`, `:GetRow(item)`; rows of the caller's own types, pooled per type, made only for what is in view; a row type's `toggle(row, item, list, collapsed)` hears its header fold |
| NavHeaderRow, NavItemRow | `UI:NavHeaderRow({ height, collapsible })` and `UI:NavItemRow({ height, check, onCheck(list, item, checked) })`: row types for a VirtualList in a NavList's look; items `{ text, badge, badgeColor, badgeTextColor, color, depth, checked }`. A header has its title, a Badge pill and a chevron that turns as it folds; an item is indented, with a badge and, with `check`, a compact Checkbox |
| ContextMenu | `UI:OpenMenu(items, { anchor, point, relativePoint, x, y })` (at the cursor without an anchor), `UI:CloseMenu()`, `UI:IsMenuOpen()`, `UI:AttachMenu(target, items)` (a right click on a widget or frame; items may be a `function(target)`); items `{ text, icon, checked, disabled, isTitle, separator, submenu, onClick(item, menu), keepOpen, tooltip }` |
| Diagram | `UI:Diagram(parent, { width, height, minZoom, maxZoom, padding, unit, selected, box, lineSize, onNodeClick, onNodeEnter, onNodeLeave, onZoom })`, then `:SetGraph({ nodes = { { id, x, y, width, height, text, selected } }, links = { { from, to, color } } }, { create(frame), bind(frame, node) }, { fit, focus })`, `:SetZoom(zoom)`, `:GetZoom()`, `:CenterOn(id)`, `:Fit()`, `:ScrollTo(x, y)`, `:GetNodeFrame(id)`, `:Rebind()`, `:SetSelected(id)`, `:GetSelected()`; a canvas of boxed nodes joined by border lines with an even shadow, that pans and zooms |
| ScrollArea | `UI:ScrollArea(parent, { width, height, onScroll })`, then `:GetContent()`, `:Fit(widget)` or `:SetContentHeight(height)`, `:ScrollTo(offset)`; its bar is a darker gutter with arrow steppers, a rail and a three-sliced thumb |
| TextBox | `UI:TextBox(parent, { width, height, text, placeholder, maxLetters, onChange })`, several lines that scroll |
| List | `UI:List(parent, { style = "number" \| "bullet" \| "check", items, width, onChange })` |
| Modal | `UI:Modal(UIParent, { title, text, primary = { text, onClick }, secondary, onClose })`, then `:Open()` |
| DragHandle, ResizeGrip | `UI:DragHandle(parent, { target })` moves `target`, `UI:ResizeGrip(parent, { target, minWidth, minHeight, maxWidth, maxHeight, onResize(grip, width, height) })` sizes it (any frame) |

Form controls are a stack of three parts, as shadcn's FormLabel,
FormDescription and FormMessage: the `label` (small, medium weight, muted),
the control, and the subtext (`description`: smaller, muted, wrapped at the
control's width). Input, SearchBox, TextBox and Select put the label above the
field and the subtext under it: the widget's frame holds all three and
`widget.control` is the field (`form = false` leaves a field bare, for one
inside another widget). The Slider puts the subtext under its track.
Checkbox, Toggle and ColorSwatch keep the label beside them and put the
subtext under the label, lined up with it, in a column `width` wide (240 by
default). `:SetError(text)` (or `error = text`) turns the control's border to
the danger colour and shows the text in red in place of the description;
`:SetError(nil)` puts the description back. Disabled, a control greys out and
its label and subtext dim but stay readable. Every widget is as tall as what
it shows. `width` is only where a form control starts: sized from outside
(`:SetWidth`, `:SetSize`, two anchors), its field, trigger, track and subtext
follow the frame.

Text uses Roboto Condensed, as unit-frames does: Bold for titles and headings,
Medium for labels and buttons, Regular for body text. Theme `fonts.faces` takes
another file in `FramesUI/Fonts/` or a game font path.

Widgets have hover, pressed, selected and disabled states. Colours come from
theme tokens (`FramesUI/Core/Theme.lua`), and the presets are `grey`, `gold`
and `bagsmith` (after BagSmith's warm charcoal and amber).

The highlights follow unit-frames. The mouseover wash lightens a hovered
button, checkbox or icon (`highlight = true`) inside the border's inset. The
glow follows the border's chamfers and joins. A selected button glows in the
accent colour. Boxes, rails and bordered widgets accept
`SetGlow(shown, token, side, opacity)`. The side is `"outer"` by default,
`"inner"` or `"both"`. Inside a horizontal rail means below it. Inside a
vertical rail means to its right. Opacity ranges from 0 to 1 and defaults
to `theme.glow.opacity`. The colour's alpha multiplies it. The border's
`halo` option still controls the dark ring independently.

Use `SetGlowMix(shown, token, inner, outer)` to set the two opacities
independently. For example, `SetGlowMix(true, "accent", 0.25, 1)` gives a
faint inner glow and a full outer glow. Calling `SetGlow` returns to the
single-opacity mode. The gallery page `/fui glow` compares the strengths and
has sliders for a custom combination.

For combat updates, create the box or rail with `instant = true` and call
`SetGlow(true, "accent", "inner", 0)` before combat. Keep the same side
and change the token or opacity to update only the texture tint. For mixed
strengths, call `SetGlowMix(true, "accent", 0, 0)` before combat and update
the token and strengths in combat.

Light runs inside a line, as inside Blizzard's chosen tabs:
`box:SetLight(true, token)` and `rail:SetLight(true, token)` draw light
radiating from each piece's inner side deep into the box (the shadow art's
`light` tier: a bright core at the line and a long, faint tail over most
of a cell), added in a colour token over the line's inner side. In a corner
the walls' light adds up and turns round. It follows chamfers and corners in
any orientation. On a box it leaves join and through corners out: the wall's
light narrows to a wedge over its last cell on a light foot
(`light.foot.<edge>.<end>` in the rail art) and hugs the line to its tip, so
a tab's light runs down its walls and fades at their foot. At a through
corner the foot starts where a chamfered join's would, one cell in, so it
fades before the line of the box the tab joins. Under a rail it falls below the line. The chosen tab of `Tabs` is
lit in `theme.tab.selected.light`.

Tabs sit on a Panel's header rail. The chosen tab has an open bottom: its
walls turn into the header rail through chamfered join corners, so it opens
into the panel. The other tabs stand on the rail, their walls meeting it in
T junctions (theme `tab`). Every tab fits its label, and the labels stay put
when a tab opens. A label in a font used for the first time measures 0 wide
until the next frame: Tabs, Button and SegmentButton then size again on
their next frame (and on OnShow), also inside a panel created already shown. `left` or `right` places them from the panel's edge. A Panel's
header runs between its top line and its header rail, so a title, tab
labels and buttons in it are centred between the lines.

Panels move and resize: `movable = true` drags the panel by its header (or
by the whole panel without one), and `resizable = true` adds a ResizeGrip in
the bottom-right corner, bounded by `minWidth`, `minHeight`, `maxWidth` and
`maxHeight`. `onResize` runs on every size change.

A Modal is a panel in the DIALOG strata with a close button and a bottom
section that holds its buttons on the right, the primary one last. The
section has no fill and no rail of its own, and the content's padding is
the only gap above the buttons. A button's click
closes the modal unless its `onClick` returns false, and Escape closes it.
It doesn't dim the screen. Where motion is on, it rises 16 units into place
as it fades in, and fades back down when it closes.

List items wrap at the list's width under their text, not under the number
or bullet. A check list's rows are Checkboxes; a Checkbox with a `width`
wraps its label. Every style starts its text at the same place: numbers and
bullets sit in a column as wide as a checkbox, with the checkbox's gap.

A SegmentButton is a rail with a muted border (theme `segment.rail`) split
into equal segments. An indicator in the accent colour sits on the chosen
segment and slides to the next one on a Polymorph spring
(`motion.slide`, the `stiff` preset). A click mid-slide turns it around
without a jump, and its overshoot stays inside the rail. An option can
carry `disabled = true`.

A SelectionCard is a Button's box (theme `buttons.default`): hover, pressed,
selected and disabled colour it as they colour a button, and a selected
card glows in the accent colour. Its content frame sits on top, inside the
padding, `contentHeight` tall (0 leaves it out). The caller draws a preview
in it; the card only sizes it and dims it while disabled. Preview widgets
should not take the mouse, or they eat the card's clicks. The title row
holds the title, the badges and the indicator: a Checkbox without a label,
ticked while selected, lit by the card's hover. The description wraps
under the row. A card never selects itself: a click calls `onClick`, and
its owner calls `SetSelected`.

A ChoiceGroup owns the choice and its controls. It keeps the chosen values
by each option's `value`: a click on a single group's option chooses it, a
click on a multiple group's option turns it on or off. `onChange(group,
value, option)` runs once per click that changed something, with a copy of
`{ [value] = true }` for a multiple group. `SetValue`, `SetOptions` and
`SetEnabled` never call it. A disabled group or option ignores clicks. A
value no option has stays chosen, so options can change around it. With
`columns`, the group's width splits into equal columns; without, each
control keeps its own width and the controls flow onto new rows at the
group's width (`wrap = false`: one row). Controls in a row stretch to the
row's tallest. The group lays out again when its frame is sized from
outside or a control resizes itself. `SetOptions` reuses controls by index
and hides the rest; a button whose icon or tooltip changes is made anew.
`onBind(group, control, option)` runs when a control starts showing an
option, and `onUnbind` before it shows another, hides or is released:
draw a card's preview in `onBind` and release it in `onUnbind`. Options
match by identity, so `SetOptions` with the same tables binds nothing
again; `Rebind()` binds every control again. Leave the controls'
`SetSelected`, `SetEnabled` and `Release` to the group. The gallery's
Choices page has six preset cards in three columns and rows of buttons
that wrap.

A ScrollArea scrolls what you put in `area:GetContent()`. The mouse wheel
eases it three lines at a time. A 4-unit bar on the right shows while the
content is taller than the area: drag its thumb, or click its track to move
a page. The content is as wide as the area, less the bar while it shows.
`area:Fit(list)` keeps the content as tall as a widget, so a List, a column
of Checkboxes or any other content scrolls. A scroll step costs the client
four calls: the content's height (twice), the offset and the thumb's point;
the arrows recolour only at the ends of the range. A ScrollArea draws no border,
because a scroll frame clips the border's overlay too: put a Box on a frame
around it, as the gallery's Windows page does.

A VirtualList makes only the rows in view, from row types the caller
defines: each type has a height, `create(row)` (once per pooled row) and
`bind(row, item)`. A height is a number or `function(item, list)`, and a
number in `item.height` wins over both. The list measures items on
`SetItems`, `RefreshItem` and `Rebind`, never on a scroll step; a row whose
height changed is resized and the rows below it move. Rows sit at fixed places in the scrolled content, so a
scroll step that brings no row in or out makes no client call. A row that
comes in takes the row that showed the same item last when that row is
free, binds only when its item changed, and is anchored again only when its
place changed. Items are matched by identity: `SetItems` with the same
tables binds nothing again. A header (`item.header`, or `header = true` on
its type) with `collapsed = true` hides the items after it up to the next
header of its `level` or less. A left click on a header turns it, after
`onToggle`, which can refuse by returning false. The list writes
`item.collapsed` on the caller's item.

A ContextMenu opens at the cursor or under an anchor, with submenus that
open on hover. A click outside, Escape or a choice closes it. Each context
has one menu: its frames and rows are made once and reused by every menu
after. Ticks and icons share one column left of the text: a ticked item
shows its tick, any other its icon, in an Icon's chamfered border. A
`checked` function is asked on every opening, and again after a
`keepOpen` click. Separators are rails, and a title stands on a rail with
a halo, as a NavList header.

NavList headers, NavHeaderRow items and menu titles accept `haloSide`.
The default `"center"` keeps the peak in the middle of the bottom line.
With `"left"` or `"right"`, the light peaks at that end and fades across
the full width. NavList and NavHeaderRow options can set the default for
their headers. An item can override it.

A Diagram is a canvas of node frames the caller lays out (x, y, width and
height in canvas units, y downwards) and binds; without a renderer it
shows `node.text`. Each node is a box (`frame.box`) in theme `diagram.node`:
normal, hover, and selected (the accent line and glow) for `SetSelected`'s
node and nodes with `selected = true`. Links are elbows: down from the
parent's bottom middle, across, and down into the child's top middle, and
a parent's children share the turn. They are the border's own line with
the same shadow on both sides; turns and branches are pieces of their own
(`turn.*`, `branch.*` in Rails.tga) with the same shadow, each arm in its
link's colour, and links meet the boxes in tees. The wheel scrolls,
Shift+wheel scrolls sideways, Ctrl+wheel zooms around the cursor, and a
drag on the background or a node pans; a press that dragged is no click.
`SetGraph` fits the whole graph into the pane, never past zoom 1 nor below
`minZoom`, and `focus` centres a node after. The canvas is scaled, so node
content zooms with it; once a zoom settles, nodes, boxes and links land
on whole pixels again by themselves. Like a ScrollArea it clips and
draws no border of its own.

A SplitPanel puts panes side by side (or top to bottom with `orientation =
"vertical"`) with a rail between each pair, which the user drags. A rail
lights up under the mouse (theme `split`) and takes the accent colour while
dragged, and a short bar on its middle marks the grip. A drag resizes only
the two panes beside it, each within its `min` and `max` (a width in a
horizontal split, a height in a vertical one). The pane without
a `size` takes the rest, so resizing the window only resizes that pane. A
double click on a rail puts the default sizes back. `onResize` gives the
sizes by key after a drag, ready for SavedVariables and `:SetSizes`.
`split:GetMinSize()` adds up the panes' mins, and `split:Bound(window)` keeps
a resizable window from shrinking below it, so no pane is ever crushed.
A caller's frame (a map) goes in a pane parented to `GetPane(key)`; a
pane's own `padding = 0` lets it run to the pane's edges. A ResizeGrip
sizes any frame and gives the size in `onResize`; call `Bound` after
making it.

A SplitPanel draws its own box, and its rails meet the box's walls in T
junctions. With `border = false` it draws none, and its rails tee into
lines that are already there: anchor it to a Panel's frame below the header
(`TOPLEFT` at `0, -header`), and the rails meet the header rail and the
walls. `split:Split(key, opts)` splits a pane again the same way, so a
column of panes inside a pane meets the outer rails. The gallery's Layout
page has both.

A Select shows up to `maxRows` rows (8) and scrolls the rest, and it opens
with the first chosen row in view. A TextBox scrolls in a ScrollArea: the
wheel moves it, the bar shows while the text is longer than the field, and
typing keeps the cursor in view.

The check, chevron, close, search, grip, resize and bullet glyphs come from
`Art/Icons.tga` (`FUI.Pieces.SetIcon(texture, name)`).

## Symbols

Symbols are icons baked into game art: `scripts/bake-symbols.lua` takes the
SVGs listed in `symbols/manifest.lua` (Material Symbols Rounded 700, filled)
and gives them the finish of Blizzard's yellow glyphs
(`common-dropdown-icon-*`): a yellow to orange gradient, a light top-left
edge, a dark bottom-right edge and a hard one-texel shadow. Each symbol is
baked in every finish: `gold`, and `plain` (white, for a theme colour).

```lua
UI:Icon(parent, { symbol = "settings", size = 20, border = false })
UI:Icon(parent, { symbol = "settings", finish = "plain", color = "text", border = false })
UI:IconButton(parent, { symbol = "delete", tooltip = "Delete" })
FUI.Pieces.SetSymbol(texture, "paid", "gold")
```

A symbol's native size is 20 pixels. Its cell is baked at four times that
(80 texels), so round ends stay round when it is drawn larger, and it is
drawn with trilinear filtering. The glyph fills about 0.8 of the cell; the
rest is room for the shadow. `/fui symbols` shows every symbol beside Blizzard's glyphs.

To add one, put its Material name (fonts.google.com/icons, the Rounded
style) in the manifest and run the bake. It downloads the SVG into
`symbols/svg/`; commit it with the new art. `grow` thickens thin symbols
(chevrons, plus, check) to the weight of Blizzard's glyphs. The finishes are
data in the manifest too. The bake needs `rsvg-convert`, ImageMagick and
`curl`.

The outline symbols come from Lucide 0.469.0 (`lucide-static`), saved by
hand into `symbols/svg/` and baked at Lucide's stroke of 2 without `grow`,
so they all have the same stroke. A symbol's name is its Lucide name with
`_` for `-`: `list_filter`, `maximize_2`, `expand`, `minimize_2`, `shrink`,
`x`, `navigation`, `navigation_2`, `locate`, `locate_fixed`, `crosshair`,
`rotate_ccw`, `house`, `pin`, `pin_off`, `map_pin_plus`, `map_pin`, `flag`,
`puzzle`, `blocks`, `layout_grid`, `ellipsis`, `settings_2`,
`sliders_horizontal`, `plus`, `minus`, `zoom_in`, `zoom_out`,
`panel_right_close`, `panel_right_open`. Three names that Material already
has get a `lucide_` prefix: `lucide_settings`, `lucide_chevron_left` and
`lucide_chevron_right`.

```lua
UI:IconButton(parent, { symbol = "zoom_in", variant = "ghost", tooltip = "Zoom in" })
```

Planned next: sidebars and icon grids.

## Development

```sh
luajit scripts/generate-art.lua    # rebuild the border art after changing the generator
luajit scripts/bake-symbols.lua    # bake the symbols after changing symbols/manifest.lua
scripts/run-tests.sh               # specs (fetches wow-ui-testing into .wut/)
luajit scripts/performance-probe.lua  # bytes, client calls and objects per operation, in the mock (a report, no limits)
scripts/proof.sh                   # renders the gallery pages to .proof/index.html
scripts/proof.sh diamonds --tree   # one page, with its frame tree (wowproof's render CLI)
scripts/install.sh --host arch     # installs FramesUI_Gallery into the Forever client on arch
```

The specs need LuaJIT. The proofs also need ImageMagick, and download Blizzard art into `.proof-art/`. They render at 1080p pixels, so
one border texel is one proof pixel. In game, `/fui` opens the
gallery, and `/fui compare` opens a page directly.

## Virtual tables

Use `/fui tables` for the auction and roster examples. Restart the client after
you install this version so the client loads the new Lua file.

```lua
local grid = UI:Table(parent, {
	width = 520, height = 300, search = true, selection = "single",
	rows = auctions, key = function(row) return row.auctionID end,
	columns = {
		{ id = "icon", type = "icon", label = "", width = 40, fixed = true },
		{ id = "name", label = "Item", min = 100 },
		{ id = "price", label = "Price", type = "money", format = FormatCopper },
	},
	state = db.auctionTable,
	onState = function(_, state) db.auctionTable = state end,
	footer = function(count, rows) return count .. " of " .. #rows end,
})
grid:SetPoint("TOPLEFT")
```

The addon owns the row array. Give each row a unique, stable string or
number in `row.id` or supply `key(row)`. Use `SetRows(rows)` for a new array
and `Refresh()` after edits that affect order or filter membership.
Otherwise, `RefreshRow(key)` updates one row and the footer. Use
`SetLoading(true)` until the data arrives, then `SetLoading(false)`.
The footer accepts text or `function(visibleCount, rows, grid)`. The count
includes all matches, even outside the viewport.

The table defaults to no border or padding. Use `bordered = true` for a Box
with `corners = "chamfer"` or `"sharp"`. The bordered table uses rails
between its search, header, rows and footer. The search field uses `SearchBox` with `bare = true`
to keep the input fill inside the shared border. Set `header`, `columnLines` or
`hover` to false to disable them. Set `rowLines`, `stripes` or `search` to
true to enable them. Density options are `compact`, `normal` and
`comfortable` for 22, 28 and 36 units per row.

Each column needs a unique string `id`. Set `label` and an optional header
`icon`. The table reads `row[id]` or `value(row)` and sorts the raw values.
Use `format(value, row)` for display text. Set `align` to `LEFT`, `CENTER`
or `RIGHT`. Numbers and money align right. The icon type centers a UI:Icon.
For custom cells, `create(cell, UI)` returns a widget once per pooled cell.
The table stores it in `cell.widget` and calls its Release method on teardown.
Use `bind(cell, value, row, grid)` to replace all row data on each reuse.

Specify `width`, `min` and `max` in UI units. Leave room for all minima and
the scrollbar. Use `fixed = true` with a width for a constant size.
Use `resize = false` to disable the drag handle. Drag a rail to change
the width on release or double-click to fit the text of all matches.
The methods are `Resize(id, width)`, `AutoFit(id)` and `SetVisible(id, bool)`.
The table keeps at least one column visible.

Click a header to cycle sort order. Hold Shift to add a sort key.
Use `Sort(id, direction, append)` with `asc`, `desc` or `clear`.
Right-click a header or click its menu to filter, choose columns or reset.
Use `SetSearch(text)` to search display text across columns, except those
with `searchable = false`. Use `SetFilter(id, filter)` for each condition.
All conditions must match. A nil filter clears one condition.
`ClearFilters()` clears all conditions and the search.

| Column type | Filter |
|---|---|
| text, the default | `{ text = "ore", mode = "contains" }`, also `equals` or `starts` |
| number, money, date | `{ min = 1, max = 10 }` with either bound optional and inclusive. Use copper or numeric timestamps. |
| boolean | `true` or `false` |
| category | A set such as `{ Tank = true, Healer = true }` |
| custom | Supply `predicate(value, filter, row)`. The editor supplies text. |

Use `GetState()` and `RestoreState(state)` for snapshots of widths, hidden
columns, sort keys, search and filters. Store only serializable filter
values. The table calls `onState(grid, snapshot)` after changes.
Selection defaults to off. Use `selection = "single"` or `"multiple"`.
`Select(key)` toggles a key. `onSelect(grid, keys)` receives a copy of
the key set. Row callbacks `onClick`, `onRightClick` and `onDoubleClick`
receive the grid, source row and pooled row button.

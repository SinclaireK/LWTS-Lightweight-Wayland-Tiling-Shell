# LWTS widget catalog (agents read this BEFORE building any UI)

Style: Nothing look, LWTS structure. Colours only from `Theme.*` (palettes `nothing-dark` / `nothing-light` by default), never hex.
Fonts: UI `Theme.font` (Inter), labels/buttons/captions `Theme.label` (Martian Mono, CAPS), numerals only `Theme.dot` (Ndot57Caps community copy, local only, no licence; free fallback "LWTS Dot" = Handjet static, >= 13 px).
Colour: monochrome; "on" = `Theme.accent` (= text: white on dark / black on light) with `Theme.accentInk` contents; palette accent = `Theme.mark`, only dots / toggle on / unread; focus = `Theme.ring` (soft grey); red = `Theme.red`, alerts only. Weights: `font.variableAxes: Theme.ax(w)` next to every `font.weight: Theme.w*`. Drop menus = `UiMacRow` (22 px, CAPS tSecond). Full list: `~/Projects/LWTS/ai/LWTS-design-spec.md` section 9.
Surfaces: glass (transparency = glass, user returned it 2026-11-09; was solid in the first Nothing pass), NO grey plates: controls/tiles/rows are 1 px outlines (`Theme.edge` = text 24%), list groups = hairlines (`Theme.line`); fill only on hover (`Theme.fillHover`) or a solid accent plate when on.
Brand reference (community, from Nothing Brand Guidelines): https://nothing.wiki/nothing/brand_reference - black #000, white #fff, Window Grey #B1B3B3, N-Grey #F2F2EE, red #D71920 (OS) / #C8102E, yellow #FFC700, blue #002F6C; mono + dot text tracking 0; headlines sentence case, tight (-2%), never caps; no colour fills, shadows or gradients on graphics; dot-matrix font = names/numerals only.
NOT Material/Google: no filled circles, no pill buttons, no Material icons, no filled plates for "on". ON = white outline + the red dot (tiles) / red knob (toggles). Separators = dotted rules (`UiDotLine`).
Icons: Phosphor Light (`Theme.icons`), Fill only for an active state.
Text: bar / placeholders / statuses / captions / buttons = `Theme.label` CAPS; body = `Theme.font`.
Motion: crisp, no overshoot (`Motion.dropCurve`); dots switch on/off, never half-lit.
Shape: controls are 6 px rectangles via `Theme.radiusCtl` (0 on the square preset), no pills; plates `Theme.radius`, cards `Theme.radiusCard`, rows/fields `Theme.radiusInner`.

RULE: a toggle, button, chip, segment, slider, meter, caption, title or big number is ALWAYS one of the widgets below.
Missing one? Add it to `widgets/` as `Ui<Name>.qml`, add it here, then use it. No inline copies, no local `component` look-alikes.
Changed a widget's API or look? Update this file in the same step. Import: `import qs.widgets` (files in widgets/ need none).

## Controls
- `UiToggle` - On/Off switch (6 px track + sliding square-ish knob). `on`, `focusedChip` (keys), `onClicked`. 32x24 hit, 16 px track.
  `UiToggle { on: Prefs.get("x", false); onClicked: Prefs.set("x", !on) }`
- `UiButton` - button / chip, mono caps text, accent plate when `on`. `text`, `on`, `focusedChip`, `flat` (no fill at rest), `padX` (14), `led` (-1 none, 0 dim dot, 1 red dot + red text: a state such as MUTE). Hover fill, press fill (`Theme.edge`). 22 px high.
  `UiButton { text: "Apply"; onClicked: doIt() }`
- `UiSegmented` - the whole segmented control: outlined track + one accent pill gliding to the pick (Settings look). `options` [[id,"Label"],..], `current`, `picked(id)`. Use for every 2-5 way switch (Settings still has its own copy of this inside `choice`; migrate when touched).
  `UiSegmented { options: [["a","One"],["b","Two"]]; current: x; onPicked: id => x = id }`
- `UiTextTabs` - text tabs inside a card header: mono caps words, picked one bright with a short accent bar gliding under it, rest dim (hover brightens). `options`, `current`, `picked(id)`. Used by the Sound picture (OUTPUT  INPUT).
- `UiPopButton` - Mac pop-up button (value + ⇅, no plate at rest, hover plate + outline, press fill). `text`, `clicked()`; owner opens the menu (`win.popMenu(btn, row)`).
- `UiSeg` - one segment of a joined control (owner draws the container + sliding accent pill, see SettingsNew "choice"). `text`, `on`, `focusedChip`.
- `Slider` - dot track (accent dots), thumb on hover/drag. `value` 0..1, signal `moved(v)`; wheel steps 5%.
  `Slider { value: Audio.volume; onMoved: v => Audio.setVolume(v) }`
- `KnoblessSlider` - Settings slider, dots, value text on the right. `value`, `steps` or `from/to/stepSize`, `unit`/`format`, `moved(v)`, `stepBy(d)`. Motion: value digits roll (UiRollNum in the UI font), dot track lights in a wave; neither while dragged.
- `ListRow` - list row: icon, title, optional sub-line, trail. 28 px (38 with sub). `act` / `alt` signals. Drop panels use `led: true`: lit LED dot = current / connected (no icon, no tint plate), mono caps trail, `meter` 0..1 = 5-dot battery before the trail.
- `Tile` - quick-settings tile (compact icon / wide icon+name+status); `on` = solid accent plate, status in mono caps, countdown in Handjet.
- `UiStripMap` - mouse scrollbar of niri's strip (bar centre): `cols` [{id, w, vis, foc}] -> one segment per column (focused solid, on screen dim, off screen outline); `pick(id)` on click / drag, `step(d)` on wheel.
- `UiCcModule` - Control Center module (`popups/ControlCenter.qml`, Mac layout x Nothing look; also the widget plates of the notification centre): quiet filled plate (`Theme.fill`, `radiusCtl`, no outline; hover `fillHover`, on `tint`; focus ring only). `icon` + `label` (+ `status`, `wide`) = tile (small: icon square over a mono caps label; wide: icon square + label + status); no icon = bare plate, children inside. `on` = accent icon square + red dot, `info`, `focused`, signals `act` / `alt` (right click).
- `UiMacHead` - Mac x Nothing dropdown title line: `title` + `value` in Handjet (UiTitle, `max(20, Theme.tTitle)`; `num` kept for callers, value is Handjet either way), `toggle` + `on` = UiToggle on the right, `act`, `focused`. Used by `popups/Mac*.qml`.
- `UiMacRow` - Mac x Nothing dropdown row (26 px, 34 with `sub`): `icon` (20 px square, accent when `active`; none = plain menu item like "Sound Settings…"), `title`, `sub`, `trail` (mono caps), `checked` (check mark), `meter` (4 dots), `danger`, `armed` (red "?" = click again), `focused`, `act` / `alt`.
- `InputField` (settings/components, `import "../settings/components"`) - one-line text field of a settings row: `value`, `placeholder`, `secret`, `validate(t)` -> error or "", `start()` (focus), `accepted(text)` on Enter, Esc / focus lost = back. Used by SettingsNew and the Mac window (overlays/MacSettings.qml).
- `UiKeyCombo` - recordable key combination (shortcuts, Switch layout, Caps Lock): caps row that is its own record button. `keys` [texts], `recording` (accent caps + red LED), `conflict` (red outline/text + red LED: taken or refused; owner shows the reason next to it), `off` (dimmed), `focused` (ring), `clicked()`. Hover/press like UiButton.
  `UiKeyCombo { keys: ["Mod", "T"]; recording: capt; onClicked: start() }`
- `UiIconButton` - icon-only button. `icon`, `on`, `big` (40 px accent plate: main action), `size` (30).
  `UiIconButton { icon: "play"; big: true; onClicked: Media.toggle() }`

## Display
- `UiDrawer` - Settings drawer (expander): 1 px outlined box, header = mono caps `title`, dim `value`, caret turning 90 deg; body unfolds by height inside the box (`Motion.fast`, `dropCurve`), dotted rule under the header. `open` (owner flips it on `act()`), `focused` (key cursor on the header), `live` (open or still folding: bind body models to it), `body` (the column; rows use `body.width`). Children = body rows (34 px simple rows, 54 px volume rows). Used by Sound: Apps playing sound, Hidden and off, Sounds by group.
  `UiDrawer { id: dr; title: "Hidden and off"; value: n; onAct: open = !open; Repeater { model: dr.live ? list : [] ... } }`
- `UiFoldRow` - drop-panel fold row: mono caps `text`, dim `value`, caret; `open`, `focused`, `act()`; the owner flips `open` (one block open at a time, see `concepts/panel-style.md`).
  `UiFoldRow { text: "Devices"; open: p.devs; onAct: p.devs = !p.devs }`
- `UiCycleRow` - pick one of N in one line (drop panels: audio output / input): caption, glyph, name, pager (dots <= 6, "3/9" beyond), chevron. `count`, `index`, `step(d)`; click / Enter / → next, right click / ← previous, wheel.
  `UiCycleRow { caption: "Output"; icon: "monitor"; text: name; count: n; index: i; onStep: d => pick(d) }`
- `UiBarHover` - the ONE hover / pressed / open plate of every bar item and dock icon (`Theme.radiusCtl`, `Theme.fillHover` / `Theme.tint`, `inset` 4 px top/bottom): first child of the item's MouseArea (or of a sized wrapper Item with `area: ma`, `inset: 0`, as the dock does); `open` keeps it lit while the item's panel is out / the dock app is focused. `UiStat` has it built in (`open` property).
- `UiDotBackdrop` - the style sheet's dot-matrix canvas (`Theme.dotMatrix`, 16 px step, `dotR`): put it as the FIRST child of a window / content area. Painted once. Used by Settings (page area only, the sidebar rail is flat `Theme.mantle`) and the grid lock screen.
- `UiChip` - quiet text switch (launcher): mono caps label, bright when `on`, dim when off; no box. `text`, `on`, `focusedChip`, `hint` (Alt letter shown while Alt held), `act()`, `details()` (right click).
- `UiKvRow` - quiet key/value row: dim `key` column, then `value` text OR a dot track (`track` 0..1, `trail`, `moved(v)`) OR custom children; `led`, `off` (muted: dim track + red MUTE), `timed` (dot-matrix numerals), `focusedRow`, `hint`, `act()`, `details()`.
- `UiHintBadge` - Alt-letter badge (accent square, same look as UiKvRow hint); `letter` ("" = hidden). Used by the POWER button and PowerList rows.
- `UiDotLine` - solid hairline separator (dots are gone, name kept). `color`, `strength`; set `width`.
- `UiBadge` - pixel status badge, Tiny5 at `Theme.pixelPx` (16, 32 at 4K). `text`, `tone` ("" | "alert"). UiKeyCap / UiHintBadge use the same pixel font.
- `DotMeter` - row of dots for a level. `value` 0..1, `count` (20) or `fit: width` (fills a width), `dotSize` (4), `gap` (3),
  `litColor` (Theme.text), `hot` threshold + `hotColor` (accent). Used by sliders, SysMon, OSD.
- `DotGraph` - history graph in dot-matrix columns (newest right). `series` / `series2` (0..1 arrays), `pitch` (6), `dot` (4), `hot` (0.9 = red). Fills its size.
  `DotGraph { Layout.fillWidth: true; Layout.fillHeight: true; series: Tasks.series("cpu") }`
- `UiNavItem` - rail item: `label`, `glyph`, `on` (outline), `link` (trailing arrow), `compact` (icon only), `clicked`. `UiSortHead` - sortable column header: `label`, `total`, `active` (red dot), `clicked`.
- `UiTable` - sortable table: header (`UiSortHead`) + scrolling rows, section rows `{hdr, count}`, picked row = outline. `columns` [{k,label,w,right,meter,mono,total,fmt,color,dot}], `rows`, `rowKey`, `sel`, `sortBy`, `sortRequested(key)`, `rowClicked(row)`, `pick(d)`.
- `UiTrimBar` - video dot timeline (clip library): dots, played part lit, rest dim, outside the kept range faint, red playhead; `trim` shows draggable in / out brackets. `duration`, `position`, `inMs`, `outMs` (ms); `seek(ms)`, `moveIn(ms)`, `moveOut(ms)`, `released()`.
- `UiComposeBar` - dotted bar split into parts (memory composition): `segments` [{v, a(opacity)}], `dotSize`, `gap`. Fills its width.
- `UiKindIcon` - app kind as a 7x7 dot glyph: `kind` (browser terminal game chat video music editor code files system office graphics network ai other), `dot`, `gap`, `color`, `faint`. Kind from `Kinds.ofProcess(name)` / `Kinds.ofEntry(entry)` (services/Kinds.qml; glyphs + rules in widgets/kinds.js).
- `UiRollNum` - rolling Handjet numerals for live values: every digit is a 0-9 reel rolling to the new value (`Motion.fit(220)`, OutCubic), other chars still; `text`, `size`, `color`, `family` (Theme.dot; Theme.font for slider values), `instant` (jump, e.g. while dragged); baseline set. Used by SoundView / MicView hero.
- `UiNum` - Handjet numerals (clock, levels). Set `font.pixelSize` (>= 13).
- `UiTitle` - headline: UI font Thin, 24 px: page / window titles.
- `UiCaption` - mono caps caption, 10 px, dim: group headers, section labels.
- `Icon` - Phosphor glyph. `name`, `fill`, `color`.
- `AppIcon` - app icon engine (tray, tray list, tiles, notifications, window switcher, ListRow iconSource, launcher rows, cast picker): `source`, `tray` (SystemTrayItem: NeedsAttention = red corner dot), `size`. Dot-matrix glyph (2 px pitch, 1 px dots; `ink`, `faint` props) in one ink that follows light/dark; baked red badge lights red dots. Shader widgets/appicon.frag(.qsb). `AppIcon { source: modelData.icon; tray: modelData; size: 16 }`

## Desktop widgets (engine: `services/Desk.qml`, `desktop/DeskHost.qml`, plan `~/Projects/LWTS/ai/plans.md`)
- `UiWidgetCard` - the frame of every desktop widget: glass plate + 1 px outline (`Theme.edge`), optional `caption` (UiCaption), children go into the padded body. `inst` (placement, set by the host), `awake` (the engine's gate: bind EVERY timer / process / SystemClock of a widget to it). Root of a widget file: `UiWidgetCard { ... }`; it is sized by the host (grid cells, `Desk.px(n)`). Widgets live in `desktop/` (built-in) or in a module (manifest `"widgets": "Widgets.qml"`, `defs` list).
  Rules: no looping animation, no polling faster than the data changes, shared data goes into `Desk` (one process for all copies), under Lite / fullscreen the engine stops you (`awake`).

- `UiMenu` - context menu (fills its parent surface; `ax` `ay` = where it opens). `items` = plain objects `{label, icon?, hint?, on? (LED), off?, sub?: [items], act?, keep?, sep?, ask?: {title, text?, accept(text)}}`; thin glass plates (32 px rows, 11 px mono caps, 236 px wide, optional `title` eyebrow; rare actions go into a "More" submenu), `{strip, tiles: true}` = 64 px tiles `{icon, label, image?, act, confirm?}` (`confirm`: first click arms "SURE?"), `strip` rows (36 px) = one row of icon buttons (`{strip: [{icon, off?, act?, ask?}]}`, Win11 style, left/right selects), `info` rows = plain text, hairlines, caret = submenu (opens right, flips left at the edge), `ask` = one-line name field. Keys up/down/left/right/Enter/Esc, hover selects; click outside / Esc / action / lost focus = `done()`. Used by the desktop menu (`Desk.menuItems`), meant for Desk icons, widgets, tray.
- `OptChip` - small outlined chip of the personalization drawer's bars (picker-only; a 24 px look-alike of `UiButton` with a key cursor). `text` (mono caps), `on` (solid accent), `ring` (keyboard cursor, 2 px), `hh` (height, 24), `clicked()`. Use `UiButton` anywhere else.
  `OptChip { text: "Soft"; on: Prefs.get("recolor", "off") === "soft"; ring: keyOnIt; onClicked: Look.setRecolor("soft") }`
- `WallGrid` (`launcher/WallGrid.qml`) - the wallpaper grid (drawer + Settings, when Reel | Grid = Grid) (Mac structure): groups (theme family / yours / live) of big 16:9 thumbnails, 4 columns, scrolls past `maxH`; current = white outline + red dot, cursor = 2 px `Theme.ring`. State in the picker (`pk.groups`, `pk.idx0`, `pk.isApplied`, `pk.gridHover/gridClick`); `vstep(i, d)` for Up / Down.
- `WallTools` (`launcher/WallTools.qml`) - wallpaper tools line, shared by the drawer and Settings > Wallpaper: Display chips (All | outputs, only with 2+ monitors = `Wallpaper.target`), Reel | Grid (Prefs `wall_view`), Add… (zenity -> copy into ~/Pictures/Wallpapers), Folder (xdg-open). `keyOn` + `key(k)`.
- `PersonalRows` (`launcher/PersonalRows.qml`, not in widgets/) - the Style tab of the drawer: sections in two columns, 36 px rows (label | `UiSegmented` / `KnoblessSlider` / HH:MM stepper), live + saved at once. Rows are data in `sections` (types `seg` `time` `sld` `tog`: get/set, val/move, on/setOn); `host` = the picker (Dots re-render). Keys via `key(e)` (up / down rows, left / right value, Enter / Space cycles or toggles). Add a setting = add one row object, never a new control.

## Not shared yet (do not copy them; migrate when touched)
AiChat `Pill`/`IconButton` (agents module frozen until the ACP rewrite), LockContent `Field`, PolkitDialog fields, NotifCard, Settings rows delegate.
- `UiKeyCap` - dim keycap (`k`): the key that does what its row does (Settings Layout inspector).

## Redesign 2026-12-09 (frozen spec: `ai/LWTS-design-spec.md`; this block wins over older "Nothing look" text above)
Look = macOS structure + thin Nothing character: Inter UI (weight 340, never 600/700), Martian Mono only for small caps labels / values / bar text, Handjet only for titles (26) and the hero numeral (56). Colours only `Theme.*` roles (base, surface0-2, overlay0-2, text, subtext0-1); accent ONLY for section marker dots, active sidebar dot, toggle on, focus ring, unread/active dots. Primary button inverted, max one per view.
- New: `UiRing`, `UiSlider` (the one slider), `UiRow` (the one row), `UiCard`, `UiCheck`, `UiRadio`, `UiProgress`, `UiField`, `UiSectionHead`, `UiTooltip`.
- Wrappers (do not extend, use the base): `Slider`, `KnoblessSlider` -> `UiSlider`; `ListRow`, `UiMacRow` -> `UiRow`.
- Restyled: `UiToggle`, `UiButton`, `UiSeg`, `UiSegmented`, `UiBadge`, `UiKeyCap`, `UiHintBadge`, `UiNavItem`, `UiChip`, `UiIconButton`, `UiPopButton`, `UiTextTabs`, `UiCaption`, `UiTitle`, `UiNum`, `UiDrawer`, `UiStat`, `UiCcModule` (QS tile), `Droplet` (flat joint, no fillets).
- Sizes/spacing: `Theme.sp*`, `Theme.h*`, `Theme.t*`; where to edit what: `ai/design/where-to-edit.md`.

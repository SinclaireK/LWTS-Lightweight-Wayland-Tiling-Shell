// Colours and fonts of the current theme, live: ~/.cache/themes/current.json is rewritten by theme.py.
// Geometry comes from Prefs (one rounding for everything); game mode turns every layer fully opaque.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  property var data: ({})
  function c(name, fallback) {
    const v = data.colors && data.colors[name];
    return v ? v["default"].color : fallback;
  }

  // palette
  property color surface: "#282828"   // glides to the new theme (see glide below)
  property color container: "#3c3836"   // glides to the new theme (see glide below)
  property color text: "#d4be98"   // glides to the new theme (see glide below)
  property color dim: "#a89984"   // glides to the new theme (see glide below)
  property color mark: "#d8a657"   // THE palette accent (spec): only dots, toggle on, unread; glides to the new theme (see glide below)
  readonly property color markFg: accentFg   // text on a mark fill
  readonly property color accent: text   // legacy "on" colour = monochrome (user 2026-12-09: colour only via `mark`, ~150 old call sites mean "on")
  readonly property color accentInk: base   // text on an `accent` (on) fill
  property color red: "#ea6962"   // glides to the new theme (see glide below)
  property color yellow: "#d8a657"   // glides to the new theme (see glide below)
  property color green: "#a9b665"   // glides to the new theme (see glide below)

  // Palette colours glide to the new theme instead of jumping (derived colours follow); the first load and game mode are instant.
  property bool _loaded: false
  ColorAnimation { id: g_surface; target: root; property: "surface"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_container; target: root; property: "container"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_text; target: root; property: "text"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_dim; target: root; property: "dim"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_accent; target: root; property: "mark"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_red; target: root; property: "red"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_yellow; target: root; property: "yellow"; duration: 380; easing.type: Easing.InOutQuad }
  ColorAnimation { id: g_green; target: root; property: "green"; duration: 380; easing.type: Easing.InOutQuad }
  function glide() {
    const instant = !_loaded || game;
    _loaded = true;
    g_surface.stop(); if (instant) root.surface = c("surface", "#282828"); else { g_surface.to = c("surface", "#282828"); g_surface.start() }
    g_container.stop(); if (instant) root.container = c("surface_container_high", "#3c3836"); else { g_container.to = c("surface_container_high", "#3c3836"); g_container.start() }
    g_text.stop(); if (instant) root.text = c("on_surface", "#d4be98"); else { g_text.to = c("on_surface", "#d4be98"); g_text.start() }
    g_dim.stop(); if (instant) root.dim = c("on_surface_variant", "#a89984"); else { g_dim.to = c("on_surface_variant", "#a89984"); g_dim.start() }
    g_accent.stop(); if (instant) root.mark = c("primary", "#d8a657"); else { g_accent.to = c("primary", "#d8a657"); g_accent.start() }
    g_red.stop(); if (instant) root.red = data.term ? data.term.red : "#ea6962"; else { g_red.to = data.term ? data.term.red : "#ea6962"; g_red.start() }
    g_yellow.stop(); if (instant) root.yellow = data.term ? data.term.yellow : "#d8a657"; else { g_yellow.to = data.term ? data.term.yellow : "#d8a657"; g_yellow.start() }
    g_green.stop(); if (instant) root.green = data.term ? data.term.green : "#a9b665"; else { g_green.to = data.term ? data.term.green : "#a9b665"; g_green.start() }
  }
  readonly property color line: Qt.rgba(text.r, text.g, text.b, 0.12)     // 1px borders
  // the 1px frame of a GLASS plate (fill surface @ opacityL0 + blur behind). A Rectangle border is not drawn over its own fill:
  // with `line` (alpha 0.12) the frame pixel let the blur through almost undimmed = a bright coloured ring (user 2026-12-01).
  // This is `line` already composited over the plate fill, so the frame is as opaque as the plate.
  readonly property color glassLine: onGlass(line, opacityL0)
  // colour `c` (with its own alpha) composited over the glass fill (surface at alpha fa): use for any border of a glass plate
  function onGlass(c, fa) {
    const la = c.a, a = 1 - (1 - la) * (1 - fa);
    const mix = (l, f) => a > 0 ? (l * la + f * fa * (1 - la)) / a : l;
    return Qt.rgba(mix(c.r, surface.r), mix(c.g, surface.g), mix(c.b, surface.b), a);
  }
  readonly property color tint: Qt.rgba(text.r, text.g, text.b, 0.14) // selection / "on" fill: grey (spec: accent only for dots, toggle on, focus ring)
  // controls are filled, not outlined: resting fill, hover fill, keyboard focus ring (borders only for focus)
  readonly property color fill: Qt.rgba(text.r, text.g, text.b, 0.07)
  readonly property color fillHover: Qt.rgba(text.r, text.g, text.b, 0.12)
  readonly property color ring: Qt.rgba(text.r, text.g, text.b, 0.45)   // focus ring: soft monochrome (user 2026-12-09: too much red)
  readonly property color edge: Qt.rgba(text.r, text.g, text.b, 0.24)   // Nothing: controls are outlined (1 px) on the black field, not grey-filled
  // focus ring on an accent-filled control: the accent pushed lighter (or darker if the accent is already light), never white
  readonly property color ringOnAccent: (accent.r * 0.299 + accent.g * 0.587 + accent.b * 0.114) > 0.6 ? Qt.darker(accent, 1.6) : Qt.lighter(accent, 1.6)

  // ---- LWTS ramp (spec 4): crust < mantle < base < surface0-2 < overlay0-2 < subtext0-1 < text-body < text, accent + accent-fg, success / warning / error.
  // Palettes with a [roles] table (neutral / warm / gruvbox / kanagawa, dark + light) supply every role (theme.py exports them as lw_<role>);
  // an old palette gets them derived from its background / foreground, so every theme works. Targets are read from `data`, not from the
  // gliding properties: a Behavior on a property that follows another animation would restart every frame.
  readonly property color _bg: c("surface", "#282828")
  readonly property color _fg: c("on_surface", "#d4be98")
  readonly property color _acc: c("primary", "#d8a657")
  function _mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
  function role(name, fallback) { return c("lw_" + name, fallback) }
  readonly property bool ramp: !!(data.colors && data.colors.lw_base)   // a palette with the full LWTS ramp is active
  readonly property bool dark: data.is_dark_mode !== false
  property color crust: role("crust", _mix(_bg, "#000000", 0.35))
  property color mantle: role("mantle", _mix(_bg, _fg, 0.03))
  property color base: role("base", _bg)
  property color surface0: role("surface0", _mix(_bg, _fg, 0.05))
  property color surface1: role("surface1", _mix(_bg, _fg, 0.09))
  property color surface2: role("surface2", _mix(_bg, _fg, 0.13))
  property color overlay0: role("overlay0", _mix(_bg, _fg, 0.17))
  property color overlay1: role("overlay1", _mix(_bg, _fg, 0.28))
  property color overlay2: role("overlay2", _mix(_bg, _fg, 0.45))
  property color subtext0: role("subtext0", _mix(_bg, _fg, 0.58))
  property color subtext1: role("subtext1", _mix(_bg, _fg, 0.78))
  property color textBody: role("text_body", _mix(_bg, _fg, 0.90))
  property color accentFg: role("accent_fg", (_acc.r * 0.299 + _acc.g * 0.587 + _acc.b * 0.114) > 0.55 ? "#141414" : "#f5f5f0")
  property color success: role("success", data.term ? data.term.green : "#a9b665")
  property color warning: role("warning", data.term ? data.term.yellow : "#d8a657")
  property color error: role("error", data.term ? data.term.red : "#ea6962")
  readonly property color dotMatrix: Qt.rgba(_fg.r, _fg.g, _fg.b, dark ? 0.045 : 0.055)
  readonly property bool _glide: _loaded && !game
  Behavior on crust { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on mantle { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on base { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on surface0 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on surface1 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on surface2 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on overlay0 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on overlay1 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on overlay2 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on subtext0 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on subtext1 { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on textBody { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on accentFg { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on success { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on warning { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }
  Behavior on error { enabled: root._glide; ColorAnimation { duration: 380; easing.type: Easing.InOutQuad } }

  // geometry: radius preset (Prefs.radiusTable = [check, control, card, window, pill]); the pill stays 999 (a capsule at any size), 0 on None
  readonly property real density: 0.85   // spec metrics are 2K-scene sizes; the shell runs them at 0.85 (user 2026-12-09: too chunky)
  function px(n) { return Math.round(n * geo * density) }   // reference px -> screen px, the ONE place (later: win.px(), spec 2)
  readonly property int radius: px(Prefs.radiusTable[3])         // windows, bar, drops
  readonly property int radiusWindow: radius
  readonly property int radiusCard: px(Prefs.radiusTable[2])     // group cards, notifications
  readonly property int radiusInner: px(Prefs.radiusTable[1])    // buttons, rows, tiles, fields (= control)
  readonly property int radiusCtl: radiusInner                   // controls (old name)
  readonly property int radiusCheck: px(Prefs.radiusTable[0])    // checkbox
  readonly property int radiusPill: Prefs.radiusTable[4]
  readonly property int gap: Math.round(Prefs.gapsPx[1] * geo)   // bar/drops/dock margin (Settings -> Geometry -> Bar gaps)
  readonly property bool barGapRounded: Prefs.get("bar_gap_rounded", false)

  // fonts (spec 6): exactly three, no picker. Inter = UI, Martian Mono = mono, Handjet = UPPERCASE page titles + hero numbers (vector: no size snapping)
  readonly property string fontSans: "Inter"
  readonly property string fontMono: "Martian Mono"
  readonly property string fontDot: "Handjet"
  readonly property string font: fontSans
  readonly property string mono: fontMono
  readonly property string label: fontSans   // body / caption / buttons are Inter; Martian Mono is for micro caps + status values (micro, statusFont)
  readonly property string micro: fontMono
  readonly property string dot: fontDot      // Handjet (was Tiny5, dropped 2026-12-09)
  // weights (spec 3): Inter UI 340, bar 320, regular 400 (titles, max), medium 500 (rare), Martian Mono 300; never 600 / 700
  readonly property int wUi: 340
  readonly property int wBar: 320
  readonly property int wRegular: 400
  readonly property int wMedium: 500
  readonly property int wMono: 300
  // Qt snaps font.weight to the named instance (340 = 400); the variable axis gives the real weight. Use with every w* token: font.variableAxes: Theme.ax(w)
  function ax(w) { return { "wght": w } }
  readonly property real monoTracking: 0.08    // x font size (letterSpacing in px = monoTracking * pixelSize)
  // icon fonts (Phosphor, ~/.local/share/fonts/phosphor): loaded by file, the "-Fill" family name does not match
  readonly property string icons: iconsLight.name   // Nothing: thin line icons (Phosphor Light, same glyph set as Regular)
  readonly property string iconsFill: iconsSolid.name
  readonly property string iconsBold: iconsHeavy.name
  // Phosphor has Regular and Bold: follow the UI font's own default weight (fontconfig: 80 regular, 200 bold, 210 extra bold ...)
  property string iconWeight: "regular"
  Process {
    id: weightProbe
    command: ["fc-match", "-f", "%{weight}", root.font]
    running: true
    stdout: StdioCollector { onStreamFinished: root.iconWeight = Number(text) >= 180 ? "bold" : "regular" }
  }
  onFontChanged: weightProbe.running = true
  FontLoader { id: iconsHeavy; source: "file://" + Quickshell.env("HOME") + "/.local/share/fonts/phosphor/Phosphor-Bold.ttf" }
  readonly property string iconsMs: ""   // Material Symbols switched OFF (user: "not Google design"); thin Phosphor Light lines are the Nothing look. Font file removed 2026-12-09 (was ~/.local/share/fonts/material).
  FontLoader { id: iconsLight; source: "file://" + Quickshell.env("HOME") + "/.local/share/fonts/phosphor/Phosphor-Light.ttf" }
  FontLoader { id: iconsRegular; source: "file://" + Quickshell.env("HOME") + "/.local/share/fonts/phosphor/Phosphor.ttf" }
  FontLoader { id: iconsSolid; source: "file://" + Quickshell.env("HOME") + "/.local/share/fonts/phosphor/Phosphor-Fill.ttf" }
  readonly property real userScale: data.ui ? Number(data.ui.size_pt) / 11 : 1   // the user's UI text size (Settings)
  // Physical size (user 2026-12-09): FullHD must look as big as the 1440p monitor does now, so 1080p = 1440p x 0.75 (24" 1440p ~ x1.33 of a 1080p panel of the same inches).
  // 1440p = the old HIG scale, geo 1 (unchanged). `geo` = geometry factor for the literal sizes in QML (tuned on 1440p).
  readonly property real geo: [0.71, 0.75, 1, 1.15][sizePreset]
  readonly property real scale: userScale * geo   // every geometry size already multiplied by Theme.scale follows the screen
  // type scale = Apple HIG macOS, the LWTS standard for ALL panels (user 2026-11-29): caption 10, secondary 11, callout 12, body 13, title3 15, title2 17, title 22, large 26; times the UI text size.
  // Use these tokens, never literal sizes (the bar is the exception: it follows bar_px). Bigger display numbers / icons may stay literal.
  // Integer type sizes by the LOGICAL height of the shell's screen (user 2026-12-09, idea from ai_studio_code.html): logical px already include
  // the compositor scale, so HiDPI users get the same physical size. Fractions never appear: each preset is an explicit table, floor 10 px.
  // Rows: 720p | 1080p base | 1440p | 2160p without HiDPI. Columns = roles below.
  property var uiScreen: null   // set by bar/Bar.qml (Binding): the screen the shell lives on
  readonly property int uiH: uiScreen ? uiScreen.height : 1440
  readonly property int sizePreset: uiH < 900 ? 0 : uiH < 1260 ? 1 : uiH < 1800 ? 2 : 3
  readonly property var _typeTable: [   // whole pixels, floor 10. Terminal feel (user 2026-12-10): smaller text, the air comes from tracking / spacing, not from size
    [10, 10, 10, 10, 11, 12, 14, 16],   // 720p
    [10, 10, 10, 10, 11, 12, 15, 18],   // 1080p = 1440p x 0.75, floor 10
    [10, 10, 11, 12, 14, 16, 20, 24],   // 1440p (reference)
    [11, 12, 13, 14, 16, 18, 22, 27]    // 2160p
  ]
  function tok(i) { return Math.max(10, Math.round(_typeTable[sizePreset][i] * userScale * Prefs.fontScale)) }   // the geometry factor is already inside the table; appearance.font_scale on top; 10 px floor
  readonly property int tCaption: tok(0)
  readonly property int tSecond: tok(1)
  readonly property int tCallout: tok(2)
  readonly property int tBody: tok(3)
  readonly property int tTitle3: tok(4)
  readonly property int tTitle2: tok(5)
  readonly property int tTitle: tok(6)
  readonly property int tLarge: tok(7)
  readonly property int tPageTitle: Math.max(16, Math.round(44 * geo * userScale * Prefs.fontScale))   // Handjet UPPERCASE page title (user 2026-12-10: bigger, was 32)
  readonly property int tHero: Math.max(10, Math.round(64 * geo * userScale * Prefs.fontScale))   // Handjet hero number (user 2026-12-10: bigger, was 46)
  readonly property int borderW: uiH >= 2160 ? 2 : 1   // hairlines: 1 px up to 1440p, 2 px at 4K (never 1.33)
  readonly property int pixelPx: tSecond   // DEPRECATED alias (was the Tiny5 size 16 / 32): badges, key caps, hint badges size by the type scale now; remove with the last call site
  readonly property string pixelFont: fontMono   // DEPRECATED alias: small pixel faces are gone, badges / key caps are mono
  readonly property string statusFont: fontMono
  // Numerals: big ones (>= 18 px) in Handjet (vector, any size), small ones in Martian Mono (tabular)
  function numFont(sz) { return sz >= 18 ? dot : statusFont }
  function numPx(sz) { return sz }   // no 8 px snapping any more (Handjet is a vector face)
  readonly property string barFont: fontSans   // one UI font (spec 6)
  readonly property int barPx: Math.max(10, Math.round((data.ui ? Number(data.ui.bar_px) : 13) * geo))   // bar_px is tuned for 1440p (geo 1): 1080p x0.75, 1440p unchanged


  // ---- Metrics (spec 3, reference px, multiplied by geo in ONE place: px()) ----
  // spacing grid 2 4 6 8 10 12 16 20 24 32 x appearance.spacing_scale; paddings x appearance.padding_scale
  function sp(n) { return Math.max(1, Math.round(n * geo * density * Prefs.spacingScale)) }
  function pd(n) { return Math.max(1, Math.round(n * geo * density * Prefs.paddingScale)) }
  readonly property int sp2: sp(2)
  readonly property int sp4: sp(4)
  readonly property int sp6: sp(6)
  readonly property int sp8: sp(8)
  readonly property int sp10: sp(10)
  readonly property int sp12: sp(12)
  readonly property int sp16: sp(16)
  readonly property int sp20: sp(20)
  readonly property int sp24: sp(24)
  readonly property int sp32: sp(32)
  // named spacing rules (spec 3 "Spacing rules")
  readonly property int padCard: pd(16)        // card padding
  readonly property int padPopup: pd(16)       // popup / drop padding
  readonly property int padRowV: pd(12)        // list row padding, vertical
  readonly property int padRowH: pd(16)        // list row padding, horizontal
  readonly property int padSidebar: pd(12)     // sidebar padding
  readonly property int padBar: pd(12)         // bar padding
  readonly property int gapRowText: sp(4)      // title - subtitle
  readonly property int gapSection: sp(24)     // between sections
  readonly property int gapSectionHead: sp(10) // section header - card
  readonly property int gapTile: sp(8)         // popup tile gap
  readonly property int gapNavItem: sp(2)      // sidebar item gap
  readonly property int gapNavGroup: sp(16)    // sidebar group gap
  readonly property int gapBarIcons: sp(12)    // bar, right icons
  readonly property int gapBarItems: sp(16)    // bar, left items
  readonly property int gapScreen: sp(16)      // screen edge, bar to window
  // heights
  readonly property int hXs: px(20)
  readonly property int hSm: px(24)
  readonly property int hMd: px(28)            // sidebar item, field
  readonly property int hRow: px(52)           // list row minimum
  readonly property int hTile: px(48)          // QS tile
  // control metrics
  readonly property int toggleW: px(32)
  readonly property int toggleH: px(18)
  readonly property int toggleKnob: px(12)
  readonly property int checkSize: px(14)
  readonly property int radioDot: px(6)
  readonly property int sliderTrack: px(4)
  readonly property int sliderThumb: px(12)
  readonly property int iconSm: px(12)
  readonly property int iconMd: px(14)
  readonly property int dotSm: px(6)
  readonly property int dotMd: px(8)
  readonly property int dotActiveW: px(14)
  readonly property int wsLineW: px(8)
  readonly property int wsLineActiveW: px(22)
  readonly property int wsLineH: px(2)
  readonly property int ringW: 2               // focus ring (stays 2 px, never scaled)
  readonly property int ringOffset: 2
  readonly property real opDisabled: 0.38
  readonly property real opPressed: 0.86
  // widths (reference px)
  readonly property int wSidebar: px(212)
  readonly property int wPopup: px(320)        // QS popup (spec: scene 320)
  readonly property int wNotif: px(320)
  readonly property int wSettings: px(1120)
  readonly property int wField: px(200)        // text field / dropdown
  readonly property int wSlider: px(168)       // slider in a row
  // layer opacity (transparency preset, game mode = solid)
  readonly property real opBar: game ? 1 : Prefs.opBar
  readonly property real opDock: game ? 1 : Prefs.opDock
  readonly property real opPopup: game ? 1 : Prefs.opPopup
  readonly property real opNotif: game ? 1 : Prefs.opNotif
  readonly property real opWindow: game ? 1 : Prefs.opWindow
  readonly property real opTooltip: game ? 1 : Prefs.opTooltip
  readonly property real opScrim: Prefs.opScrim
  readonly property int blurPx: Prefs.blurPx

  // game mode (IPC bar.gameMode): solid layers, no motion, no OSD; flush: bar against the screen edges
  property bool game: false
  property bool playing: false   // a game is running (whatever game_* options say): no notification pop-ups, no OSD - they break tearing
  property bool lite: false   // Lite mode asked for a flush bar
  readonly property bool flush: lite || gap === 0   // bar against the screen edges, square, no frame
  readonly property real opacityL0: game ? 1 : Prefs.opacityL0
  readonly property real opacityL1: game ? 1 : Prefs.opacityL1
  readonly property real opacityL2: game ? 1 : Prefs.opacityL2

  FileView {
    path: Quickshell.env("HOME") + "/.cache/themes/current.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: { root.data = JSON.parse(text()); root.glide() }
  }
}

// User preferences: ~/.config/themes/settings.toml, parsed here natively and live (no Lua / Python).
// Any QML binds to it: `radius: Prefs.rounding`, `visible: Prefs.module("clock")`.
// set(key, value) rewrites one line of the file; the FileView watch then updates every binding.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  readonly property string path: Quickshell.env("HOME") + "/.config/themes/settings.toml"
  property var v: ({})
  property bool ready: false   // settings.toml read: the bar waits for it, or it opens with the defaults (gap 12) and keeps them
  function get(key, fallback) { return v[key] !== undefined && v[key] !== "" ? v[key] : fallback }

  // geometry
  // appearance knobs (settings.toml keys `appearance.*`; defaults here, user values never overwritten): ONE place for the whole look, read only by Theme
  readonly property real spacingScale: Number(get("appearance.spacing_scale", 1))   // all spacing tokens x this
  readonly property real paddingScale: Number(get("appearance.padding_scale", 1))   // card / row / popup / bar paddings x this
  readonly property real fontScale: Number(get("appearance.font_scale", 1))         // type tokens x this (10 px floor stays)
  readonly property real animScale: Number(get("appearance.anim_scale", 1))         // durations x this (0 = instant)
  // radius preset (spec 3): none | plasma (default) | adwaita. The old key rounding_preset (square | soft | round) is reused: legacy names are aliases.
  readonly property string radiusPreset: (n => ({ square: "none", soft: "plasma", round: "adwaita", none: "none", plasma: "plasma", adwaita: "adwaita" })[n] || "plasma")(
    get("rounding_preset", (r => r === 0 ? "square" : r >= 10 ? "round" : "soft")(Number(get("rounding", 6)))))
  readonly property string roundingPreset: radiusPreset === "none" ? "square" : radiusPreset === "adwaita" ? "round" : "soft"   // legacy name for old comparisons
  // app themes (Vencord LWTS, ...) bake the radii: re-render only those templates when the preset changes (render.lua LWTS_RENDER_ONLY)
  onRadiusPresetChanged: if (ready) appThemeRadius.restart()
  // Spicetify reads its theme from the patched Spotify, so after the render `spicetify refresh -n` copies user.css/color.ini in (seen on next Spotify start)
  Timer { id: appThemeRadius; interval: 400; onTriggered: Quickshell.execDetached(["sh", "-c", 'LWTS_RENDER_ONLY=lwts- LWTS_RENDER_NOHOOKS=1 luajit "$HOME/.config/themes/render.lua" && { [ -x "$HOME/.spicetify/spicetify" ] && ! pgrep -x spicetify > /dev/null && "$HOME/.spicetify/spicetify" refresh -n; } > /dev/null 2>&1']) }
  // [check, control, card, window, pill] per preset
  readonly property var radiusTable: ({ none: [0, 0, 0, 0, 0], plasma: [4, 5, 5, 5, 999], adwaita: [6, 9, 12, 15, 999] })[radiusPreset]
  readonly property var radii: [radiusTable[3], radiusTable[2], radiusTable[1], radiusTable[3]]   // legacy order [outer, card, inner, windows] = [window, card, control, window]; NiriConf / WallpaperView read it
  readonly property string gapPreset: get("gap_preset", (g => g === 0 ? "none" : g <= 6 ? "compact" : "spacious")(Number(get("bar_gap", 12))))
  // windows, bar: an exact `gap_px` (the personalization drawer slider) wins over the preset
  readonly property var gapsPx: {
    const base = ({ none: [0, 0], compact: [6, 6], spacious: [12, 12] })[gapPreset] || [12, 12], w = Number(get("gap_px", -1)), br = Number(get("bar_gap_px", -1));
    return [w >= 0 ? w : base[0], br >= 0 ? br : base[1]];   // windows and bar apart: gap_px / bar_gap_px win over the preset
  }
  readonly property string barPosition: get("bar_position", "top")        // top | bottom
  readonly property int barHeight: Math.round(Number(get("bar_height_px", 22)) * Theme.geo)   // the pref is the 1440p height; follows the screen preset (FullHD x0.75)
  // transparency preset (spec 3): solid | glass (default) | clear. Old value "soft" = glass. Layers: bar, dock, popup, notif, window, tooltip, scrim; blur px.
  readonly property string transparency: get("transparency", "glass")
  readonly property string transPreset: ({ solid: "solid", glass: "glass", soft: "glass", clear: "clear" })[transparency] || "glass"
  readonly property bool blurOn: transparency !== "solid" && get("blur", "normal") !== "off"   // no blur region asked of niri when opaque
  // per preset: [bar, dock, popup, notif, window, tooltip, scrim, blur px]
  readonly property var layerTable: ({ solid: [1, 1, 1, 1, 1, 1, 0.45, 0], glass: [0.84, 0.82, 0.88, 0.90, 0.88, 0.92, 0.40, 20], clear: [0.76, 0.70, 0.78, 0.80, 0.78, 0.84, 0.32, 10] })[transPreset]
  // old L0 (window) / L1 (sidebar) / L2 (cards) layers: explicit opacity_l* keys (personalization sliders) still win over the preset
  readonly property var tp: ({ glass: [0.88, 0.50, 0.70], soft: [0.88, 0.70, 0.85], clear: [0.78, 0.45, 0.65], solid: [1, 1, 1] })[transparency] || [0.88, 0.50, 0.70]
  readonly property real opacityL0: Number(get("opacity_l0", tp[0]))
  readonly property real opacityL1: Number(get("opacity_l1", tp[1]))
  readonly property real opacityL2: Number(get("opacity_l2", tp[2]))
  readonly property real opBar: layerTable[0]
  readonly property real opDock: layerTable[1]
  readonly property real opPopup: transPreset === "solid" ? 1 : v["opacity_l0"] !== undefined ? opacityL0 : layerTable[2]   // popups follow the personalization slider when the user set one
  readonly property real opNotif: layerTable[3]
  readonly property real opWindow: transPreset === "solid" ? 1 : v["opacity_l0"] !== undefined ? opacityL0 : layerTable[4]
  readonly property real opTooltip: layerTable[5]
  readonly property real opScrim: layerTable[6]
  readonly property int blurPx: layerTable[7]
  readonly property string motion: get("motion", "on")          // on | off (old spring / calm = on)
  readonly property int blur: Number(get("blur_px", 24))
  // fonts: empty = the theme's font (Theme.font)
  readonly property string font: get("font", "")
  readonly property string monoFont: get("mono_font", "Martian Mono")
  // modules switched off in Settings -> Bar -> Modules
  readonly property var hidden: get("waybar_hidden", [])
  function module(name) { return hidden.indexOf(name) < 0 }

  // TOML subset used by settings.toml: key = "string" | number | true/false | ["a", "b"]
  function parse(text) {
    const out = {};
    for (const line of text.split("\n")) {
      const m = line.match(/^\s*([\w.]+)\s*=\s*(.*?)\s*$/);
      if (!m) continue;
      out[m[1]] = value(m[2]);
    }
    return out;
  }
  function value(s) {
    if (s.startsWith('"')) return s.slice(1, s.indexOf('"', 1));
    if (s.startsWith("[")) return (s.match(/"[^"]*"|[^\s,\[\]]+/g) || []).map(x => value(x));
    if (s === "true" || s === "false") return s === "true";
    const n = Number(s.replace(/\s*#.*$/, ""));
    return isNaN(n) ? s : n;
  }
  function encode(val) {
    if (Array.isArray(val)) return "[" + val.map(encode).join(", ") + "]";
    if (typeof val === "string") return '"' + val + '"';
    return String(val);
  }
  property string written: ""   // text of our last write, until the watcher reloads it
  function set(key, val) { const o = {}; o[key] = val; setMany(o) }
  function setMany(obj) {   // several keys in one write (separate set() calls in one tick would read a stale file)
    const cur = root.written || file.text();   // our last write until the watcher reloads it: two set() in one tick no longer lose the first
    if (!root.ready || cur.trim() === "") { console.warn("Prefs: settings.toml not loaded or empty, write skipped"); return }   // never rewrite the file from an empty read
    prev.setText(cur);   // the version being replaced goes to settings.toml.prev first
    const lines = cur.split("\n");
    for (const key in obj) {
      const line = key + " = " + encode(obj[key]);
      const i = lines.findIndex(l => l.match(new RegExp("^\\s*" + key + "\\s*=")));
      if (i >= 0) lines[i] = line;
      else lines.splice(lines[lines.length - 1] === "" ? lines.length - 1 : lines.length, 0, line);
    }
    root.written = lines.join("\n");
    file.setText(root.written);
    const v = Object.assign({}, root.v); for (const k in obj) v[k] = obj[k]; root.v = v;   // bindings update at once
  }

  FileView { id: prev; path: root.path + ".prev"; atomicWrites: true; preload: false }

  // cursor: "lwts-auto" = Breeze in the palette, built by lwts-cursor-palette into lwts-auto-a / -b (the name must change for niri / GTK
  // to reload); the active one is in ~/.cache/themes/cursor.name. Everyone reads cursorTheme, never the raw key.
  property string cursorAutoName: ""
  readonly property string cursorTheme: {
    const t = get("cursor_theme", "breeze_cursors");
    return t === "lwts-auto" ? (cursorAutoName || "breeze_cursors") : t;
  }
  FileView {
    id: cursorName
    path: Quickshell.env("HOME") + "/.cache/themes/cursor.name"
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.cursorAutoName = text().trim()
  }

  FileView {
    id: file
    path: root.path
    atomicWrites: true   // temp file + rename: a crash mid-write cannot leave a half file
    watchChanges: true
    onFileChanged: reload()
    // the watcher also fires for our own write: v already holds it, re-parsing would re-run every Prefs binding in the shell once more
    onLoaded: { const t = text(); if (t !== root.written || !root.ready) root.v = root.parse(t); root.written = ""; root.ready = true }
  }
}

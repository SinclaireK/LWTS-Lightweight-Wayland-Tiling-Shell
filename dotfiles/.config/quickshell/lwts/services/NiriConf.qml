// Compositor settings for niri: LWTS writes ~/.config/niri/lwts.kdl from settings.toml (Prefs) and the theme (Theme),
// niri live-reloads it (config.kdl has `include "lwts.kdl"` last, so these values win). Replaces every
// `hyprctl eval hl.config(...)` / `hyprctl reload` of the Hyprland version: Settings change a pref, call apply(), done.
// Nothing here runs in the background: apply() is debounced and writes one small file.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
  id: root
  readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/niri/lwts.kdl"
  signal applied()

  function apply() { debounce.restart() }
  property string current: ""   // what is on disk: an unchanged file is not rewritten, so niri does not reload for nothing
  Timer { id: debounce; interval: 200; onTriggered: { const t = root.kdl(); if (t !== root.current) { root.current = t; out.setText(t); root.applied() } } }
  FileView { id: out; path: root.path; printErrors: false; onLoaded: root.current = text() }
  Connections { target: Theme; function onDataChanged() { root.apply() } }   // new palette -> new border colours
  Connections { target: Session; function onGameChanged() { root.apply() } }
  Connections { target: Prefs; function onVChanged() { root.apply() } }   // any settings.toml change (also from the old engine) -> regenerate, written only if it differs
  Component.onCompleted: apply()
  Connections { target: Motion; function onSmoothChanged() { root.apply() } }
  Binding {   // niri reports refresh in mHz; the fastest screen decides (springs are one setting for all outputs)
    target: Motion; property: "hz"
    value: Math.max(0, ...Object.values(Compositor.outputs).map(o => o.modes && o.modes[o.current_mode] ? o.modes[o.current_mode].refresh_rate / 1000 : 0))
  }

  // ---- helpers ----
  function hex(c, a) {   // QML colour -> "#rrggbbaa"
    const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
    return "#" + h(c.r) + h(c.g) + h(c.b) + h(a === undefined ? c.a : a);
  }
  function over(c, a) { const b = Theme.surface; return Qt.rgba(c.r * a + b.r * (1 - a), c.g * a + b.g * (1 - a), c.b * a + b.b * (1 - a), 1) }   // opaque look of colour c at alpha a over the surface
  // the window border colours niri gets (layoutBlock); the LWTS frame of floating windows (overlays/FloatTitlebars.qml)
  // uses the same ones, so floating and tiled windows look alike and scripts/shot-rects.py still finds them
  readonly property real borderAlpha: (Prefs.v, Number(pref("border_opacity", 0.19)))
  readonly property color borderActive: over(Theme.accent, Math.max(borderAlpha, 0.6))
  readonly property color borderInactive: over(Theme.text, borderAlpha)
  function q(s) { return '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"' }

  // Settings the user keeps in their own niri files (settings.toml `niri_protect`, written by terminal-settings from its checklist and the `// keep` tags):
  // a protected block is not written to lwts.kdl at all. A token protects itself and everything below it ("input" = keyboard, mouse, touchpad, trackpoint).
  function prot(p) { const l = Prefs.get("niri_protect", []); return Array.isArray(l) && l.some(t => p === t || p.startsWith(t + ".")) }
  // which protect token owns a settings key (Settings greys the row of a protected one: "managed by files")
  function tokenOf(k) {
    if (k === "gaps") return "layout.gaps";
    if (k.startsWith("border_")) return "layout.border";
    if (k === "win_shadow") return "layout.shadow";
    if (k.startsWith("kb_")) return "input.keyboard";
    if (k.startsWith("mouse_") || ["natural_scroll", "left_handed", "scroll_factor", "scroll_btn"].includes(k)) return "input.mouse";
    if (k.startsWith("tp_")) return "input.touchpad";
    if (k.startsWith("pt_")) return "input.trackpoint";
    if (k.startsWith("cursor_")) return "cursor";
    if (k === "motion") return "animations";
    if (k === "blur" || k.startsWith("blur_")) return "blur";
    if (k === "round_windows") return "rules";
    if (k.startsWith("dsp_")) return "output";
    return "";
  }
  function locked(k) { const t = tokenOf(k); return t !== "" && prot(t) }
  // Lite (Session.game) overrides what the game_* switches name
  function pref(k, d) {
    if (Session.game) {
      if (k === "motion" && Session.gameOn("game_animations")) return "off";
      if (k === "blur" && Session.gameOn("game_blur")) return "off";
      if (k === "win_shadow") return "off";   // Lite: no shadows
      if (k === "round_windows" && Session.gameOn("game_rounding")) return 0;
    }
    if (k === "round_windows") return Prefs.radii[3];   // presets own these (Settings -> Look)
    if (k === "gaps") return Prefs.gapsPx[0];
    if (k === "blur") return Prefs.transparency === "solid" ? "off" : (v => ["light", "normal", "strong"].includes(v) ? v : "normal")(Prefs.get("blur", "normal"));
    return Prefs.get(k, d);
  }
  function bool(k, d) { return pref(k, d) === true || pref(k, d) === "true" }

  // blur levels (same names as Hyprland's: off | light | normal | strong | custom) -> niri's dual-kawase passes / offset
  readonly property var blurLevels: ({ off: null, light: [2, 2], normal: [3, 3], strong: [4, 4] })
  function blurBlock() {
    if (prot("blur")) return "";
    const lvl = pref("blur", "normal");
    const b = lvl === "custom" ? [Math.max(1, Math.min(6, Number(pref("blur_layers", 3)))), Math.max(1, Math.min(10, Number(pref("blur_radius", 3))))] : blurLevels[lvl];
    if (!b) return "blur {\n    off\n}\n";
    return "blur {\n    passes " + b[0] + "\n    offset " + b[1] + "\n    noise " + Number(pref("blur_noise", 0.03)) + "\n    saturation " + (1 + Number(pref("blur_vibrancy", 0.15))) + "\n}\n";
  }

  function layoutBlock() {
    const gaps = Number(pref("gaps", 12)), bw = Math.max(1, Number(pref("border_width", 2)));   // never off: the screenshot tool finds windows by their borders
    let s = "";
    if (!prot("layout.gaps")) s += "    gaps " + gaps + "\n";
    if (!prot("layout.focus-ring")) s += "    focus-ring {\n        off\n    }\n";
    if (!prot("layout.border")) {
      if (bw > 0) {
        s += "    border {\n        on\n        width " + bw + "\n        active-color " + q(hex(borderActive, 1)) + "\n"
           + "        inactive-color " + q(hex(borderInactive, 1)) + "\n        urgent-color " + q(hex(Theme.red, 1)) + "\n    }\n";
      } else s += "    border {\n        off\n    }\n";
    }
    // soft window shadow (the numbers of Ryoku's menu shadow: black 55 %, 12 px down, wide blur); Settings -> Look -> Window shadows
    // win_shadow on | off, strength shadow_pct 0-100: stronger = wider, lower and darker (65 % = the numbers of Ryoku's menu shadow)
    if (!prot("layout.shadow") && pref("win_shadow", "on") !== "off") {
      const sp = Math.max(0, Math.min(100, Number(pref("shadow_pct", 65)))) / 100;
      const al = Math.round(255 * (0.45 + 0.35 * sp)).toString(16).padStart(2, "0");
      s += "    shadow {\n        on\n        softness " + Math.round(20 + 40 * sp) + "\n        spread " + Math.round(2 * (1 - sp)) + "\n        offset x=0 y=" + Math.round(6 + 8 * sp) + "\n        color \"#000000" + al + "\"\n    }\n";
    }
    // the niri fork's server-side title bar of floating windows (float_bars = compositor), in the Nothing look: the plate is the
    // surface, the title mono caps left, dim; icons stay the fork's chevrons. float_bars_skin = lwts only once the running niri
    // knows these keys (a build older than the style keys would refuse the whole config).
    if (pref("float_bars", "shell") === "compositor" && pref("float_bars_skin", "") === "lwts") {
      s += "    titlebar {\n        on\n        skin \"lwts\"\n        background " + q(hex(Theme.surface, Theme.opacityL0)) + "\n        inactive-background " + q(hex(Theme.surface, Theme.opacityL0)) + "\n"
         + "        text " + q(hex(Theme.text, 1)) + "\n        inactive-text " + q(hex(Theme.dim, 1)) + "\n        align \"left\"\n        uppercase true\n        letter-spacing 1.2\n"
         + "        font " + q(Theme.mono + " " + Math.round(10 * Theme.scale)) + "\n    }\n";
    }
    return s === "" ? "" : "layout {\n" + s + "}\n";
  }

  function inputBlock() {
    const num = k => Number(pref(k, 0));
    let kb = "    keyboard {\n        xkb {\n            layout " + q(pref("kb_layout", "us,ua,ru")) + "\n";
    const kbo = pref("kb_options", "grp:alt_shift_toggle,compose:ralt");
    if (kbo) kb += "            options " + q(kbo) + "\n";
    kb += "        }\n        repeat-delay " + Number(pref("kb_repeat_delay", 250)) + "\n        repeat-rate " + Number(pref("kb_repeat_rate", 50)) + "\n";
    if (bool("kb_numlock", false)) kb += "        numlock\n";
    kb += "    }\n";
    const flat = pref("mouse_accel", "flat") === "flat";
    // DPI compensation (Settings -> Mouse, niri pointer only; games read raw counts): "default" = off; a DPI value scales the flat factor (1 + speed) by 800/DPI (800 = reference feel)
    const dpi = Number(pref("mouse_dpi", "default")) || 0;
    const mspeed = flat && dpi >= 100 ? Math.round(Math.max(-1, Math.min(1, (1 + num("mouse_speed")) * 800 / dpi - 1)) * 1000) / 1000 : num("mouse_speed");
    let mouse = "    mouse {\n        accel-profile " + q(flat ? "flat" : "adaptive") + "\n        accel-speed " + mspeed + "\n";
    if (bool("natural_scroll", false)) mouse += "        natural-scroll\n";
    if (bool("left_handed", false)) mouse += "        left-handed\n";
    mouse += "        scroll-factor " + Number(pref("scroll_factor", 1)) + "\n";
    const sb = pref("scroll_btn", "off");
    if (sb !== "off") mouse += "        scroll-method \"on-button-down\"\n        scroll-button " + ({ middle: 274, forward: 276, extra: 276 }[sb] || 275) + "\n";   // hold the button + move = scroll (libinput); a click without moving stays a click
    mouse += "    }\n";
    // touchpad + TrackPoint (Settings -> Input); the defaults equal the old fixed block (tap, natural scroll, dwt)
    let tp = "    touchpad {\n";
    if (bool("tp_tap", true)) tp += "        tap\n";
    if (bool("tp_natural", true)) tp += "        natural-scroll\n";
    if (bool("tp_dwt", true)) tp += "        dwt\n";
    if (bool("tp_middle", false)) tp += "        middle-emulation\n";
    if (bool("tp_off_with_mouse", false)) tp += "        disabled-on-external-mouse\n";
    tp += "        accel-profile " + q(pref("tp_accel", "adaptive") === "flat" ? "flat" : "adaptive") + "\n        accel-speed " + num("tp_speed") + "\n";
    tp += "        click-method " + q(pref("tp_click", "clickfinger") === "areas" ? "button-areas" : "clickfinger") + "\n    }\n";
    let pt = "    trackpoint {\n        accel-profile " + q(pref("pt_accel", "flat") === "adaptive" ? "adaptive" : "flat") + "\n        accel-speed " + num("pt_speed") + "\n";
    if (bool("pt_middle_scroll", true)) pt += "        scroll-method \"on-button-down\"\n";
    pt += "    }\n";
    const body = (prot("input.keyboard") ? "" : kb) + (prot("input.mouse") ? "" : mouse) + (prot("input.touchpad") ? "" : tp) + (prot("input.trackpoint") ? "" : pt);
    return body === "" ? "" : "input {\n" + body + "}\n";
  }

  function cursorBlock() {
    if (prot("cursor")) return "";
    return "cursor {\n    xcursor-theme " + q(Prefs.cursorTheme) + "\n    xcursor-size " + Number(pref("cursor_size", 24)) + "\n"
         + (bool("cursor_hide_typing", false) ? "    hide-when-typing\n" : "") + "}\n";
  }

  // motion: on | off. No springs: every move is a cubic-bezier ease, the iOS sheet curve (0.32 0.72 0 1: fast start, long soft landing, no overshoot).
  // Material 3 "emphasized" alternative: 0.2 0 0 1 (a bit slower start).
  // Durations in ms, stretched by Motion.slowmo (debug slow motion).
  function animationsBlock() {
    if (prot("animations")) return "";
    if (pref("motion", "on") === "off") return "animations {\n    off\n}\n";
    const ez = ms => "duration-ms " + Math.round(ms * Motion.slowmo) + "\n        curve \"cubic-bezier\" 0.32 0.72 0.0 1.0";
    const one = (name, ms) => "    " + name + " {\n        " + ez(ms) + "\n    }\n";
    return "animations {\n" + one("workspace-switch", 380) + one("horizontal-view-movement", 360) + one("window-movement", 320)
         + one("window-resize", 320) + one("overview-open-close", 340) + "}\n";
  }

  // glass: blur behind windows (with their rounded corners); the shell's layers set their own blur region
  function rulesBlock() {
    if (prot("rules")) return "";
    const r = Number(pref("round_windows", 6));
    const on = pref("blur", "normal") !== "off";
    let s = "window-rule {\n    geometry-corner-radius " + r + "\n    clip-to-geometry true\n" + (on ? "    background-effect {\n        blur true\n        xray " + (pref("blur_xray", false) === true) + "\n    }\n" : "") + "}\n";
    // the shell's layers draw their own blur shape (BackgroundEffect.blurRegion); niri only picks xray (wallpaper) vs live.
    // NO `blur true` here: a client blur region already turns blur on (niri render_helpers/background_effect.rs), while a forced
    // blur covers the WHOLE surface whenever the region is missing: the ~790 px ghost under the bar after it moved to another monitor.
    if (on)
      s += "layer-rule {\n    match namespace=\"^(waybar|lwts-.*)$\"\n    background-effect {\n        xray " + (pref("blur_xray", false) === true) + "\n    }\n}\n";
    // forced blur covers a whole surface that sets no blur region, so the full-screen / background ones must not get it
    if (on)
      s += "layer-rule {\n    match namespace=\"^lwts-(wallpaper.*|desk|clickaway|pointer|shot|rec|lockveil|switcher|saver|curtain)$\"\n    background-effect {\n        blur false\n    }\n}\n";
    // Lite (game_transparency) / solid glass: Nautilus gets its see-through look only from niri (nautilus.kdl opacity 0.93), so make
    // it opaque here; lwts.kdl comes after nautilus.kdl, the later rule wins (user 2026-12-01). Its blur goes with the global rule above.
    if ((Session.game && Session.gameOn("game_transparency")) || Prefs.transparency === "solid")
      s += "window-rule {\n    match app-id=r#\"^org\\.gnome\\.Nautilus$\"#\n    opacity 1.0\n    background-effect {\n        blur false\n    }\n}\n";
    // overview backdrop: the gradient surface (overlays/WallpaperBackdrop.qml) is drawn only behind the workspaces
    s += "layer-rule {\n    match namespace=\"^(lwts-wallpaper-blur|awww-daemonbackdrop)$\"\n    place-within-backdrop true\n}\n";
    return s;
  }

  // monitors: dsp_<NAME>_{mode,scale,position,transform,vrr,off} keys that the Displays settings page writes (name with - as _)
  function outputsBlock() {
    if (prot("output")) return "";
    let s = "";
    for (const m of System.monitors.slice().sort((a, b) => a.name < b.name ? -1 : 1)) {   // fixed order: an unchanged file is not rewritten (no needless niri reload)
      const k = "dsp_" + m.name.replace(/-/g, "_") + "_";
      const mode = pref(k + "mode_override", "") || pref(k + "mode", ""), scale = pref(k + "scale", ""), pos = pref(k + "position", ""), tr = pref(k + "transform", ""), vrr = pref(k + "vrr", "");
      // mode_override: a temporary mode (Duplicate at a common resolution, modules/screens) beats the saved one without replacing it
      const prim = pref("primary_monitor", "") === m.name;   // the primary monitor gets the focus at login
      const hc = String(pref(k + "hotcorner", "")), cw = Number(pref(k + "colwidth", 0));   // per-monitor niri: hot corner ("" = global), new-window width (0 = global)
      const hcOk = ["off", "top-left", "top-right", "bottom-left", "bottom-right"].includes(hc), cwOk = cw > 0 && cw <= 1;
      const bpc = String(pref(k + "bitdepth", "")), bpcOk = ["6", "8", "10"].includes(bpc);   // Colour depth -> max-bpc
      if (!mode && !scale && !pos && !tr && vrr === "" && !prim && !hcOk && !cwOk && !bpcOk && !bool(k + "off", false)) continue;
      s += "output " + q(m.name) + " {\n";
      if (bool(k + "off", false)) { s += "    off\n}\n"; continue }
      if (mode) s += "    mode " + q(String(mode).replace(/Hz$/, "")) + "\n";
      if (scale) s += "    scale " + Number(scale) + "\n";
      if (tr && tr !== "Normal" && tr !== "0") s += "    transform " + q(tr) + "\n";
      const p = String(pos).match(/^(-?\d+)x(-?\d+)$/);
      if (p) s += "    position x=" + p[1] + " y=" + p[2] + "\n";
      if (vrr === true || vrr === "true" || vrr === 1 || vrr === "1") s += "    variable-refresh-rate\n";
      else if (vrr === 2 || vrr === "2") s += "    variable-refresh-rate on-demand=true\n";
      if (prim) s += "    focus-at-startup\n";
      if (bpcOk) s += "    max-bpc " + bpc + "\n";
      if (hcOk) s += "    hot-corners {\n        " + hc + "\n    }\n";
      if (cwOk) s += "    layout {\n        default-column-width { proportion " + cw + "; }\n    }\n";
      s += "}\n";
    }
    return s;
  }

  function kdl() {
    return "// Generated by LWTS (quickshell services/NiriConf.qml) from ~/.config/themes/settings.toml. Do not edit: changes are overwritten.\n"
         + layoutBlock() + inputBlock() + cursorBlock() + animationsBlock() + blurBlock() + rulesBlock() + outputsBlock();
  }
}

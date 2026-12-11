// Look actions for Settings: palette (theme.py), wallpaper, compositor keys that live in settings.toml (written to niri by NiriConf).
pragma Singleton
import QtQuick
import Quickshell
import qs.core

Singleton {
  id: root
  signal hyprTouched()   // the compositor applied something: it may have taken the keyboard from an open drop (name kept: Launcher listens)
  readonly property string home: Quickshell.env("HOME")
  readonly property string walls: home + "/Pictures/Wallpapers"
  readonly property string currentPalette: Theme.data.theme ? Theme.data.theme.id : ""
  readonly property string currentWall: Theme.data.image || ""

  // trial set; the full list comes after the settings are done (LWTS_SPEC 8)
  // default + 5 characters, each dark and light (LWTS_SPEC 8); + paired families only (light + dark): dark first, then light
  readonly property var palettes: basePalettes.concat(Modules.palettes)   // + the palettes of installed modules (services/Modules.qml)
  readonly property var basePalettes: [
    // moonstone (own) + coder palettes (2026-12-10); the .toml files in ~/.config/themes/palettes are the source, the old gem palettes are in palettes-archive/
    { id: "moonstone-dark", label: "Moonstone Dark", colors: ["#10100f","#f1f0ec","#d71921"], ansi: ["#c45454","#4e9a6f","#b88b3b","#6f8fbf","#878680","#6b6b66"] },
    { id: "moonstone-light", label: "Moonstone Light", colors: ["#f5f5f3","#121211","#d71921"], ansi: ["#a33d3d","#2e7d52","#996b1d","#3f6fa8","#5c5c58","#787873"] },
    { id: "catppuccin-mocha", label: "Catppuccin Mocha", colors: ["#1e1e2e","#cdd6f4","#cba6f7"], ansi: ["#f38ba8","#a6e3a1","#f9e2af","#89b4fa","#f5c2e7","#94e2d5"] },
    { id: "catppuccin-macchiato", label: "Catppuccin Macchiato", colors: ["#24273a","#cad3f5","#c6a0f6"], ansi: ["#ed8796","#a6da95","#eed49f","#8aadf4","#f5bde6","#8bd5ca"] },
    { id: "catppuccin-latte", label: "Catppuccin Latte", colors: ["#eff1f5","#4c4f69","#8839ef"], ansi: ["#d20f39","#40a02b","#df8e1d","#1e66f5","#ea76cb","#179299"] },
    { id: "tokyo-night", label: "Tokyo Night", colors: ["#1a1b26","#c0caf5","#7aa2f7"], ansi: ["#f7768e","#9ece6a","#e0af68","#7aa2f7","#bb9af7","#7dcfff"] },
    { id: "tokyo-night-day", label: "Tokyo Night Day", colors: ["#e1e2e7","#3760bf","#2e7de9"], ansi: ["#f52a65","#587539","#8c6c3e","#2e7de9","#9854f1","#007197"] },
    { id: "rose-pine", label: "Rosé Pine", colors: ["#191724","#e0def4","#c4a7e7"], ansi: ["#eb6f92","#31748f","#f6c177","#9ccfd8","#c4a7e7","#ebbcba"] },
    { id: "rose-pine-moon", label: "Rosé Pine Moon", colors: ["#232136","#e0def4","#c4a7e7"], ansi: ["#eb6f92","#3e8fb0","#f6c177","#9ccfd8","#c4a7e7","#ea9a97"] },
    { id: "rose-pine-dawn", label: "Rosé Pine Dawn", colors: ["#faf4ed","#575279","#907aa9"], ansi: ["#b4637a","#286983","#ea9d34","#56949f","#907aa9","#d7827e"] },
    { id: "gruvbox-dark", label: "Gruvbox Dark", colors: ["#282828","#ebdbb2","#fe8019"], ansi: ["#fb4934","#b8bb26","#d79921","#6f8fbf","#a89984","#7c6f64"] },
    { id: "gruvbox-light", label: "Gruvbox Light", colors: ["#fbf1c7","#282828","#af3a03"], ansi: ["#9d0006","#79740e","#b57614","#3f6fa8","#665c54","#7c6f64"] },
    { id: "gruvbox-material", label: "Gruvbox Material", colors: ["#282828","#d4be98","#d8a657"], ansi: ["#ea6962","#a9b665","#d8a657","#7daea3","#d3869b","#89b482"] },
    { id: "kanagawa-dark", label: "Kanagawa Dark", colors: ["#1f1f28","#dcd7ba","#7e9cd8"], ansi: ["#e46876","#76946a","#dca561","#6f8fbf","#9a978a","#727169"] },
    { id: "kanagawa-light", label: "Kanagawa Light", colors: ["#f2ecbc","#1f1f28","#4d699b"], ansi: ["#c84053","#6f894e","#836f4a","#3f6fa8","#5e5b52","#716e61"] },
    { id: "everforest-dark", label: "Everforest Dark", colors: ["#272e33","#d3c6aa","#a7c080"], ansi: ["#e67e80","#a7c080","#dbbc7f","#7fbbb3","#d699b6","#83c092"] },
    { id: "everforest-light", label: "Everforest Light", colors: ["#fdf6e3","#5c6a72","#859701"], ansi: ["#f85552","#8da101","#dfa000","#3a94c5","#df69ba","#35a77c"] },
    { id: "one-dark", label: "One Dark", colors: ["#282c34","#abb2bf","#61afef"], ansi: ["#e06c75","#98c379","#e5c07b","#61afef","#c678dd","#56b6c2"] },
    { id: "one-light", label: "One Light", colors: ["#fafafa","#383a42","#4078f2"], ansi: ["#e45649","#50a14f","#c18401","#4078f2","#a626a4","#0184bc"] },
    { id: "solarized-dark", label: "Solarized Dark", colors: ["#002b36","#839496","#268bd2"], ansi: ["#dc322f","#859900","#b58900","#268bd2","#d33682","#2aa198"] },
    { id: "solarized-light", label: "Solarized Light", colors: ["#fdf6e3","#657b83","#268bd2"], ansi: ["#dc322f","#859900","#b58900","#268bd2","#d33682","#2aa198"] },
    { id: "github-dark", label: "GitHub Dark", colors: ["#0d1117","#e6edf3","#58a6ff"], ansi: ["#ff7b72","#3fb950","#d29922","#58a6ff","#bc8cff","#39c5cf"] },
    { id: "github-light", label: "GitHub Light", colors: ["#ffffff","#1f2328","#0969da"], ansi: ["#cf222e","#1a7f37","#9a6700","#0969da","#8250df","#1b7c83"] },
    { id: "ayu-dark", label: "Ayu Dark", colors: ["#0b0e14","#bfbdb6","#e6b450"], ansi: ["#f07178","#aad94c","#e6b450","#59c2ff","#d2a6ff","#95e6cb"] },
    { id: "ayu-light", label: "Ayu Light", colors: ["#fcfcfc","#5c6166","#d07634"], ansi: ["#f07171","#86b300","#f2ae49","#399ee6","#a37acc","#4cbf99"] },
    { id: "flexoki-dark", label: "Flexoki Dark", colors: ["#100f0f","#cecdc3","#4385be"], ansi: ["#af3029","#66800b","#ad8301","#205ea6","#a02f6f","#24837b"] },
    { id: "flexoki-light", label: "Flexoki Light", colors: ["#fffcf0","#100f0f","#205ea6"], ansi: ["#af3029","#66800b","#ad8301","#205ea6","#a02f6f","#24837b"] },
    { id: "nord", label: "Nord", colors: ["#2e3440","#d8dee9","#88c0d0"], ansi: ["#bf616a","#a3be8c","#ebcb8b","#81a1c1","#b48ead","#88c0d0"] },
    { id: "dracula", label: "Dracula", colors: ["#282a36","#f8f8f2","#bd93f9"], ansi: ["#ff5555","#50fa7b","#f1fa8c","#bd93f9","#ff79c6","#8be9fd"] },
    { id: "monokai", label: "Monokai", colors: ["#272822","#f8f8f2","#f92672"], ansi: ["#f92672","#a6e22e","#e6db74","#66d9ef","#ae81ff","#a1efe4"] },
    { id: "night-owl", label: "Night Owl", colors: ["#011627","#d6deeb","#82aaff"], ansi: ["#ef5350","#22da6e","#addb67","#82aaff","#c792ea","#21c7a8"] },
    { id: "poimandres", label: "Poimandres", colors: ["#1b1e28","#a6accd","#5de4c7"], ansi: ["#d0679d","#5de4c7","#fffac2","#89ddff","#f087bd","#91b4d5"] },
    { id: "oxocarbon", label: "Oxocarbon", colors: ["#161616","#f2f4f8","#78a9ff"], ansi: ["#ee5396","#42be65","#ffe97b","#33b1ff","#be95ff","#3ddbd9"] },
    { id: "nightfox", label: "Nightfox", colors: ["#192330","#cdcecf","#719cd6"], ansi: ["#c94f6d","#81b29a","#dbc074","#719cd6","#9d79d6","#63cdcf"] },
    { id: "cyberdream", label: "Cyberdream", colors: ["#16181a","#ffffff","#5ea1ff"], ansi: ["#ff6e5e","#5eff6c","#f1ff5e","#5ea1ff","#ff5ef1","#5ef1ff"] },
    { id: "melange", label: "Melange", colors: ["#292522","#ece1d7","#e49b5d"], ansi: ["#d47766","#85b695","#ebc06d","#7f91b2","#b380b0","#89b3b6"] },
    { id: "moonfly", label: "Moonfly", colors: ["#080808","#bdbdbd","#80a0ff"], ansi: ["#ff5454","#8cc85f","#e3c78a","#80a0ff","#cf87e8","#79dac8"] },
    { id: "sonokai", label: "Sonokai", colors: ["#2c2e34","#e2e2e3","#76cce0"], ansi: ["#fc5d7c","#9ed072","#e7c664","#76cce0","#b39df3","#f39660"] },
    { id: "iceberg", label: "Iceberg", colors: ["#161821","#c6c8d1","#84a0c6"], ansi: ["#e27878","#b4be82","#e2a478","#84a0c6","#a093c7","#89b8c2"] },
  ]
  // settings that have side effects beyond saving (the old rofi/settings.lua engine, now native).
  // Callers pass "kind:arg": pp (power profile) | da (default app) | gs (game option toggle) | ag (AI agent) | dm (dark mode)
  function engine(info) {
    hyprTouched();
    const k = info.indexOf(":"), kind = k < 0 ? info : info.slice(0, k), arg = k < 0 ? "" : info.slice(k + 1);
    if (kind === "pp") { if (arg.startsWith("set:")) Session.setProfile(arg.slice(4)); else Session.cycleProfile() }
    else if (kind === "dm" && arg === "toggle") toggleDark()
    else if (kind === "da") { const m = arg.match(/^(\d+):(.+)$/); if (m) setDefaultApp(Number(m[1]), m[2]) }
    else if (kind === "gs") Prefs.set(arg, Prefs.get(arg, true) === false)
  }
  readonly property var defaultApps: [   // [pref key, mime types]; the terminal has no mime type
    ["default_browser", ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"]],
    ["default_files", ["inode/directory"]], ["default_terminal", []] ]
  function setDefaultApp(i, id) {
    const d = defaultApps[i - 1]; if (!d) return;
    const file = id.endsWith(".desktop") ? id : id + ".desktop";
    // one type per call: this xdg-mime glues a list into one broken line
    for (const mime of d[1]) Quickshell.execDetached(["xdg-mime", "default", file, mime]);
    Prefs.set(d[0], id);
  }
  // dark <-> light: the day / night theme of the chosen family (defaults: Catppuccin)
  // the partner comes from the palette on screen (any path may have set it: picker, IPC, rofi), the saved pair is the fallback
  function toggleDark() {
    const pr = split ? null : pairs.find(x => x.includes(currentPalette));
    themeSet(pr ? pr[Session.dark ? 0 : 1] : Session.dark ? Prefs.get("day_theme", "moonstone-light") : Prefs.get("night_theme", "moonstone-dark"))
  }
  // keep the schedule (daynight.lua reads day_theme / night_theme) inside the family on screen
  onCurrentPaletteChanged: {
    const pr = split ? null : pairs.find(x => x.includes(currentPalette));
    if (pr && Prefs.ready && (Prefs.get("day_theme", "") !== pr[0] || Prefs.get("night_theme", "") !== pr[1]))
      Prefs.setMany({ day_theme: pr[0], night_theme: pr[1] });
  }
  readonly property var scheduleKeys: ["darkmode_mode", "darkmode_night", "darkmode_day", "nightlight_mode", "nightlight_night", "nightlight_day"]
  // niri blocks the user keeps in their own files (terminal-settings > PROTECT): the setter refuses and says why instead of silently doing nothing
  function managedByFiles(keys) {
    for (const k of keys) if (NiriConf.locked(k)) {
      Quickshell.execDetached(["notify-send", "-a", "LWTS", "Managed by your niri files", "This setting is protected (terminal-settings > PROTECT). Change it in the niri file, or release it there."]);
      return true;
    }
    return false;
  }
  function oldSet(key, val) {
    if (managedByFiles([key])) return;
    Prefs.set(key, val);
    if (scheduleKeys.includes(key)) Quickshell.execDetached(["/usr/bin/luajit", home + "/.config/themes/daynight.lua", "apply"]);   // plans the next switch (systemd timer)
    else if (key === "font" || key === "mono" || key === "bar_font" || key === "ui_scale" || key === "icon_theme") retheme.restart();
    else if (key === "cursor_tone") Quickshell.execDetached([home + "/.local/bin/lwts-cursor-palette"]);   // rebuilt under the other name -> applyCursor via cursor.name
    else if (key === "cursor_theme" || key === "cursor_size") {
      if (val === "lwts-auto") Quickshell.execDetached([home + "/.local/bin/lwts-cursor-palette"]);   // builds it if missing (then cursor.name -> applyCursor)
      applyCursor();
    }
  }
  // niri through NiriConf, GTK through gsettings, the rest through ~/.icons/default; Prefs.cursorTheme resolves "lwts-auto" to lwts-auto-a|b
  function applyCursor() {
    const t = Prefs.cursorTheme, sz = Prefs.get("cursor_size", 24);
    Quickshell.execDetached(["sh", "-c", 'mkdir -p ~/.icons/default && printf "[Icon Theme]\\nInherits=%s\\n" "$1" > ~/.icons/default/index.theme; '
      + 'gsettings set org.gnome.desktop.interface cursor-theme "$1"; gsettings set org.gnome.desktop.interface cursor-size "$2"', "sh", t, String(sz)]);
    NiriConf.apply();
  }
  // the palette cursor was rebuilt under the other name (theme switch): push it everywhere
  Connections {
    target: Prefs
    function onCursorAutoNameChanged() { if (Prefs.get("cursor_theme", "") === "lwts-auto") Qt.callLater(root.applyCursor) }   // later: Prefs.cursorTheme re-evaluates after this handler
  }
  // input keys (Hyprland core/input.lua reads them from settings.toml): saved + applied live
  function setInput(obj) {
    if (managedByFiles(Object.keys(obj))) return;
    Prefs.setMany(obj);
    const m = { kb_layout: "kb_layout", kb_options: "kb_options", mouse_speed: "sensitivity", mouse_dpi: "mouse_dpi", mouse_accel: "accel_profile",
                kb_repeat_delay: "repeat_delay", kb_repeat_rate: "repeat_rate", natural_scroll: "natural_scroll",
                scroll_factor: "scroll_factor", left_handed: "left_handed", kb_numlock: "numlock_by_default",
                tp_tap: "tp_tap", tp_natural: "tp_natural", tp_dwt: "tp_dwt", tp_middle: "tp_middle", tp_off_with_mouse: "tp_off_with_mouse",
                tp_accel: "tp_accel", tp_speed: "tp_speed", tp_click: "tp_click", pt_accel: "pt_accel", pt_speed: "pt_speed", pt_middle_scroll: "pt_middle_scroll" };
    const parts = [];
    for (const k in obj) if (m[k]) parts.push(m[k] + " = " + (typeof obj[k] === "string" ? '"' + obj[k] + '"' : obj[k]));
    if ("mouse_accel" in obj) parts.push("force_no_accel = " + (obj.mouse_accel === "flat"));
    if ("scroll_btn" in obj) parts.push("scroll_method = \"" + (obj.scroll_btn === "off" ? "" : "on_button_down") + "\"", "scroll_button = " + (obj.scroll_btn === "extra" ? 276 : 275));
    if (parts.length) { NiriConf.apply(); hyprTouched() }
  }
  function hyprReload() { reload.restart() }
  // displays (Settings -> Displays): applied at once by the old engine, kept only after Keep in the dialog
  // (overlays/DisplayConfirm.qml); after 12 s the engine reverts by itself
  property string displayPending: ""   // output name while a change waits for Keep
  property real displayDeadline: 0
  // niri changes a monitor at runtime with `niri msg output` (no config write); Keep then saves it into settings.toml (dsp_* keys,
  // NiriConf puts them in lwts.kdl), Revert / the 12 s timeout puts the old values back at runtime
  property var vrrUndo: null   // kept for the Settings page; niri needs no modeset hop for vrr
  property var displayUndo: null   // { name, vals: { mode, scale, transform, vrr } } of the monitor before the change
  function _outArgs(name, what, v) {
    if (what === "mode") return ["mode", String(v).replace(/Hz$/, "")];
    if (what === "scale") return ["scale", String(v)];
    if (what === "transform") return ["transform", ({ 0: "normal", 1: "90", 2: "180", 3: "270", 4: "flipped", 5: "flipped-90", 6: "flipped-180", 7: "flipped-270" })[v] || String(v)];
    if (what === "vrr") return String(v) === "2" ? ["vrr", "--on-demand", "on"] : ["vrr", (v === 1 || v === "1" || v === true || v === "on") ? "on" : "off"];
    if (what === "position") { const p = String(v).split("x"); return ["position", "set", p[0], p[1]] }
    if (what === "bitdepth") return v === "" || v === undefined ? null : ["max-bpc", String(v)];   // "" = driver default: config only (no live way back)
    if (what === "enabled") return [(v === 1 || v === "1" || v === true || v === "on") ? "on" : "off"];
    return null;
  }
  // 0 off, 1 always on, 2 on demand (only while a window with the vrr rule is shown); the saved choice wins over the live state
  function vrrMode(m) {
    const s = Prefs.get("dsp_" + m.name.replace(/-/g, "_") + "_vrr", "");
    return (s === "" || s === undefined) ? (m.vrr ? 1 : 0) : (s === true || s === "true" ? 1 : Number(s) || 0);
  }
  function setDisplay(name, what, v) {
    if (managedByFiles(["dsp_" + name.replace(/-/g, "_") + "_" + what])) return;
    const m = System.monitors.find(x => x.name === name), a = _outArgs(name, what, v);
    if (m && what === "bitdepth" && !a) { Prefs.set("dsp_" + name.replace(/-/g, "_") + "_bitdepth", ""); NiriConf.apply(); return }   // driver default: takes effect at the next login
    if (!m || !a) return;
    if (!displayUndo) displayUndo = { name, mode: m.mode, scale: m.scale, transform: m.transform, vrr: vrrMode(m), pos: m.x + "x" + m.y,
                                      bitdepth: String(Prefs.get("dsp_" + name.replace(/-/g, "_") + "_bitdepth", "")) };
    pendingKeys = Object.assign(pendingKeys || {}, { [what]: v });
    Quickshell.execDetached(["niri", "msg", "output", name].concat(a));
    displayPending = name; displayDeadline = Date.now() + 12000; displayTimer.restart(); monRefresh.restart();
  }
  property var pendingKeys: ({})
  function keepDisplay() {
    if (displayPending && pendingKeys) {
      const k = "dsp_" + displayPending.replace(/-/g, "_") + "_", o = {};
      for (const w in pendingKeys) o[k + w] = pendingKeys[w];
      Prefs.setMany(o); NiriConf.apply();
    }
    displayPending = ""; displayTimer.stop(); displayUndo = null; pendingKeys = ({}); primaryUndo = null; customUndo = null; confirmOn = "";
  }
  function _restoreDisplay() {
    const u = displayUndo; if (!u) return;
    for (const [w, v] of [["mode", u.mode], ["scale", u.scale], ["transform", u.transform], ["vrr", u.vrr], ["position", u.pos], ["bitdepth", u.bitdepth]]) {
      const a = _outArgs(u.name, w, v); if (a) Quickshell.execDetached(["niri", "msg", "output", u.name].concat(a));
    }
    displayUndo = null; pendingKeys = ({});
  }
  // primary = at 0x0 and carries the bar: every monitor shifts by the new primary's offset (arrangement kept)
  property var primaryUndo: null
  function setPrimary(name) {
    const ms = System.monitors, p = ms.find(m => m.name === name); if (!p) return;
    const key = n => "dsp_" + n.replace(/-/g, "_") + "_position";
    const old = { primary_monitor: Prefs.get("primary_monitor", "") }, nw = { primary_monitor: name };
    for (const m of ms) { old[key(m.name)] = Prefs.get(key(m.name), ""); nw[key(m.name)] = (m.x - p.x) + "x" + (m.y - p.y) }
    primaryUndo = old; Prefs.setMany(nw); NiriConf.apply();
    displayPending = name; displayDeadline = Date.now() + 12000; displayTimer.restart(); monRefresh.restart();
  }
  function undoPrimary() { if (!primaryUndo) return; Prefs.setMany(primaryUndo); primaryUndo = null; NiriConf.apply() }
  // any other change that needs the Keep / Revert dialog (display modes of modules/screens): its own undo, run on Revert or timeout
  property var customUndo: null
  property string displaySel: ""   // the monitor selected on Settings -> Displays (modules read it for per-monitor rows)
  property string confirmOn: ""   // output the Keep / Revert dialog must use (one that stays on); "" = the focused one
  function confirmChange(what, undo, onOutput) { customUndo = undo; confirmOn = onOutput || ""; displayPending = what; displayDeadline = Date.now() + 12000; displayTimer.restart() }
  function undoCustom() { const u = customUndo; customUndo = null; confirmOn = ""; if (u) u() }
  function revertDisplay() { _restoreDisplay(); displayPending = ""; displayTimer.stop(); monRefresh.restart(); undoPrimary(); undoCustom() }
  Timer { id: displayTimer; interval: 12500; onTriggered: { root.displayPending = ""; monRefresh.restart(); root._restoreDisplay(); root.undoPrimary(); root.undoCustom() } }
  Timer { id: monRefresh; interval: 1500; onTriggered: System.refresh() }
  // every palette family has its wallpaper folder ~/Pictures/Wallpapers/<family>/ (gruvbox, rose-pine, ...):
  // switching the palette puts a random wallpaper from it (if the folder has any), the picker shows them first
  readonly property var ownFamilies: ["moonstone"]   // our own gem palettes: their default wallpapers are baked into LWTS
  function family(id) { return ownFamilies.concat(["gruvbox", "rose-pine", "kanagawa", "everforest", "tokyo-night", "catppuccin", "adwaita"]).find(f => (id || "").startsWith(f)) || "" }
  // the default wallpapers of an own family (a dark + a light pattern, themes/wallgen.py) live in ~/.local/share/lwts/wallpapers/<family>/; the older families keep their folder in Pictures
  readonly property string familyDir: !family(currentPalette) ? "" : ownFamilies.includes(family(currentPalette)) ? home + "/.local/share/lwts/wallpapers/" + family(currentPalette) : walls + "/" + family(currentPalette)
  // dark <-> light pairs: picking a palette makes its pair the day / night themes, so the Mode switch and the
  // schedule (settings.lua dm:toggle, daynight.lua) stay inside the chosen family
  readonly property var pairs: [["moonstone-light", "moonstone-dark"], ["gruvbox-light", "gruvbox-dark"], ["kanagawa-light", "kanagawa-dark"],
                                ["catppuccin-latte", "catppuccin-mocha"], ["tokyo-night-day", "tokyo-night"], ["rose-pine-dawn", "rose-pine"],
                                ["everforest-light", "everforest-dark"], ["one-light", "one-dark"], ["solarized-light", "solarized-dark"],
                                ["github-light", "github-dark"], ["ayu-light", "ayu-dark"], ["flexoki-light", "flexoki-dark"]]
  // Picker option "dark and light separately": day_theme / night_theme are chosen on their own, pairs are not enforced
  readonly property bool split: Prefs.get("palette_split", false) === true
  function isDark(p) {
    const h = p && p.colors && p.colors.length ? p.colors[0] : "";
    return !/^#[0-9a-f]{6}$/i.test(h) || parseInt(h.slice(1, 3), 16) * 0.299 + parseInt(h.slice(3, 5), 16) * 0.587 + parseInt(h.slice(5, 7), 16) * 0.114 <= 140;
  }
  function setPalette(id) {
    const pr = pairs.find(x => x.includes(id));
    if (pr) Prefs.setMany({ day_theme: pr[0], night_theme: pr[1] });
    else {   // no pair for this family: the palette becomes the day or the night theme by its own brightness, the other side stays
      const c = (palettes.find(x => x.id === id) || {}).colors, h = c ? c[0] : "";
      if (/^#[0-9a-f]{6}$/i.test(h)) {
        const lum = parseInt(h.slice(1, 3), 16) * 0.299 + parseInt(h.slice(3, 5), 16) * 0.587 + parseInt(h.slice(5, 7), 16) * 0.114;
        Prefs.set(lum > 140 ? "day_theme" : "night_theme", id);
      }
    }
    // one chain, theme first: in parallel the wallpaper was tinted with the OLD palette when it finished after the theme
    const f = family(id);
    Quickshell.execDetached(["sh", "-c", 'w=""; [ -n "$1" ] && w=$(find "$1" -maxdepth 1 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) | shuf -n1); '
                             + 'THEME_QUIET=1 python3 "$2" set "$3"; [ -n "$w" ] && THEME_QUIET=1 python3 "$2" wallpaper-set "$w"',
                             "sh", f ? walls + "/" + f : "", home + "/.config/themes/theme.py", id]);
  }
  function themeSet(id) { Quickshell.execDetached(["env", "THEME_QUIET=1", "python3", home + "/.config/themes/theme.py", "set", id]) }
  // wallpaper tint in the palette colours: theme.py re-renders the recoloured copy and re-sets it
  function setRecolor(v) { Prefs.set("recolor", v); retheme.restart() }
  function setDim(v) { Prefs.set("wall_dim", v); retheme.restart() }   // wallpaper drawn darker: theme.py renders a darker copy (the lock screen follows)
  Timer { id: retheme; interval: 200; onTriggered: root.themeSet(root.currentPalette) }   // re-render only, keep the wallpaper
  function setWallpaper(path) { Wallpaper.set(path) }
  // keys Hyprland reads from settings.toml (core/prefs.lua): saved there for the next start and applied live now
  readonly property var blurs: ({ off: [false, 8, 2], light: [true, 4, 1], normal: [true, 8, 2], strong: [true, 12, 3] })
  // the whole blur table from the saved choices (level or custom size / passes, then the fine tuning)
  function blurLua() {
    const lvl = Prefs.get("blur", "normal"), b = lvl === "custom" ? [true, Number(Prefs.get("blur_radius", 8)), Number(Prefs.get("blur_layers", 2))] : (blurs[lvl] || blurs.normal);
    return "blur = { enabled = " + b[0] + ", size = " + b[1] + ", passes = " + b[2] + ", noise = " + Number(Prefs.get("blur_noise", 0.03)) + ", brightness = " + Number(Prefs.get("blur_brightness", 0.9))
         + ", contrast = " + Number(Prefs.get("blur_contrast", 0.85)) + ", vibrancy = " + Number(Prefs.get("blur_vibrancy", 0.15)) + ", xray = " + (Prefs.get("blur_xray", false) === true) + " }";
  }
  function setHypr(obj) {
    Prefs.setMany(obj);
    const g = [], d = [];
    if ("gaps" in obj) g.push("gaps_out = " + obj.gaps);
    if ("border_width" in obj) g.push("border_size = " + obj.border_width);
    if ("round_windows" in obj) d.push("rounding = " + obj.round_windows);
    if (Object.keys(obj).some(k => k === "blur" || k.startsWith("blur_"))) d.push(blurLua())
    const parts = [];
    if (g.length) parts.push("general = { " + g.join(", ") + " }");
    if (d.length) parts.push("decoration = { " + d.join(", ") + " }");
    if (parts.length) { NiriConf.apply(); hyprTouched() }
    // opacity is baked into generated-colors.lua by theme.py (rules.lua reads it from there, not settings.toml
    // directly) — a bare reload alone kept re-reading the stale render, so the custom slider never stuck.
    if ("opacity" in obj) { themeSet(currentPalette); reload.restart() }
  }
  Timer { id: reload; interval: 400; onTriggered: { NiriConf.apply(); root.hyprTouched() } }
}

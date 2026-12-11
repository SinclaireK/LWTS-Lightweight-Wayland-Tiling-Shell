// The personalization drawer (desktop menu -> Personalize): tabs Wallpaper & Theme (one reel, Wallpapers | Themes) and Style (launcher/PersonalRows.qml). The launcher drop widens into a strip,
// windows are moved out of sight (empty workspace) so the desktop itself is the preview.
// Wallpaper: a strip of thumbnails, applied live while you move or hover (debounced); Enter / click keeps it, Esc / click outside restores.
// Palette: a reel (case-opening style): the cards slide under a fixed marker, the card under the marker is the choice and is shown live.
// A card is a family: dark and light side by side. Option "Dark and light apart": two reels, one theme per card, chosen on their own.
// Keys (forwarded by Launcher.qml): ← → choose, ↑ ↓ option switch / reels, Enter apply, Esc back. No hint text on screen.
// 2026-12-08 (user): wallpapers show as the reel (default) or as a Mac-style grid in groups (launcher/WallGrid.qml), switched by the Reel | Grid
// chips of the tools line (launcher/WallTools.qml: monitor, Reel | Grid, Add…, Folder; Prefs `wall_view`, shared by both places).
// `inWindow` = the same picker inside Settings > Wallpaper: no live preview (a click / Enter applies), no workspace jump, Esc / Up / Down
// belong to the Settings window (its tools line is a row of its own there).
// Per monitor: everything works on Wallpaper.targetOk ("" = all monitors).
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import qs.core
import qs.services
import qs.widgets

ColumnLayout {
  id: pk
  property bool inWindow: false
  readonly property bool gridView: Prefs.get("wall_view", "reel") === "grid"
  readonly property bool showGrid: (kind === "wallpaper" || (kind === "palette" && !split)) && gridView   // Themes too (one card per family; dark and light apart stays a pair of reels)
  readonly property var gridGroups: kind === "palette" ? [{ id: "themes", title: "Themes", files: famItems }] : groups
  onShowGridChanged: if (kind !== "") { if (showGrid) homeT.restart(); else Qt.callLater(() => reelA.spin(idx0)); if (!inWindow) Qt.callLater(() => keyHome().forceActiveFocus()) }
  property bool onTools: false      // drawer: the keyboard cursor is on the tools line (monitor, Add…, Folder)
  property string kind: ""          // wallpaper | palette (one tab, Tab / the segment switch) | style (the tabs of the drawer; Tab / the chips switch)
  readonly property bool reels: kind === "wallpaper" || kind === "palette"
  readonly property var kinds: ["wallpaper", "palette"]   // Style left the drawer (user 2026-12-08): it is Settings > Wallpaper > Style now
  property string lastReel: "wallpaper"   // the reel the first tab goes back to
  property string original: ""
  property bool origDark: true      // palette: the mode on screen when the picker opened
  property bool dirty: false        // a live preview was sent: Esc must send the original back
  signal done()
  spacing: Math.round(8 * Theme.geo)

  // ---- palette data ----
  readonly property bool split: kind === "palette" && Look.split
  property bool optsInBar: false      // set by the Launcher: the options are drawn in the screen bar
  property bool onSwitch: false     // the keyboard cursor is on the options bar above the reels
  property int optIdx: 0            // which option / chip of the bar
  readonly property var tints: [["off", "Off"], ["soft", "Soft"], ["full", "Full"]]   // wallpaper tint = Look.setRecolor
  readonly property var dims: [["off", "Off"], ["light", "Low"], ["strong", "High"]]   // wallpaper dimming = Look.setDim; chips 0-2 tint, 3-5 dim
  readonly property var dotsOpts: [["on", "On"], ["off", "Off"]]   // the dot grid baked into the wallpaper; chips 6-7
  function setDots(v) { Prefs.set("wallpaper_dots", v === "on"); dotsRe.restart(); warmSoon() }   // theme.py reads settings.toml: re-render only after the write (two set() in one tick lose the first)
  Timer { id: dotsRe; interval: 300; onTriggered: Look.setDim(Prefs.get("wall_dim", "off")) }
  // Themes: Dark | Light (chips 0-1) applies the family under the cursor in that mode at once (what you see is what you get); split: just the mode
  function setMode(m) {
    live.stop(); revertOther();
    const d = m === "dark";
    if (split) { origDark = d; if (d !== Session.dark) Session.toggleDark(); dirty = false; rebuild(); return }
    origDark = d; const id = curPalId(); if (!id) return;
    const it = reelItems(0)[Math.min(idx0, reelItems(0).length - 1)];
    if (it && it.pals.some(p => p.id === Look.currentPalette) && dirty === false) { if (d !== Session.dark) Session.toggleDark() }   // the family on screen: just the mode (setPalette would also draw a new wallpaper from the family folder)
    else Look.setPalette(id);
    original = id; appliedPal = id; dirty = false; applyFlash++;
  }
  function activateOpt() { if (kind === "palette") { if (optIdx < 2) setMode(optIdx === 0 ? "dark" : "light"); else Prefs.set("palette_split", !Look.split) } else if (optIdx < 3) { Look.setRecolor(tints[optIdx][0]); warmSoon() } else if (optIdx < 6) { Look.setDim(dims[optIdx - 3][0]); warmSoon() } else setDots(dotsOpts[optIdx - 6][0]) }
  function enterOpts() { live.stop(); optIdx = kind === "wallpaper" ? Math.max(0, tints.findIndex(t => t[0] === Prefs.get("recolor", "off"))) : (origDark ? 0 : 1); onSwitch = true }
  property int row: 0               // reel with the cursor: 0 = families / dark, 1 = light (split only)
  property int idx0: 0
  property int idx1: 0
  readonly property var darkItems: Look.palettes.filter(p => Look.isDark(p)).map(p => ({ label: p.label, pals: [p] }))
  readonly property var lightItems: Look.palettes.filter(p => !Look.isDark(p)).map(p => ({ label: p.label, pals: [p] }))
  function famName(pals) {   // the shared leading words: "Gruvbox Dark" + "Gruvbox Light" = "Gruvbox"
    if (pals.length < 2) return pals[0].label;
    const a = pals[0].label.split(" "), b = pals[1].label.split(" "); let n = 0;
    while (n < a.length && n < b.length && a[n] === b[n]) n++;
    return n > 0 ? a.slice(0, n).join(" ") : pals[0].label
  }
  readonly property var famItems: {   // one card per family: [dark, light]
    const out = [], used = ({});
    for (const p of Look.palettes) {
      if (used[p.id]) continue;
      const pr = Look.pairs.find(x => x.includes(p.id)), mid = pr ? (pr[0] === p.id ? pr[1] : pr[0]) : "";
      const mate = mid ? Look.palettes.find(q => q.id === mid) : null;
      used[p.id] = true; if (mate) used[mate.id] = true;
      const pals = mate ? (Look.isDark(p) ? [p, mate] : [mate, p]) : [p];
      out.push({ label: famName(pals), pals: pals });
    }
    return out
  }
  function reelItems(r) { return kind === "wallpaper" ? wallList : split ? (r === 0 ? darkItems : lightItems) : famItems }
  function palId(it) { return split ? it.pals[0].id : (it.pals.find(p => Look.isDark(p) === origDark) || it.pals[0]).id }   // a family keeps the mode on screen
  function idxOf(r, id) { return Math.max(0, reelItems(r).findIndex(it => it.pals.some(p => p.id === id))) }
  function activeIdx() { return row === 0 ? idx0 : idx1 }
  function setActive(v) { if (row === 0) idx0 = v; else idx1 = v }
  function reelOf(r) { return r === 1 ? reelB : reelA }
  function curPalId() { const l = reelItems(row); return l.length ? palId(l[Math.min(activeIdx(), l.length - 1)]) : "" }
  function rebuild() {   // start / option switched: cursor on the saved themes, reels spin in
    row = split ? (origDark ? 0 : 1) : 0;
    if (split) { idx0 = idxOf(0, Prefs.get("night_theme", original)); idx1 = idxOf(1, Prefs.get("day_theme", original)) }
    else idx0 = idxOf(0, original);
    Qt.callLater(() => { reelA.spin(idx0); reelB.spin(idx1) }); if (showGrid) homeT.restart();
  }
  Connections { target: Look; function onSplitChanged() { if (pk.kind === "palette") pk.rebuild() } }

  // wallpapers: the current palette's folder first, then the common ones
  // groups (the grid shows them, the reel runs through them flat): the theme family's folder, yours, live (video files, only with the livewall module)
  function files(m) { const a = []; for (let i = 0; i < m.count; i++) a.push(m.get(i, "filePath")); return a }
  readonly property string famTitle: { const f = Look.family(Look.currentPalette); return f ? f.replace(/-/g, " ") + " theme" : "Theme" }
  readonly property var groups: [{ id: "theme", title: famTitle, files: files(own) }, { id: "yours", title: "Your wallpapers", files: files(walls) },
                                 { id: "live", title: "Live", files: Modules.videoUrl !== "" ? files(vids) : [] }].filter(x => x.files.length > 0)
  readonly property var wallList: [].concat.apply([], groups.map(x => x.files))
  readonly property int count: kind === "wallpaper" ? wallList.length : reelItems(row).length
  // One picker for both: Tab / the chips switch Wallpaper <-> Theme. The kind switched away from keeps its live preview on screen (stash = what to
  // restore); Enter keeps the choice of the kind on screen, Esc puts everything back.
  property string stashWall: ""
  property string stashPal: ""
  function switchKind() { goKind(kinds[(kinds.indexOf(kind) + 1) % kinds.length]) }
  function goKind(k) {
    if (k === kind) return;
    live.stop();
    if (kind === "wallpaper") { if (dirty) stashWall = original } else if (kind === "palette" && dirty) stashPal = original;
    start(k, true);
  }
  function revertOther() {   // the previewed other kind goes back (Enter / Esc)
    if (kind !== "wallpaper" && stashWall) { if (target !== "" && !hadOwn) Wallpaper.unset(target); else Wallpaper.set(stashWall, target) }
    if (kind !== "palette" && stashPal) Look.themeSet(stashPal);
    stashWall = ""; stashPal = "";
  }
  function start(k, keep) {
    if (!keep) { stashWall = ""; stashPal = ""; warmSoon(); appliedWall = Wallpaper.origFor(Wallpaper.targetOk) || Look.currentWall; appliedPal = Look.currentPalette }
    kind = k; dirty = false; touched = false; onSwitch = false; if (!keep) origDark = Session.dark;
    if (k === "wallpaper" || k === "palette") lastReel = k;
    if (!reels) { original = ""; return }   // style: the rows are live, nothing to restore
    row = 0;
    onTools = false;
    if (k === "wallpaper") { if (!keep || target !== Wallpaper.targetOk) { target = Wallpaper.targetOk; hadOwn = target !== "" && !!Wallpaper.outs[target]; appliedWall = Wallpaper.origFor(target) }
                             original = stashWall || Wallpaper.origFor(target) || Look.currentWall; dirty = stashWall !== ""; stashWall = ""; idx0 = Math.max(0, wallIndex(original)); if (!showGrid) Qt.callLater(() => reelA.spin(idx0)); else homeT.restart() }
    else { original = stashPal || Look.currentPalette; dirty = stashPal !== ""; stashPal = ""; rebuild() }
    if (!inWindow) { keyHome().forceActiveFocus(); refocus.restart() }
  }
  // the folder models fill asynchronously: until the user moves, keep the highlight on the wallpaper that is set
  property bool touched: false
  function sync() {
    if (touched || kind !== "wallpaper") return;
    idx0 = Math.max(0, wallIndex(original));
    if (!showGrid) reelA.spin(idx0); else homeT.restart();
  }
  Timer { id: homeT; interval: 30; onTriggered: grid.startHome() }   // after the layout has its height
  onWallListChanged: Qt.callLater(sync)
  function keyHome() { return showGrid ? grid : reelA }
  Timer { id: refocus; interval: 400; onTriggered: pk.keyHome().forceActiveFocus() }   // after the workspace switch
  // the monitor the wallpaper goes to (Wallpaper.target, the tools line). Switching it puts a pending preview back first.
  property string target: ""
  property bool hadOwn: false        // the target had its own wallpaper when the picker started on it (Esc puts that back, else drops the preview)
  function revertWall() { if (kind === "wallpaper" && dirty && original) { if (target !== "" && !hadOwn) Wallpaper.unset(target); else Wallpaper.set(original, target) } dirty = false }
  Connections { target: Wallpaper; function onTargetOkChanged() { if (pk.kind === "wallpaper" && pk.target !== Wallpaper.targetOk) { live.stop(); pk.revertWall(); pk.start("wallpaper", true); pk.onTools = !pk.inWindow && pk.toolsKeys } } }
  property bool toolsKeys: false     // the last tools action came from the keys: the cursor stays on the line
  function wallIndex(path) { return wallList.indexOf(path) }
  function move(d) {
    const n = count; if (n < 1) return;
    if (showGrid) { setActive(Math.max(0, Math.min(n - 1, activeIdx() + d))); touched = true; live.restart(); return }
    setActive(((activeIdx() + d) % n + n) % n);   // endless: past the last card comes the first
    reelOf(row).shift(d, 240); touched = true; if (!inWindow) live.restart(); stepped()
  }
  // Easter egg: scrolling non-stop for a long time (777 steps in a run, each within 0.45 s of the last: about half a minute of non-stop scrolling): when it stops, the jackpot
  property int run: 0
  function stepped() { run++; runEnd.restart() }
  Timer { id: runEnd; interval: 450; onTriggered: { if (pk.run >= 777) Sounds.egg("reel-jackpot"); pk.run = 0 } }
  function switchRow() {   // split: Up / Down between the dark and the light reel
    row = 1 - row; touched = true; if (!inWindow) live.restart();
  }
  function gridHover(i) { if (i === idx0 && !onSwitch && !onTools) return; onSwitch = false; onTools = false; idx0 = i; touched = true; live.restart() }
  function gridClick(i) { onSwitch = false; onTools = false; idx0 = i; touched = true; apply() }
  function cardClicked(r, i) {   // a card under the marker is applied, any other one slides to the marker first
    onSwitch = false; row = r;
    if (i === activeIdx()) { apply(); return }
    setActive(i); reelOf(r).jump(i, 260); touched = true;
    if (inWindow) apply(); else live.restart();   // Settings: one click sets it (no preview on the desktop behind the window)
  }
  // Enter / a click on the card under the marker APPLIES it and the drawer stays open: the applied card gets a frame (appliedWall / appliedPal);
  // the cursor card keeps its accent outline. Esc / a click outside close it (and put back a preview that was not applied).
  property string appliedWall: ""
  property string appliedPal: ""
  property int applyFlash: 0
  function isApplied(item) {
    if (!item) return false;
    if (typeof item === "string") return item === appliedWall;
    return (item.pals || []).some(p => p.id === appliedPal || (split && (p.id === Prefs.get("night_theme", "") || p.id === Prefs.get("day_theme", ""))));
  }
  function apply() {   // click / Enter
    live.stop(); revertOther();
    if (kind === "palette") {
      const id = curPalId();
      if (split) {   // only that side changes; the other side keeps its theme
        Prefs.set(row === 0 ? "night_theme" : "day_theme", id);
        const keepOther = (row === 0) === origDark ? id : original;
        Look.themeSet(keepOther);   // the other mode's theme was only previewed: back to what is on screen
        original = keepOther;
      } else { Look.setPalette(id); original = id }
      appliedPal = id;
    } else { const w = wallList[idx0]; if (!w) return; Wallpaper.set(w, target, target === ""); original = w; appliedWall = w; hadOwn = target !== "" }
    dirty = false; applyFlash++;
  }
  function cancel() {   // Esc / click outside: back to what was there
    live.stop(); revertOther();
    revertWall();
    if (kind === "palette" && original && dirty) Look.themeSet(original);
    done();
  }
  function handleKey(e) {
    const k = e.key;
    if (inWindow) {   // Settings: Left / Right / Enter on the reel (Up / Down only between the split reels); the rest is the window's
      if (k === Qt.Key_Left) move(-1); else if (k === Qt.Key_Right) move(1);
      else if (showGrid && (k === Qt.Key_Up || k === Qt.Key_Down)) { const j = grid.vstep(idx0, k === Qt.Key_Up ? -1 : 1); if (j < 0 || j === idx0) return false; idx0 = j; touched = true }
      else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) apply();
      else if (split && k === Qt.Key_Down && row === 0) switchRow(); else if (split && k === Qt.Key_Up && row === 1) switchRow();
      else return false;
      return true;
    }
    if (k === Qt.Key_Backspace) { cancel(); return true }   // back, like Esc
    if (!reels) { if (k === Qt.Key_Escape) { cancel(); return true } return personalL.item ? personalL.item.key(e) : false }
    if (onTools) {   // the tools line (drawer, Wallpaper): Left / Right, Enter acts, Up = the options bar, Down = the grid
      if (k === Qt.Key_Escape) cancel();
      else if (k === Qt.Key_Up) { onTools = false; enterOpts() }
      else if (k === Qt.Key_Down) { onTools = false; touched = true }
      else { toolsKeys = true; const r = tools.key(k); toolsKeys = false; return r }
      return true;
    }
    if (showGrid && !onSwitch) {   // the grid: arrows move over the thumbnails (preview), Up off the top row = the tools line
      if (k === Qt.Key_Left || k === Qt.Key_Right) move(k === Qt.Key_Left ? -1 : 1);
      else if (k === Qt.Key_Up || k === Qt.Key_Down) { const j = grid.vstep(idx0, k === Qt.Key_Up ? -1 : 1); if (j < 0) onTools = true; else if (j !== idx0) { idx0 = j; touched = true; live.restart() } }   // the tools line (Reel | Grid) is there for Themes too
      else if (k === Qt.Key_Return || k === Qt.Key_Enter) apply();
      else if (k === Qt.Key_Escape) cancel();
      else return false;
      return true;
    }
    if (onSwitch) {   // the options bar: Enter / Space sets, Left / Right between chips, Down goes back to the reel
      if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activateOpt();
      else if (k === Qt.Key_Left) optIdx = Math.max(0, optIdx - 1);
      else if (k === Qt.Key_Right) optIdx = Math.min(kind === "wallpaper" ? 7 : 2, optIdx + 1);
      else if (k === Qt.Key_Down) { onSwitch = false; onTools = true }
      else if (k === Qt.Key_Escape) cancel();
      else if (k !== Qt.Key_Up) return false;
    }
    else if (k === Qt.Key_Up) { if (split && row === 1) switchRow(); else onTools = true }
    else if (k === Qt.Key_Down) { if (split && row === 0) switchRow() }
    else if (k === Qt.Key_Right || k === Qt.Key_Down) move(1);
    else if (k === Qt.Key_Left || k === Qt.Key_Up) move(-1);
    else if (k === Qt.Key_Return || k === Qt.Key_Enter) apply();
    else if (k === Qt.Key_Escape) cancel();
    else return false;
    return true;
  }

  TapHandler { enabled: !pk.inWindow; acceptedButtons: Qt.RightButton | Qt.BackButton; onTapped: pk.cancel() }   // mouse: right click / the Back button = back to Settings
  // preview speed: theme.py `warm` renders the tinted / dimmed / dotted copy of every wallpaper in the background (low priority), so a wallpaper
  // preview is a cache hit; run on open and after an option change. The debounce is short because a theme apply costs ~0.15 s and theme.py skips stale picks.
  function warmSoon() { warmT.restart() }
  Timer { id: warmT; interval: 700; onTriggered: Quickshell.execDetached(["env", "THEME_QUIET=1", "python3", Quickshell.env("HOME") + "/.config/themes/theme.py", "warm"]) }
  Timer { id: live; interval: pk.kind === "palette" ? 260 : 140
          onTriggered: { if (pk.inWindow) return; if (pk.kind === "palette") { pk.dirty = true; Look.themeSet(pk.curPalId()) }
                         else { const w = pk.wallList[pk.idx0]; if (w && w !== pk.original) { pk.dirty = true; Wallpaper.set(w, pk.target) } } } }

  FolderListModel {
    id: own
    folder: Look.familyDir ? "file://" + Look.familyDir : ""
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    showDirs: false
  }
  FolderListModel {
    id: walls
    folder: "file://" + Look.walls
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
    showDirs: false
  }
  FolderListModel {
    id: vids
    folder: Modules.videoUrl !== "" ? "file://" + Look.walls : ""
    nameFilters: ["*.mp4", "*.webm", "*.mkv", "*.mov"]
    showDirs: false
  }

  // ---- palette cards ----
  PickerOpts {   // the tabs are in the bar (bar/Bar.qml) when there is one; the options of the reels are always here
    Layout.fillWidth: true
    picker: pk
    part: pk.inWindow ? "kinds" : pk.optsInBar ? "opts" : "all"
    visible: pk.kind !== "" && (!pk.optsInBar || pk.reels)
  }
  WallTools {
    id: tools
    visible: pk.reels && !pk.inWindow
    lite: pk.kind === "palette"   // Themes: only Reel | Grid
    Layout.fillWidth: true; Layout.leftMargin: Math.round(16 * Theme.geo); Layout.rightMargin: Math.round(16 * Theme.geo); Layout.topMargin: Math.round(4 * Theme.geo)
    keyOn: pk.onTools
    onOpened: pk.cancel()
  }
  WallGrid {
    id: grid
    pk: pk
    visible: pk.showGrid
    Layout.fillWidth: true; Layout.leftMargin: pk.inWindow ? 0 : Math.round(16 * Theme.geo); Layout.rightMargin: pk.inWindow ? Math.round(6 * Theme.geo) : Math.round(16 * Theme.geo); Layout.preferredHeight: visible ? implicitHeight : 0
    maxH: Math.max(260, (pk.Window.window ? pk.Window.window.height : 1000) * 0.46)
  }
  PaletteReel {
    id: reelA
    picker: pk
    visible: pk.reels && !pk.showGrid
    Layout.fillWidth: true; Layout.preferredHeight: Math.round(124 * Theme.geo)
    rowIdx: 0; items: pk.kind === "wallpaper" ? pk.wallList : pk.split ? pk.darkItems : pk.famItems; selected: pk.idx0
  }
  Loader {   // the Style tab, built only when it is shown (Settings embeds this picker without it)
    id: personalL
    active: !pk.reels && pk.kind !== ""
    visible: active
    Layout.fillWidth: true; Layout.preferredHeight: item ? item.implicitHeight : 0
    sourceComponent: PersonalRows { host: pk }
  }
  PaletteReel {
    id: reelB
    picker: pk
    visible: pk.split
    Layout.fillWidth: true; Layout.preferredHeight: Math.round(124 * Theme.geo)
    rowIdx: 1; items: pk.lightItems; selected: pk.idx1
  }
}

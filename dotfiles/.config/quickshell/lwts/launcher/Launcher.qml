// Launcher (Super+Space): a drop out of the bar — at the bar's centre or under the cursor 
// = "center" | "cursor"). Focus always stays in the input: empty = Quick settings, typing = apps + calculator,
// Backspace to empty = Quick settings again. Esc / click outside / workspace switch / Super+Space closes.
// Search: ↑ ↓ select, Enter = jump to the open window or launch (Shift/Ctrl+Enter, middle click = a new window; calculator: copy), Ctrl+P / right click pin.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.services
import qs.widgets
import qs.settings

// Lives inside the bar window (bar.hostOpen grows it): the drop and the bar are one surface, one blur, no seam.
Item {
  id: win
  required property var home     // the bar window
  property var floater: null     // FloatHost: used when the cursor is on a monitor without the bar
  property var bar: home         // the current host; open() moves the launcher between the two
  signal details(string panel)   // a tile asked for its panel (popups, step 5)
  visible: false
  anchors.fill: parent
  // click anywhere else = close (Hyprland focus grab on the bar window)
  // active once the drop has settled: a grab started while the window is still resizing is cleared at once
  Connections {   // fullscreen plate: the ClickAway plate sits on Bottom, under the video, so the host catches the click itself
    target: win.bar
    enabled: !!win.bar.catchClicks && drop.settled && !win.closingNow && !win.wsGuard && !Wallpaper.adding
    function onClickedAway() { if (win.picker !== "") win.pickerView?.cancel(); else win.close() }
  }
  ClickAway { windows: [win.bar]; active: drop.settled && !win.closingNow && win.picker === "" && !win.wsGuard; onCleared: win.close() }   // not while the picker moves workspaces
  // Settings close like the launcher: Esc, the gear, or a click outside (no × button)

  readonly property bool atBottom: Prefs.barPosition === "bottom"
  property bool settings: false
  // settings: adaptive compact - a share of the screen, within sane limits (2560x1440 -> 900x620, 1920x1080 -> 806x594)
  readonly property int settingsW: Math.max(760, Math.min(1040, Math.round((bar.screen ? bar.screen.width : 1920) * 0.5)))   // v5: wide window - six tabs and long rows fit without scrolling or paging   // was up to 900: rows left a wide empty middle; tabs scroll instead
  readonly property int settingsH: Math.max(520, Math.min(740, Math.round((bar.screen ? bar.screen.height : 1080) * 0.7)))   // the bar surface is barH + 760 tall: stay inside it (bar on top or bottom)
  readonly property bool typing: query.text !== ""   // anything typed (search or Settings filter): the header's date and time fade, the field takes the full width
  // the time shade (calendar + notifications) is a mode of this very drop: Tab from Quick settings morphs the drop into it, no second drop
  property bool timeMode: false
  property bool timeOpen: false   // asked by open(): applied in show()
  readonly property bool searching: !settings && !timeMode && browse === "" && query.text !== ""
  readonly property string mode: timeMode ? "time" : settings ? "settings" : searching ? "search" : "quick"
  readonly property real timeW: timeLoader.item ? timeLoader.item.dropWidth + 8 : 420   // the panel's drop width counts 12 px margins, here 16. Until the time page is loaded the drop stays at the Quick settings width (the old 620 placeholder laid the Quick page out at 620 inside a 420 drop after a Tab: the cut-off chips / dots bug)
  function focusMain() { if (timeMode) { if (timeLoader.item) timeLoader.item.forceActiveFocus() } else query.forceActiveFocus() }
  // pages of the drop: Quick settings (search / Settings live there), Notifications (+ calendar), Notes; the header's pager and Tab step through them
  readonly property var pageIds: Modules.enabled("notes") ? ["quick", "notif", "notes"] : ["quick", "notif"]
  readonly property var pageNames: ({ quick: "Quick settings", notif: "Notifications", notes: "Notes" })
  property string timePage: "notif"
  readonly property string page: timeMode ? timePage : "quick"
  function setPage(id) { if (id === "quick") setTime(false); else { timePage = id; setTime(true) } }
  function pageStep(d) { const n = pageIds.length; setPage(pageIds[(Math.max(0, pageIds.indexOf(page)) + d + n) % n]) }
  function setTime(v) { if (timeMode === v || !visible || closingNow) return; timeMode = v; query.text = ""; Qt.callLater(focusMain) }
  function toggleTime(ax) { if (visible && !closingNow) { if (timeMode) close(); else setPage("notif") } else { timePage = "notif"; open(true, ax, true) } }
  // preview strip (Settings -> Wallpaper / Palette): windows go to an empty workspace and come back afterwards
  ClickAway { windows: [win.bar]; active: drop.settled && !win.closingNow && win.picker !== "" && !win.wsGuard && !Wallpaper.adding; onCleared: win.pickerView?.cancel() }   // picker: a click on the desktop / another window = close (the preview is undone); not while the Add… file chooser has focus
  property string picker: ""
  readonly property var pickerView: pickerLoader.item
  readonly property var settingsPage: settingsLoader.item
  property bool settingsWarm: false
  // settingsWarm stays false: pre-building Settings cost ~41 MB resident
  property int savedWs: -1
  property bool wsGuard: false
  readonly property string mon: bar.screen ? bar.screen.name : ""
  function openPicker(k) {   // on the bar's monitor, whichever monitor has focus
    savedWs = Compositor.focusedWorkspace ? Compositor.focusedWorkspace.idx : -1;
    picker = k; pickerView.start(k);
    wsGuard = true;
    // go to the empty workspace niri always keeps last on this monitor, so the wallpaper shows without windows in front
    Compositor.act(["focus-monitor", mon]); Compositor.focusWorkspace(Compositor.lastIdx(mon));
  }
  function closePicker() {
    if (picker === "") return;
    picker = ""; query.forceActiveFocus();   // keys back to the input (the strip had them)
    if (savedWs > 0) { wsGuard = true; Compositor.focusWorkspace(savedWs) }
    guardOff.restart();
  }
  Timer { id: guardOff; interval: 600; onTriggered: win.wsGuard = false }
  // the drawer's Style tab shows the real windows (glass, gaps, shadows live on them); the reel tab uses the empty workspace
  Connections { target: win.pickerView; ignoreUnknownSignals: true
    function onKindChanged() { if (win.picker === "" || !win.pickerView) return; win.wsGuard = true; guardOff.restart()
      if (win.pickerView.reels) Compositor.focusWorkspace(Compositor.lastIdx(win.mon)); else if (win.savedWs > 0) Compositor.focusWorkspace(win.savedWs) } }
  Binding { target: win.bar; property: "optsSource"; value: win.pickerView; when: win.picker !== "" && !win.bar.floating }   // the picker's options live in the bar
  Binding { target: win.bar; property: "holdKeys"; value: win.picker !== "" || win.wsGuard || refocus.running }
  Binding { target: Wallpaper; property: "bdHold"; value: win.picker !== "" }   // no backdrop re-render while the picker previews
  // after Hyprland applies a setting / reloads, take the keyboard back for a moment (Exclusive), then OnDemand again
  Timer { id: refocus; interval: 1200 }
  Connections { target: Look; function onHyprTouched() { if (win.visible) { refocus.restart(); query.forceActiveFocus() } } }
  property string settingsOnly: ""   // "appearance" = Personalization (the desktop menu): that one section alone
  function toggleSettings() { settings = !settings; if (!settings) settingsOnly = ""; query.text = ""; settingsPage?.reset(); query.forceActiveFocus() }
  function openPersonalization() { settingsOnly = "appearance"; open(); settingsLoader.asynchronous = false; if (!settings) toggleSettings(); settingsOnly = "appearance"; settingsLoader.asynchronous = true; if (settingsPage) settingsPage.section = 0 }
  // Spotlight in the bar (user 2026-11-26): the field + icons sit ON the bar strip (its centre is empty since the clock moved right); the drop below holds only results / grid / notes / clipboard
  readonly property bool inBar: !bar.floating && !atBottom && !settings && picker === ""
  readonly property bool headerOn: false   // Spotlight (user 2026-11-26): no header on the bar strip (the clock moved to the bar's right end and the header overlapped it)
  // Spotlight browse modes, the icons right of the field (Mac Tahoe: Applications / Files / Actions / Clipboard; ours: apps grid, notes, clipboard)
  property string browse: ""   // "" = plain search | "apps" = the app grid | "notes" (NotesPane) | "clip" (ClipPane); same drop, same style
  property int gridPage: 0
  readonly property int gridCols: 6
  readonly property int gridRows: 4
  readonly property var gridApps: browse === "apps" ? Apps.search(query.text) : []
  readonly property int gridPages: Math.max(1, Math.ceil(gridApps.length / (gridCols * gridRows)))
  readonly property var gridShown: gridApps.slice(gridPage * gridCols * gridRows, (gridPage + 1) * gridCols * gridRows)
  // page change in the app grid: the new page slides in from the side it comes from (40 px) and fades in; Motion.off = instant
  property int lastPage: 0
  property int pageDir: 1
  property real pageK: 1
  NumberAnimation { id: pageAnim; target: win; property: "pageK"; from: 0; to: 1; duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enterCurve }
  onGridPageChanged: { pageDir = gridPage > lastPage ? 1 : -1; lastPage = gridPage; pageAnim.restart() }
  property real wheelAcc: 0   // touchpads send many small steps: one page per notch (120)
  function gridWheel(dy) { wheelAcc += dy; if (Math.abs(wheelAcc) < 120) return; const d = wheelAcc > 0 ? -1 : 1; wheelAcc = 0; gridPage = Math.max(0, Math.min(gridPages - 1, gridPage + d)); sel = 0 }
  function setBrowse(b) { browse = browse === b ? "" : b; gridPage = 0; sel = 0; query.text = ""; query.forceActiveFocus() }
  function gridMove(dx, dy) {
    const n = gridShown.length; if (!n) return;
    let i = sel + dx + dy * gridCols;
    if (i < 0) { if (gridPage > 0) { gridPage--; sel = Math.min(gridShown.length - 1, i + gridCols * gridRows) } else sel = 0; return }
    if (i >= n) { if (gridPage < gridPages - 1) { gridPage++; sel = Math.min(gridShown.length - 1, i - gridCols * gridRows) } else sel = n - 1; return }
    sel = i;
  }
  readonly property int headH: Math.round(40 * Theme.scale)
  // the search row never glides: when its place or width changes (first letter, Settings on/off) it fades out, jumps, fades back in
  readonly property real edgeL: drop.x   // left edge of the panel: pop-up cards step aside to the left of it
  property real swap: 1
  property int swapPause: 0
  SequentialAnimation {
    id: swapAnim
    PropertyAction { target: win; property: "swap"; value: 0 }
    PauseAnimation { duration: win.swapPause }
    NumberAnimation { target: win; property: "swap"; to: 1; duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve }
  }
  onTypingChanged: { swapPause = 0; swapAnim.restart() }
  onSettingsChanged: { swapPause = Math.round(Motion.dropOpen * 0.75); swapAnim.restart() }   // wait until the drop has changed size
  property real fly: 0   // 0 = the time sits in the bar, 1 = in the search row
  NumberAnimation on fly { id: flyAnim; running: false; duration: Motion.dropOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curve }
  function flyTo(v) { flyAnim.stop(); flyAnim.to = v; flyAnim.from = fly; flyAnim.start() }
  Binding { target: win.bar; property: "clockFlying"; value: false }   // Spotlight: the bar keeps its date + time (no clock flies into the launcher any more)
  property real anchorX: -1   // centre of the drop, local px; -1 = screen centre
  property int sel: 0
  readonly property var apps: searching && Prefs.get("spot_apps", true) !== false ? Apps.search(query.text).slice(0, 8) : []
  readonly property bool calcOn: searching && Prefs.get("spot_calc", true) !== false && !!Calc.result
  // ---- Spotlight, Mac structure (user 2026-11-26): buttons Apps (Ctrl+1) | Actions (Ctrl+3) | Clipboard (Ctrl+4); notes have no button,
  // they are found by their text in the plain search, "New note" is an action. Extra rows after the apps: actions, then notes.
  property string armed: ""   // a confirm action asked once (Restart / Shut Down / Log Out): Enter again runs it
  Timer { id: disarm; interval: 2500; onTriggered: win.armed = "" }
  function ipc(args) { Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call"].concat(args)) }
  readonly property var actionsAll: [
    { title: "New Note", icon: "note-pencil", keys: "notes write", need: () => Modules.enabled("notes"), act: () => win.openNote("+") },
    { title: "Lock Screen", icon: "lock", act: () => { win.close(); Session.power("lock") } },
    { title: "Sleep", icon: "moon", keys: "suspend", act: () => { win.close(); Session.power("sleep") } },
    { title: "Restart", icon: "arrow-clockwise", keys: "reboot", confirm: true, act: () => { win.close(); Session.power("reboot") } },
    { title: "Shut Down", icon: "power", keys: "power off poweroff", confirm: true, act: () => { win.close(); Session.power("poweroff") } },
    { title: "Log Out", icon: "sign-out", keys: "logout exit", confirm: true, act: () => { win.close(); Session.power("logout") } },
    { title: "Screenshot", icon: "camera", keys: "shot capture", act: () => { win.close(); win.ipc(["shot", "area"]) } },
    { title: "Record GIF", icon: "gif", keys: "video screen", act: () => { win.close(); win.ipc(["shot", "gif"]) } },
    { title: "System Settings", icon: "gear", keys: "preferences", act: () => win.macOpen("general") },
    { title: "Wallpaper & Theme", icon: "image", keys: "personalize appearance", act: () => win.openPersonalization() },
    { title: "Dark Mode", icon: "circle-half", keys: "light theme", act: () => Session.toggleDark() },
    { title: "Do Not Disturb", icon: "bell-slash", keys: "focus notifications dnd", act: () => Notifs.toggleDnd() },
    { title: "Clear Clipboard", icon: "broom", keys: "clipboard history", need: () => Modules.enabled("clipboard"), act: () => { win.close(); win.ipc(["clip", "clear"]) } },
  ].filter(a => !a.need || a.need())
  function actMatch(q, n) {
    q = (q || "").trim().toLowerCase();
    return actionsAll.filter(a => q === "" || (a.title + " " + (a.keys || "")).toLowerCase().indexOf(q) >= 0).slice(0, n).map(a => Object.assign({ kind: "action" }, a));
  }
  readonly property var extras: browse === "actions" ? actMatch(query.text, 99)
    : searching ? (Prefs.get("spot_actions", true) !== false ? actMatch(query.text, 3) : []).concat(Prefs.get("spot_notes", true) !== false && notesFind.item ? notesFind.item.find(query.text, 3).map(x => ({ kind: "note", icon: "note", title: x.title, sub: x.sub, id: x.id })) : []) : []
  readonly property int rows: browse === "actions" ? extras.length : (calcOn ? 1 : 0) + apps.length + extras.length
  function runExtra(x) {
    if (x.kind === "note") { openNote(x.id); return }
    if (x.confirm && armed !== x.title) { armed = x.title; disarm.restart(); return }
    armed = ""; x.act();
  }
  property string notesOpen: ""   // the note to show when the notes pane loads ("+" = a new one)
  function openNote(id) { notesOpen = id; query.text = ""; sel = 0; browse = "notes" }

  function toggle(fromBar) { visible && !closingNow ? close() : open(fromBar) }
  property bool closingNow: false
  // `launcher_position` (Settings -> Bar & launcher -> Opens): a drop out of the bar at its centre / left / right /
  // under the cursor, or a floating plate at the cursor / the screen centre. A monitor without the bar always gets a
  // plate at the cursor; a right click on the bar (fromBar) always gets a drop.
  function open(fromBar, ax, time) {
    if (visible && !closingNow) return;
    timeOpen = !!time;
    query.text = ""; sel = 0; settings = false; settingsPage?.reset(); quick.reset(); browse = ""; gridPage = 0; armed = ""; if (notesFind.item) notesFind.item.reload();
    const pos = Prefs.get("launcher_position", "center");
    const plateMode = pos === "plate" || pos === "screen";
    const fs = OsdState.fullscreenFocused;   // over a fullscreen window the bar window cannot be lifted reliably (keys went to the video): a fresh Overlay plate
    Pointer.locate((x, y) => {
      const s = Quickshell.screens.find(s => x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height);
      const onBarScreen = !!s && !!home.screen && s.name === home.screen.name;
      win.host(s && floater && (!onBarScreen || (plateMode && !fromBar)) ? floater : home, s);
      home.catchClicks = fs; if (floater) floater.catchClicks = fs;
      if (bar.floating) {
        if (pos === "screen" && onBarScreen) { anchorX = -1; bar.cy = Math.round(s.height * 0.3) + 30 }
        else { anchorX = x - s.x; bar.cy = y - s.y }
      } else if (pos === "left") anchorX = 0;
      else if (pos === "right") anchorX = width;
      else if (pos === "center" && !fromBar) anchorX = -1;
      else { const lx = x - bar.screen.x - bar.margins.left; anchorX = lx >= 0 && lx <= width ? lx : -1 }
      if (time && ax >= 0 && !bar.floating) anchorX = ax;   // the time shade hangs under the clock
      if (fs && !bar.floating) { fsShow.restart(); home.remapOverlay() } else win.show();
    });
  }
  Timer { id: fsShow; interval: 700; onTriggered: win.show() }   // fallback; normally the bar's overlayReady (frames are ticking on Overlay) shows it
  Connections { target: win.home; function onOverlayReady() { if (fsShow.running) { fsShow.stop(); win.show() } } }   // after the bar surface is back (on Overlay)
  function search(t) { open(); query.text = t }
  // Settings now open the Mac-style window (overlays/MacSettings.qml, MOCK, user 2026-11-26); the in-launcher Settings are parked
  // behind openSettingsOld / openSettingsIdOld (SettingsNew.qml untouched)
  property var macSettings: null
  readonly property var macIds: ({ system: "general", devices: "keyboard", preferences: "apps", personalization: "appearance" })
  readonly property var macOrder: ["general", "wifi", "bluetooth", "network", "sound", "notifications", "keyboard", "apps", "storage", "power", "general", "gaming", "about"]
  function macOpen(id) { close(true); if (macSettings) macSettings.open(macIds[id] || id || "general") }
  function openSettings(section) {
    if (typeof section === "string" && isNaN(Number(section))) { openSettingsId(section); return }
    macOpen(macOrder[Number(section)] || "general")
  }
  function openSettingsId(id) { macOpen(id) }
  function openSettingsOld(section) {
    if (typeof section === "string" && isNaN(Number(section))) { openSettingsIdOld(section); return }
    open(); settingsLoader.asynchronous = false; if (!settings) toggleSettings(); settingsLoader.asynchronous = true;
    if (section > 0 && settingsPage) settingsPage.section = section
  }
  function openSettingsIdOld(id) {
    open(); settingsLoader.asynchronous = false; if (!settings) toggleSettings(); settingsLoader.asynchronous = true;
    if (id && settingsPage) {
      let idx = (settingsPage.sections || []).findIndex(s => s.id === id);
      if (idx < 0 && id === "wifi") idx = (settingsPage.sections || []).findIndex(s => s.id === "network");
      if (idx >= 0) settingsPage.section = idx;
    }
  }
  // over a fullscreen video the keyboard goes back to it only after Esc is released (the browser sees the held key on focus-in and leaves fullscreen)
  Timer { id: grabOff; interval: 220; onTriggered: win.bar.grab = false }
  property bool handingOff: false   // closing for the time drop (Tab): its own header takes over, so this one goes at once (no second date / time on top)
  function show() { grabOff.stop(); handingOff = false; fly = 0; flyTo(1); closingNow = false; bar.hostOpen = true; bar.grab = true; home.handoff = false; timeMode = timeOpen; visible = true; query.forceActiveFocus(); if (timeMode) Qt.callLater(focusMain); drop.open() }
  function close(handoff) { if (!visible || closingNow) return; handingOff = !!handoff; flyTo(0); closingNow = true; if (picker !== "") pickerView?.cancel(); if (handoff && bar === home) { grabOff.stop(); home.handoff = true; bar.grab = false } else if (bar.overFs) grabOff.restart(); else bar.grab = false; drop.close() }
  // the bar opens its bottom border where the drop flows out of it
  Component.onCompleted: bar.launcherDrop = drop   // the bar opens its frame where the drop flows out
  function host(h, s) {   // move to the bar window or to the floating one (on screen s)
    if (h.floating) h.screen = s;
    if (h === bar) return;
    bar.launcherDrop = null; bar.grab = false;
    bar = h; parent = h.contentItem; h.launcherDrop = drop;
  }
  Connections { target: Compositor; function onFocusedWorkspaceIdChanged() { if (win.picker === "" && !win.wsGuard && !win.settings) win.close() } }

  function launch(i, fresh) {   // fresh = a new window even when the app is already open (Shift/Ctrl+Enter, middle click, Shift+click)
    if (browse === "actions") { const x = extras[i]; if (x) runExtra(x); return }
    if (calcOn && i === 0) { Calc.copy(); close(); return }
    const k = i - (calcOn ? 1 : 0), a = apps[k];
    if (a) { if (fresh) Apps.launch(a); else Apps.open(a); close(); return }
    const x = extras[k - apps.length]; if (x) runExtra(x)
  }

  Droplet {
    id: drop
    readonly property real targetW: win.picker !== "" ? Math.min(win.width - 2 * Theme.gap, 920) : win.timeMode ? win.timeW : win.settings ? win.settingsW : win.browse === "notes" ? 660 : 560   // Spotlight width (notes: list + editor)
    fullWidth: targetW
    contentWidth: targetW   // Tab quick <-> settings: the settings page laid out per frame at 60 Hz was the stutter
    // size changes (Tab, search, picker) glide without overshoot: a spring here grew past the target and shrank back
    Behavior on fullWidth { enabled: drop.settled; NumberAnimation { duration: Motion.dropOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curve } }
    fullHeight: win.inBar ? (content.implicitHeight > 0 ? content.implicitHeight + 18 : 12) : content.implicitHeight + (win.settings || win.picker !== "" ? 32 : 18)   // plate: 9 px over and under the field (centred)   // in the bar with nothing below: a 12 px bulge (user: more bulge)
    onClosed: { win.home.catchClicks = false; if (win.floater) win.floater.catchClicks = false; win.visible = false; win.closingNow = false; if (win.bar.floating) win.bar.hostOpen = false }
    flip: win.atBottom && !win.bar.floating
    growWidth: !win.inBar   // Spotlight in the bar: the drop grows down out of the bar, not out of its centre
    plate: !!win.bar.floating
    Behavior on fullHeight { enabled: drop.settled; NumberAnimation { duration: Motion.dropOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curve } }
    anchorX: win.anchorX   // under the cursor; flush with a bar end only when it does not fit (Droplet)
    y: win.bar.floating ? Math.round(Math.max(8, Math.min(win.height - fullHeight - 8, win.bar.cy - 30)))   // top just above the cursor: it lands on the input, the plate grows down
     : win.atBottom ? win.height - win.bar.barH - height : win.bar.barH

    ColumnLayout {
      id: content
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: win.settings || win.picker !== "" ? 16 : 10; topMargin: win.settings || win.picker !== "" ? 16 : win.inBar ? 8 : 9 }   // Spotlight: the field sits right under the bar (user: no empty space on top)   // Spotlight thin (user: "too fat"); Settings / picker keep the air
      spacing: Math.round(12 * Theme.geo)

      Item { visible: win.picker === "" && !win.headerOn && !win.inBar; Layout.fillWidth: true; Layout.preferredHeight: Math.round(26 * Theme.geo) }   // the search row floats above (root level); this keeps its place in the drop when there is no header

      Rectangle {   // Nothing: the search field is a line, not a box
        visible: win.picker === "" && !win.inBar && (win.settings || win.browse !== "" || win.searching)   // Spotlight: no rule under an empty field; none when the field is in the bar
        Layout.fillWidth: true; Layout.topMargin: win.headerOn ? Math.round(4 * Theme.geo) : -6; Layout.bottomMargin: win.headerOn ? -4 : 0; implicitHeight: 1; color: Theme.edge
      }

      Loader {   // built only while open (Settings + Picker held ~66 MB idle)
        id: pickerLoader
        active: win.picker !== ""
        visible: active
        Layout.fillWidth: true
        Layout.topMargin: win.picker !== "" ? -10 : 0   // the collapsed input row leaves its spacing: top and bottom gaps of the picker equal
        // done (Esc / click outside / Folder): the WHOLE drop closes. It used to close only the picker and leave an empty Spotlight open; its
        // ClickAway plate (Bottom layer) then ate the next right click on the desktop: "the picker opens every other time" (2026-12-08)
        sourceComponent: Picker { optsInBar: !win.bar.floating; onDone: { win.closePicker(); if (!win.closingNow) win.close() } }
      }

      Loader {
        id: settingsLoader
        // built once in the background after start and kept: Tab then knows the page height at once (it grew to settingsH
        // and shrank back while loading) and nothing is built mid-animation (the stutter)
        active: win.settings || win.settingsWarm
        asynchronous: true   // 2300 lines of QML: built synchronously it froze the width animation
        visible: win.settings && win.picker === ""
        Layout.fillWidth: true
        Layout.preferredHeight: item ? Math.min(win.settingsH, item.wantedHeight) : win.settingsH
        sourceComponent: SettingsNew {
          only: win.settingsOnly
          onPick: k => win.openPicker(k)
          onRefocus: query.forceActiveFocus()
          filter: win.settings ? query.text : ""
        }
      }

      Loader {   // the time shade: calendar + notifications (popups/TimePanel.qml), built only in this mode
        id: timeLoader
        active: win.timeMode
        visible: active
        Layout.fillWidth: true
        source: "../popups/TimePanel.qml"
        onLoaded: { item.width = Qt.binding(() => timeLoader.width); item.tab = Qt.binding(() => win.timePage); if (win.timeMode) item.forceActiveFocus() }
      }
      Connections { target: timeLoader.item; ignoreUnknownSignals: true
        function onCloseMe() { win.close() }
        function onPage(d) { win.pageStep(d) } }   // Tab / Shift+Tab: the next / previous page, the same drop morphs

      QuickSettings {
        id: quick
        visible: false   // Spotlight (2026-11-26): Quick settings moved to the Control Center; kept for its keys/state only
        Layout.fillWidth: true
        Layout.preferredWidth: drop.contentWidth - Math.round(32 * Theme.geo)   // pinned to the drop's content width (the drop margin is 16 per side): once the Quick page stayed laid out at the time shade width (616) inside a 420 drop
        Layout.maximumWidth: drop.contentWidth - Math.round(32 * Theme.geo)
        onCloseRequested: win.close()
        onDetails: p => { win.close(true); win.details(p) }
      }

      Loader { id: notesFind; active: Modules.enabled("notes"); source: "NotesFind.qml"; visible: false }   // notes in the plain search (module kept behind a Loader)
      Column {   // results: calculator first, then apps, then actions and notes (Mac); the actions list (Ctrl+3)
        visible: (win.searching || win.browse === "actions") && win.rows > 0
        Layout.fillWidth: true
        spacing: Math.round(4 * Theme.geo)
        Repeater {
          model: win.rows
          MouseArea {
            id: row
            required property int index
            readonly property bool isCalc: win.calcOn && index === 0 && win.browse !== "actions"
            readonly property int k: index - (win.calcOn && win.browse !== "actions" ? 1 : 0)
            readonly property var app: isCalc || win.browse === "actions" ? null : win.apps[k] || null
            readonly property var extra: isCalc || app ? null : win.browse === "actions" ? win.extras[index] : win.extras[k - win.apps.length] || null
            width: parent.width; height: Math.round(28 * Theme.geo)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onEntered: win.sel = index
            onClicked: m => { if (m.button === Qt.RightButton) { if (app) Apps.togglePin(app) } else win.launch(index, m.button === Qt.MiddleButton || !!(m.modifiers & (Qt.ShiftModifier | Qt.ControlModifier))) }
            Row {   // Nothing: no grey plate for the picked row - its dot lights up and the name turns white
              anchors { left: parent.left; leftMargin: Math.round(9 * Theme.geo); verticalCenter: parent.verticalCenter }
              spacing: Math.round(9 * Theme.geo)
              Rectangle {   // the calculator row: a dot marks the picked row (lit = accent, off = faint)
                visible: row.isCalc
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2
                color: win.sel === row.index ? Theme.accent : Theme.dim
                opacity: win.sel === row.index ? 1 : 0.35
              }
              AppIcon {   // an app: its own icon as a dot matrix; lit = picked. No icon in the theme: the kind glyph below
                id: appPic
                property string src: row.app ? (Quickshell.iconPath(row.app.icon || "", true) || "file:///usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg") : ""   // an app with no icon of its own: the theme's generic one
                visible: !row.isCalc && !row.extra && src !== ""
                anchors.verticalCenter: parent.verticalCenter
                source: src; size: 26
                tint: false   // user 2026-12-11: the icon theme's own colours, no ink engine
                ink: win.sel === row.index ? Theme.accent : Theme.text
              }
              UiKindIcon {   // an app without an icon: its kind as a dot glyph (browser, game, terminal ...); lit = picked
                visible: !row.isCalc && !row.extra && appPic.src === ""
                anchors.verticalCenter: parent.verticalCenter
                kind: row.app ? Kinds.ofEntry(row.app) : "other"
                color: win.sel === row.index ? Theme.accent : Theme.text
                opacity: win.sel === row.index ? 1 : 0.6
                faint: 0.14
              }
              UiNum {   // calculator result: Doto numerals
                visible: row.isCalc
                anchors.verticalCenter: parent.verticalCenter
                text: "= " + Calc.result; color: Theme.accent; size: Theme.tTitle3
              }
              Item {   // action / note: a line icon in the app icon's place
                visible: !!row.extra; width: Math.round(26 * Theme.geo); height: Math.round(26 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: row.extra ? row.extra.icon : ""; color: win.sel === row.index ? Theme.accent : Theme.text; opacity: win.sel === row.index ? 1 : 0.7 }
              }
              Text {
                visible: !row.isCalc
                anchors.verticalCenter: parent.verticalCenter
                text: row.app ? row.app.name : row.extra ? (win.armed === row.extra.title ? row.extra.title + "? Enter again" : row.extra.title) : ""
                color: row.extra && win.armed === row.extra.title ? Theme.red : win.sel === row.index ? Theme.text : Theme.dim
                font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody   // Nothing: mono caps list
              }
            }
            Text {   // action / note: its kind on the right (Mac: the result's type), mono caps dim
              visible: !!row.extra
              anchors { right: parent.right; rightMargin: Math.round(11 * Theme.geo); verticalCenter: parent.verticalCenter }
              text: row.extra ? (row.extra.kind === "note" ? "Note" : "Action") : ""; color: Theme.dim
              font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption
            }
            Rectangle {   // pinned: a small square instead of the pin icon
              id: pinMark
              visible: !!row.app && Apps.pinned(row.app)
              width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); color: Theme.dim
              anchors { right: parent.right; rightMargin: Math.round(11 * Theme.geo); verticalCenter: parent.verticalCenter } }
            Row {   // open now: a lit dot (+ the window count when more than one); Enter jumps there, Shift+Enter / middle click opens a new window
              id: runMark
              readonly property int n: row.app ? Apps.windowsOf(row.app).length : 0
              visible: n > 0
              spacing: Math.round(5 * Theme.geo)
              anchors { right: pinMark.visible ? pinMark.left : parent.right; rightMargin: pinMark.visible ? Math.round(8 * Theme.geo) : Math.round(11 * Theme.geo); verticalCenter: parent.verticalCenter }
              Text { visible: runMark.n > 1; anchors.verticalCenter: parent.verticalCenter; text: runMark.n
                     color: win.sel === row.index ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
              Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.accent }
            }
          }
        }
      }
      Item {   // Spotlight app grid (Tab / Ctrl+1 / the squares icon): pages of 6 x 4, never scrolls. Arrows pick, Enter opens, wheel / PgUp PgDn pages
        visible: win.browse === "apps" && !win.settings && win.picker === ""
        clip: true   // the sliding page stays inside the drop
        Layout.fillWidth: true
        implicitHeight: visible ? grid.implicitHeight + (win.gridPages > 1 ? Math.round(18 * Theme.geo) : 0) : 0
        WheelHandler { onWheel: e => win.gridWheel(e.angleDelta.y) }
        Grid {
          id: grid
          width: parent.width
          columns: win.gridCols
          opacity: win.pageK
          transform: Translate { x: (1 - win.pageK) * 40 * win.pageDir }
          readonly property real cw: width / win.gridCols
          Repeater {
            model: win.gridShown
            MouseArea {
              id: cell
              required property var modelData
              required property int index
              readonly property bool picked: win.sel === index
              width: grid.cw; height: Math.round(76 * Theme.geo)
              hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
              onEntered: win.sel = index
              onWheel: w => win.gridWheel(w.angleDelta.y)   // a MouseArea eats the wheel: page here
              onClicked: m => { if (m.button === Qt.RightButton) Apps.togglePin(modelData); else { if (m.button === Qt.MiddleButton) Apps.launch(modelData); else Apps.open(modelData); win.close() } }
              Rectangle { anchors { fill: parent; margins: Math.round(3 * Theme.geo) } radius: Theme.radiusInner; color: "transparent"
                          border.width: 1; border.color: cell.picked ? Theme.text : "transparent" }   // Nothing: the picked app = an outline, no plate
              AppIcon {
                id: gi
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(10 * Theme.geo) }
                source: Quickshell.iconPath(cell.modelData.icon || "", true) || "file:///usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg"
                size: 32; tint: false; ink: cell.picked ? Theme.accent : Theme.text   // own colours, no ink engine (user 2026-12-11)
              }
              Text {
                anchors { horizontalCenter: parent.horizontalCenter; top: gi.bottom; topMargin: Math.round(6 * Theme.geo) }
                width: parent.width - Math.round(10 * Theme.geo); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: cell.modelData.name; color: cell.picked ? Theme.text : Theme.dim
                font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption
              }
              Rectangle { visible: Apps.windowsOf(cell.modelData).length > 0; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.accent
                          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(4 * Theme.geo) } }   // running
            }
          }
        }
        Row {   // page dots
          visible: win.gridPages > 1
          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
          spacing: Math.round(5 * Theme.geo)
          Repeater { model: win.gridPages; Rectangle { required property int index; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.text; opacity: index === win.gridPage ? 1 : 0.2
                       MouseArea { anchors { fill: parent; margins: -5 } cursorShape: Qt.PointingHandCursor; onClicked: { win.gridPage = parent.index; win.sel = 0 } } } }   // click a dot = that page
        }
      }
      Loader {   // Spotlight: notes (module notes): list + editor, the pane used by the old time shade
        id: notesLoader
        active: win.browse === "notes" && Modules.enabled("notes") && !win.settings && win.picker === ""
        visible: active
        Layout.fillWidth: true; Layout.preferredHeight: item ? Math.max(Math.round(300 * Theme.geo), item.implicitHeight) : Math.round(300 * Theme.geo)
        source: "NotesSpot.qml"   // same structure as the clipboard view (user 2026-11-26); the old NotesPane stays for the time shade
        onLoaded: { item.q = Qt.binding(() => query.text); Qt.callLater(() => { const it = notesLoader.item; if (!it) return; if (win.notesOpen === "+") it.create(); else if (win.notesOpen !== "") it.openId(win.notesOpen); win.notesOpen = "" }) }
      }
      Connections { target: notesLoader.item; ignoreUnknownSignals: true; function onBack() { query.forceActiveFocus() } }   // Esc in the editor = keys back to the field (the list)
      Loader {   // Spotlight: clipboard history (module clipboard)
        id: clipLoader
        active: win.browse === "clip" && Modules.enabled("clipboard") && !win.settings && win.picker === ""
        visible: active
        Layout.fillWidth: true
        source: "ClipPane.qml"
        onLoaded: item.q = Qt.binding(() => query.text)
      }
      Connections { target: clipLoader.item; ignoreUnknownSignals: true; function onDone() { win.close() } }
      Text {
        visible: win.searching && win.rows === 0
        text: "Nothing found"
        color: Theme.dim; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody
      }
    }
  }
  RowLayout {   // input with a morphing mode icon. Root level: with the header it sits between the date and the time (on the bar strip),
                // otherwise it takes the place of the first row in the drop. The picker collapses it but keeps it alive (an invisible input loses the keyboard)
    id: searchRow
    readonly property real hx: drop.x + (win.headerOn ? 24 : win.settings || win.picker !== "" ? 16 : 12)   // header: same left edge as the rows' text (16 + 8)
    readonly property real hw: drop.width - (win.headerOn ? 48 : win.settings || win.picker !== "" ? 32 : 24)
    x: win.headerOn && !win.typing ? hx + hdr.dateW + 16 : hx
    y: win.inBar ? Math.round((win.bar.barH + 12 - 26) / 2) : win.headerOn ? 3 + (win.headH - 26) / 2 : drop.y + (win.settings || win.picker !== "" ? 16 : 9)   // in the bar: centred on bar + the 12 px bulge
    width: win.headerOn && !win.typing ? Math.max(Math.round(90 * Theme.geo), hw - hdr.dateW - hdr.clockW - Math.round(32 * Theme.geo)) : hw
    height: win.picker === "" ? 26 : 0
    opacity: (win.picker === "" && drop.opened && !win.timeMode ? 1 : 0) * win.swap * (win.inBar ? Math.min(1, drop.p) : drop.contentIn)   // plate: fades in with the drop's content (shown at once it stuck out below the still-growing plate)
    transform: Translate { y: win.inBar ? (1 - Math.min(1, drop.p)) * -10 : 0 }   // in the bar: field + icons come down out of the bar with the drop
    enabled: !win.timeMode   // the time shade has no search: the hidden field must not take clicks or the keyboard
    clip: win.picker !== ""
    spacing: Math.round(9 * Theme.geo)
        MouseArea {   // mode icon: Quick settings / Search / Settings morph into each other; click = Settings on / off
          implicitWidth: Math.round(18 * Theme.geo); implicitHeight: Math.round(18 * Theme.geo)
          cursorShape: Qt.PointingHandCursor
          onClicked: win.macOpen("general")
          opacity: 1   // Spotlight: the lens is always there
          Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve } }
          Repeater {
            model: [["magnifying-glass", "quick"], ["magnifying-glass", "search"], ["gear", "settings"]]
            Icon {
              required property var modelData
              readonly property bool on: win.mode === modelData[1]
              anchors.centerIn: parent; name: modelData[0]; color: Theme.subtext0; font.pixelSize: Theme.iconMd
              opacity: on ? 1 : 0; rotation: on ? 0 : 90; scale: on ? 1 : 0.6
              Behavior on opacity { NumberAnimation { duration: Motion.duration } }
              Behavior on rotation { NumberAnimation { duration: Motion.duration * 1.6; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
              Behavior on scale { NumberAnimation { duration: Motion.duration } }
            }
          }
        }
        TextInput {
          id: query
          Layout.fillWidth: true
          font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody   // spec: Inter input (mono is never for inputs)
          color: Theme.text
          selectionColor: Theme.overlay1; selectedTextColor: Theme.text
          cursorDelegate: Rectangle { width: 1; color: Theme.text }
          clip: true
          onTextChanged: { win.sel = 0; win.gridPage = 0; Calc.input = text }
          Text {   // placeholder
            visible: !query.text
            text: win.settings ? "Filter settings" : win.browse === "apps" ? "Search apps" : win.browse === "clip" ? "Search clipboard" : win.browse === "actions" ? "Search actions" : win.browse === "notes" ? "Search notes" : "Search"
            color: Theme.subtext0; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
          }
          Keys.onPressed: e => {
            if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { if (win.picker !== "") pickerView.switchKind(); else if (win.settings) win.toggleSettings(); else if (e.key === Qt.Key_Tab) win.setBrowse("apps"); else win.toggleSettings() }   // Spotlight: Tab = the app grid on / off, Shift+Tab = Settings
            else if (!win.settings && win.picker === "" && (e.modifiers & Qt.ControlModifier) && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) {   // Ctrl+1 apps, Ctrl+2 notes, Ctrl+3 clipboard
              if (e.key === Qt.Key_1) win.setBrowse("apps"); else if (e.key === Qt.Key_2) { if (Modules.enabled("notes")) win.setBrowse("notes") } else if (Modules.enabled("clipboard")) win.setBrowse("clip") }
            else if (win.browse === "actions" && !win.settings && win.picker === "") {
              if (e.key === Qt.Key_Escape) win.setBrowse("actions");
              else if (e.key === Qt.Key_Down) win.sel = Math.min(win.sel + 1, win.rows - 1);
              else if (e.key === Qt.Key_Up) win.sel = Math.max(win.sel - 1, 0);
              else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.launch(win.sel, false);
              else return;
            }
            else if (win.browse === "notes" && !win.settings && win.picker === "") { if (e.key === Qt.Key_Escape) win.setBrowse("notes"); else if (!notesLoader.item || !notesLoader.item.handleKey(e)) return }
            else if (win.browse === "clip" && !win.settings && win.picker === "") { if (e.key === Qt.Key_Escape) win.setBrowse("clip"); else if (!clipLoader.item || !clipLoader.item.handleKey(e)) return }
            else if (win.browse === "apps" && !win.settings && win.picker === "") {
              if (e.key === Qt.Key_Escape) win.setBrowse("apps");
              else if (e.key === Qt.Key_Left) win.gridMove(-1, 0); else if (e.key === Qt.Key_Right) win.gridMove(1, 0);
              else if (e.key === Qt.Key_Up) win.gridMove(0, -1); else if (e.key === Qt.Key_Down) win.gridMove(0, 1);
              else if (e.key === Qt.Key_PageDown) { win.gridPage = Math.min(win.gridPages - 1, win.gridPage + 1); win.sel = 0 }
              else if (e.key === Qt.Key_PageUp) { win.gridPage = Math.max(0, win.gridPage - 1); win.sel = 0 }
              else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { const a = win.gridShown[win.sel]; if (a) { if (e.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)) Apps.launch(a); else Apps.open(a); win.close() } }
              else return;
            }   // in a picker Tab = Wallpaper <-> Theme (Esc / Backspace = back); Tab = the shade (calendar + notifications), Shift+Tab = Settings, Tab in Settings = back
            else if (win.picker !== "") { if (!pickerView.handleKey(e)) return }
            else if (win.settings) { if (!settingsPage?.handleKey(e)) { if (e.key === Qt.Key_Escape) win.close(); else return } }
            else if (e.key === Qt.Key_Escape) win.close();
            else if (!win.searching) return;   // Spotlight: nothing below an empty field
            else if (e.key === Qt.Key_Down) win.sel = Math.min(win.sel + 1, win.rows - 1);
            else if (e.key === Qt.Key_Up) win.sel = Math.max(win.sel - 1, 0);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.launch(win.sel, !!(e.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)));
            else if (e.key === Qt.Key_P && (e.modifiers & Qt.ControlModifier)) { const a = win.apps[win.sel - (Calc.result ? 1 : 0)]; if (a) Apps.togglePin(a) }
            else return;
            e.accepted = true;
          }
          Keys.onReleased: e => { if (win.mode === "quick") quick.handleRelease(e) }
        }

        Row {   // Spotlight browse icons (Mac Tahoe: right of the field): app grid, notes, clipboard history. Ctrl+1 / 2 / 3
          visible: !win.settings && win.picker === ""
          Layout.alignment: Qt.AlignVCenter
          spacing: 2
          UiIconButton { size: 24; icon: "squares-four"; on: win.browse === "apps"; onClicked: win.setBrowse("apps") }
          UiIconButton { visible: Modules.enabled("notes"); size: 24; icon: "note-pencil"; onClicked: win.setBrowse("notes"); on: win.browse === "notes" }   // notes (user's pick; actions live in the plain search)
          UiIconButton { visible: Modules.enabled("clipboard"); size: 24; icon: "clipboard-text"; onClicked: win.setBrowse("clip"); on: win.browse === "clip" }
        }
        Item {   // the bar's time, carried into the search row (launcher v2): slides from the bar's clock while the drop grows
          id: clockSlot
          Layout.alignment: Qt.AlignVCenter
          implicitWidth: clockRow.implicitWidth; implicitHeight: clockRow.implicitHeight
          visible: false   // Spotlight: no clock in the search row (the bar shows it)
          Row {
            id: clockRow
            spacing: Math.round(3 * Theme.geo)
            readonly property var from: win.bar.floating || !win.bar.clockItem ? null : win.bar.clockItem.mapToItem(win, 0, 0)
            readonly property var to: clockSlot.mapToItem(win, 0, 0)
            transform: Translate { x: clockRow.from ? (clockRow.from.x - clockRow.to.x) * (1 - win.fly) : 0; y: clockRow.from ? (clockRow.from.y - clockRow.to.y) * (1 - win.fly) : 0 }
            opacity: clockRow.from ? 1 : win.fly
            SystemClock { id: lClock; precision: SystemClock.Minutes }
            UiNum { id: lNum; text: Qt.formatDateTime(lClock.date, (Prefs.get("clock_24h", true) ? "HH:mm" : "h:mm AP")) }
            Rectangle { y: 1; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.mark; opacity: win.bar.unread > 0 ? 1 : 0 }   // unread dot travels with the time
          }
        }
      }

  ShadePager {   // between the date and the time: the page name, one dot per page, arrows (Quick settings: while the field is empty; it takes the place when typing)
    x: win.headerOn ? searchRow.hx + hdr.dateW + 16 : searchRow.hx
    y: searchRow.y - 1
    width: win.headerOn ? Math.max(Math.round(90 * Theme.geo), searchRow.hw - hdr.dateW - hdr.clockW - Math.round(32 * Theme.geo)) : searchRow.hw
    visible: opacity > 0
    opacity: win.picker === "" && !win.settings && drop.opened && (win.timeMode || (win.headerOn && !win.typing)) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve } }
    text: win.pageNames[win.page]
    count: win.pageIds.length
    index: Math.max(0, win.pageIds.indexOf(win.page))
    onStep: d => win.pageStep(d)
  }
  LaunchHeader {   // over the bar strip and the top of the drop
    id: hdr
    launcher: win
    visible: win.headerOn && win.picker === "" && drop.opened && !win.handingOff
    x: drop.x + 24; width: drop.width - Math.round(48 * Theme.geo)
    y: 3
    height: win.headH
  }
}

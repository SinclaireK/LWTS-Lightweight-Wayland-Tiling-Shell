// Top bar, macOS layout with the Nothing skin (user 2026-11-26; old layout: backup/files/lwts/bar/Bar.qml.before-macbar).
// Left: logo menu (session dots) | workspace dots | active app name. Centre: empty. Right: live activities, tray, layout, sound, battery / BT / network,
// search (launcher), Control Center (popups/ControlCenter.qml), date + time (click = calendar + notifications). Floating plate; flush in game mode.
// Clicks that open a panel only emit `panel(name, x)`: popups (step 5) own the panels, the bar owns nothing else.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import Quickshell.Networking
import qs.core
import qs.services
import qs.widgets

PanelWindow {
  id: bar
  signal panel(string name, real x)   // x: centre of the clicked module in screen coordinates
  signal menu(var handle, real x)     // tray app menu as a drop (popups/TrayMenuPanel.qml)
  signal quick()                     // a popup asks for the launcher the way the hotkey opens it (same place, not under the cursor)
  signal launch()                    // right click on the bar (not on a module with its own) = launcher
  readonly property int unread: Notifs.unread
  readonly property int urgency: Notifs.urgency   // 0 low, 1 normal, 2 critical

  visible: Prefs.ready && !remap && !screensFlip
  // a monitor turned off / on (display modes, unplug): the surface on the vanished screen is gone for good, so drop the window
  // for a moment and map it again on the screen the binding below picks now (user 2026-11-29: the bar vanished after Second only)
  property bool screensFlip: false
  Connections { target: Quickshell; function onScreensChanged() { bar.screensFlip = true; screensBack.restart() } }
  Timer { id: screensBack; interval: 250; onTriggered: bar.screensFlip = false }
  anchors { top: Prefs.barPosition !== "bottom"; bottom: Prefs.barPosition === "bottom"; left: true; right: true }
  readonly property int edge: Theme.flush ? 0 : Math.max(2, Math.round(Theme.gap / 3))   // top margin follows the gaps (12 -> 4)   // top margin follows the gaps (12 -> 4)
  margins { top: edge; bottom: edge; left: Theme.flush ? 0 : Theme.gap; right: Theme.flush ? 0 : Theme.gap }
  // the window also hosts the drops (launcher, popups): one surface = one blur, no seam where they join the bar
  readonly property int barH: Prefs.barHeight
  property bool hostOpen: false        // a drop is out: the window grows down (up for a bottom bar) to hold it
  property bool grab: false            // keyboard to the open drop
  // launcher <-> shade (Tab): the closing drop hands the keyboard to the opening one; dropping Exclusive even for one
  // tick gave the window under the shell the keyboard for 80-300 ms and the first key went there. Cleared by the opener.
  property bool handoff: false
  onHandoffChanged: if (handoff) handoffEnd.restart()
  Timer { id: handoffEnd; interval: 1500; onTriggered: bar.handoff = false }   // safety net: the opener never came
  // drops register themselves; the open one opens the frame (notch) and joins the input mask
  property Item launcherDrop: null
  property bool popupFlying: false      // the time drop carries the time (Popups); hides the same blocks as clockFlying
  property bool clockFlying: false     // the launcher carries the bar's time into its search row (launcher v2): the bar's date + time hide meanwhile
  readonly property Item clockItem: clockText
  property Item popupDrop: null
  property Item toastDrop: null        // notification pop-ups, under the dot (can be out together with another drop)
  property Item wsDrop: null           // workspace OSD (popups/WsDrop.qml): out for ~0.8 s on a switch, takes no input
  readonly property Item dropItem: launcherDrop && launcherDrop.opened ? launcherDrop : popupDrop && popupDrop.opened ? popupDrop : null
  readonly property Item toastItem: toastDrop && toastDrop.opened ? toastDrop : null
  readonly property Item wsItem: wsDrop && wsDrop.opened ? wsDrop : null
  readonly property real toastX: toastItem ? toastItem.x : 0
  readonly property real toastW: toastItem ? toastItem.width : 0
  // a drop flush with an end of the bar squares that corner of the bar (the edge goes straight down)
  readonly property bool squareLeft: [dropItem, toastItem].some(d => !!d && d.flushLeft)
  readonly property bool squareRight: [dropItem, toastItem].some(d => !!d && d.flushRight)
  readonly property real dotX: dot.mapToItem(strip, dot.width / 2, 0).x
  property string popupPanel: ""

  implicitHeight: barH + Math.round(760 * Theme.geo)   // constant: resizing the layer surface on every open / close flickers
  exclusiveZone: Session.barHidden ? -1 : barH   // Smart Hide (settings_spec 3.2): no reserved space while hidden
  mask: Region { item: bar.appearV > 0.01 && Curtain.barK > 0.5 ? stripHit : null;   // stripHit, not strip: a Region does not follow a Translate (the bar came back from the curtain unclickable)
    Region { item: bar.dropItem } Region { item: bar.toastItem } Region { item: bar.catchClicks && bar.lift ? catcher : null } }
  // over a fullscreen window: the launcher re-creates this surface straight on Overlay (a live surface changing layer does not get
  // the keyboard), and the whole surface takes input so a click outside the drop closes it (ClickAway sits on Bottom, under the video)
  property bool remap: false
  property bool catchClicks: false
  signal clickedAway()
  // over a fullscreen window the bar strip slides in / out with the drop (it is on Overlay only while a drop is out)
  property real appearV: 1
  Behavior on appearV { enabled: bar.overFs; NumberAnimation { id: appearAnim; duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve
    onRunningChanged: if (!running) bar.maybeRelease() } }
  // open: the strip slides in first (Launcher.fsShow gives it its 250 ms), then the drop grows out of it; close: the drop folds
  // into the strip, then the strip slides out, and only then the surface goes back under the video (Top)
  // A surface under a fullscreen window gets no frame callbacks, so it renders nothing there. Moving it to Overlay and starting the
  // animations at once makes them run (time-based) before the first frame: the bar pops in with a delay and no animation. So the
  // animations wait until frames are really ticking on Overlay (FrameAnimation = the window's frame clock), then overlayReady() fires.
  property bool remapping: false
  property int framesSeen: 0
  signal overlayReady()
  function remapOverlay() {
    releaseFs.stop();
    if (remapping) return;
    if (overFs || fsPre) { overFs = true; appearV = 1; overlayReady(); return }   // already on Overlay (pre-lifted): nothing to wait for
    remapping = true; appearV = 0; overFs = true; framesSeen = 0; frameWatch.running = true; remapFallback.restart()
  }
  function finishRemap() { if (!remapping) return; remapping = false; frameWatch.running = false; remapFallback.stop(); appearV = 1; overlayReady() }
  FrameAnimation { id: frameWatch; running: false; onTriggered: { if (++bar.framesSeen >= 3) bar.finishRemap() } }
  Timer { id: remapFallback; interval: 600; onTriggered: bar.finishRemap() }   // no frames at all: go on anyway
  function maybeRelease() { if (overFs && !remapping && appearV === 0 && !lift && !appearAnim.running) { overFs = false; if (!bar.fsHere) fsPre = false; appearV = bar.fsHere ? 0 : 1 } }   // stays invisible under the video: the last committed buffer must not be a visible strip
  // Moving a surface that sits under a fullscreen window to Overlay takes 0.1 - 1 s (no frame callbacks there), so the drop's animation ran
  // before anything was on screen. So the bar is lifted to Overlay AHEAD, as soon as a fullscreen window is focused (strip invisible,
  // out of the input mask), and a launcher / popup then finds it ready. Not in game mode (an extra surface above a game costs direct scanout).
  property bool fsPre: false
  // The bar lives on ONE monitor: a fullscreen window on another monitor (focus follows the mouse) must not hide it - only a fullscreen
  // window focused on THIS bar's output counts (OsdState.fullscreenFocused alone is global: the focused window of whichever output).
  readonly property bool fsHere: OsdState.fullscreenFocused && Compositor.focusedOutput === (bar.screen ? bar.screen.name : "")
  onFsHereChanged: {
    if (bar.lift || bar.remapping) return;
    if (bar.fsHere) { if (!bar.fsPre && !Theme.game) { bar.appearV = 0; bar.fsPre = true } }
    else { bar.fsPre = false; if (!bar.overFs) bar.appearV = 1 }
  }
  MouseArea { id: catcher; anchors.fill: parent; z: -1; acceptedButtons: Qt.AllButtons; onPressed: bar.clickedAway() }
  // niri: OnDemand focus comes only on click and Top sits under fullscreen windows, so while a drop is open
  // (launcher, popups, quick settings) the bar is Overlay + Exclusive; clicks outside are caught by ClickAway
  property var optsSource: null         // the open picker (Launcher.qml binds it): its options replace the window title in the middle
  property bool holdKeys: false        // kept for the picker (Launcher.qml binds it); Exclusive is now on for every open drop
  // Latched: a grab takes the keyboard from the window, niri then reports no focused window and fullscreenFocused
  // goes false at once - the bar would drop back under the video. So the state is read ONCE when a drop opens and
  // kept until it is gone (+ 500 ms for the close animation).
  property bool overFs: false
  readonly property bool lift: grab || handoff || !!dropItem
  onLiftChanged: { if (lift) { releaseFs.stop(); if (!overFs && bar.fsHere) remapOverlay(); else if (overFs) appearV = 1 } else { releaseFs.restart(); maybeRelease() } }
  readonly property bool shown: !!dropItem
  onShownChanged: if (overFs) appearV = shown ? 1 : 0
  Timer { id: releaseFs; interval: 1000; onTriggered: { bar.overFs = false; bar.appearV = 1 } }   // safety net only
  WlrLayershell.layer: overFs || fsPre ? WlrLayer.Overlay : WlrLayer.Top   // Top sits under a fullscreen window, but niri draws no blur on Overlay: Overlay only over fullscreen
  WlrLayershell.keyboardFocus: grab || handoff ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  color: "transparent"
  WlrLayershell.namespace: "waybar"
  // glass (ext-background-effect): blur only behind the plate and the open drops' bodies, with their corners
  BackgroundEffect.blurRegion: Prefs.blurOn ? blurShape : null
  Region {
    id: blurShape
    item: strip.visible && bar.appearV >= 1 ? plate : null   // no blur under a strip that is sliding out / not yet in (a blur strip stayed behind)
    topLeftRadius: plate.topLeftRadius; topRightRadius: plate.topRightRadius
    bottomLeftRadius: plate.bottomLeftRadius; bottomRightRadius: plate.bottomRightRadius
    // An EMPTY region makes niri fall back to the whole surface (the layer-rule has blur true): a hidden bar on Overlay over a
    // fullscreen video then blurred the top ~790 px of the video (ghost until a launcher/toast made the strip visible). So when
    // nothing is to be blurred, keep a 1 px region in the corner instead of none.
    width: item || bar.dropItem || bar.toastItem || bar.wsItem ? 0 : 1
    height: width
    Region {
      readonly property Item d: bar.dropItem
      item: d ? d.body : null
      topLeftRadius: d ? d.rTop : 0; topRightRadius: topLeftRadius
      bottomLeftRadius: d ? d.rBottom : 0; bottomRightRadius: bottomLeftRadius
    }
    Region {
      readonly property Item d: bar.wsItem
      item: d ? d.body : null
      topLeftRadius: d ? d.rTop : 0; topRightRadius: topLeftRadius
      bottomLeftRadius: d ? d.rBottom : 0; bottomRightRadius: bottomLeftRadius
    }
    Region {
      readonly property Item d: bar.toastItem
      item: d ? d.body : null
      topLeftRadius: d ? d.rTop : 0; topRightRadius: topLeftRadius
      bottomLeftRadius: d ? d.rBottom : 0; bottomRightRadius: bottomLeftRadius
    }
  }
  screen: Quickshell.screens.find(s => s.name === Prefs.get("primary_monitor", "")) || Quickshell.screens.find(s => s.name === "DP-2" || s.name === "eDP-1") || Quickshell.screens[0]
  Binding { target: Theme; property: "uiScreen"; value: bar.screen }   // Theme picks its integer type-size preset from this screen's logical height

  function xFor(name) {   // bar-window x of the module a hotkey opens under (-1 = centre; also a hidden module)
    const it = ({ audio: sound, net: sysGroup, bt: sysGroup, power: sysGroup, stats: sysGroup, notif: bellBtn, clock: clockArea, time: clockArea, nc: clockArea, cal: clockArea, sysmon: title, app: title, appfile: title, appview: title, appwindow: title, apphelp: title, layout: layoutArea, session: sessionBtn, cc: ccBtn, kb: layoutArea })[name];
    return it && it.visible ? it.mapToItem(strip, it.width / 2, 0).x : -1;
  }
  // clock click routing (settings.toml: time_panel = "combined" | "split", time_swap = false)
  //  combined: any click opens calendar + notifications in one drop; split: left = calendar, right = notifications; swap flips them
  readonly property bool timeCombined: Prefs.get("time_panel", "combined") !== "split"
  function timeClick(right) {
    return panel("cal", xOf(clockArea))   // Mac (MacShell): the clock opens the calendar popover (popups/MacCalendar.qml); notifications = the bell; the old split / combined time shade below is unused
    if (timeCombined) return panel("time", xOf(clockArea))
    const swap = Prefs.get("time_swap", false) === true
    panel((right !== swap) ? "notif" : "clock", xOf(clockArea))
  }
  function xOf(item) { return item.mapToItem(null, item.width / 2, 0).x + bar.margins.left }

  // notch: a drop (launcher, popups) flows out of the bar here - the border opens over that span (bar coordinates)
  readonly property real notchX: dropItem ? dropItem.x : 0
  readonly property real notchW: dropItem ? dropItem.width : 0
  component Label: Text {   // Nothing: every bar text is mono capitals (Theme.statusFont), one size (Theme.tSecond) like UiStat's values
    font.family: Theme.statusFont; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond; font.letterSpacing: 0; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono)
    color: Theme.text
    verticalAlignment: Text.AlignVCenter
  }
  readonly property int heroPx: Math.max(18, Math.round(barH * 0.74))   // the bar's two pixel-font words (app name, time): one size, tied to the bar height
  component Sep: Item {   // group separator: one hairline between identity | workspaces | system groups
    implicitWidth: Theme.sp8; implicitHeight: bar.barH
    Rectangle { anchors.centerIn: parent; width: Theme.borderW; height: Math.round(bar.barH * 0.46); color: Theme.line }
  }
  component Divider: Rectangle { implicitWidth: Theme.borderW; implicitHeight: Theme.sp12; color: Theme.overlay0 }
  // icon button: tint/fill for "on", left/right click and wheel handled by the user of it
  component Button: MouseArea {
    id: b
    property string icon
    property bool on: false
    property color tint: on ? Theme.accent : Theme.text
    implicitWidth: Theme.sp24; implicitHeight: bar.barH
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    Icon { anchors.centerIn: parent; name: b.icon; fill: b.on; color: b.tint }
  }

  Item { id: stripHit; x: strip.x; y: strip.y; width: strip.width; height: strip.height }   // the bar's input area: strip's place without its slide-in transform
  Item {   // the bar itself; the rest of the window is room for drops
    id: strip
    visible: !Session.barHidden   // Smart Hide (settings_spec 3.2): gone while the active window is fullscreen
    width: parent.width; height: bar.barH
    opacity: bar.appearV * Curtain.barK   // Curtain: slides in after a dark spell (session start, wake), away before one
    transform: Translate { y: (1 - bar.appearV * Curtain.barK) * (Prefs.barPosition === "bottom" ? 1 : -1) * (bar.barH + 8) }
    y: Prefs.barPosition === "bottom" ? parent.height - height : 0
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: bar.launch() }   // under the modules
    Rectangle {   // the plate (corner towards a flush drop: square)
      id: plate
      width: parent.width; height: parent.height
      radius: Theme.flush ? 0 : Theme.radius
      readonly property bool down: Prefs.barPosition !== "bottom"
      bottomLeftRadius: down && bar.squareLeft ? 0 : radius;  topLeftRadius: !down && bar.squareLeft ? 0 : radius
      bottomRightRadius: down && bar.squareRight ? 0 : radius; topRightRadius: !down && bar.squareRight ? 0 : radius
      color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opBar)
    }
    // screen corners (settings_spec 3.4, end-4 style): at 0 bar gap, concave fillets join the bar to the side
    // edges of the screen. Visual only - outside the input mask, clicks go to the windows below.
    Repeater {
      model: Theme.gap === 0 && Theme.barGapRounded && !Theme.lite && Theme.radius > 0 ? [0, 1] : []
      Shape {
        required property int modelData
        readonly property bool rightSide: modelData === 1
        readonly property bool atTop: Prefs.barPosition !== "bottom"
        readonly property int r: Theme.radius
        visible: !(rightSide ? bar.squareRight : bar.squareLeft)   // a drop flush with that end takes the corner
        width: r; height: r
        x: rightSide ? strip.width - r : 0
        y: atTop ? strip.height : -r
        preferredRendererType: Shape.CurveRenderer
        transform: Scale { origin.x: r / 2; origin.y: r / 2; xScale: rightSide ? -1 : 1; yScale: atTop ? 1 : -1 }
        ShapePath {
          strokeWidth: -1
          fillColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opacityL0)
          startX: 0; startY: 0
          PathLine { x: r; y: 0 }
          PathArc { x: 0; y: r; radiusX: r; radiusY: r; direction: PathArc.Counterclockwise }
          PathLine { x: 0; y: 0 }
        }
      }
    }
    Item {   // 1px frame, open where drops are attached: clipped copies of one Rectangle frame (cheap per frame)
      id: frame
      visible: !Theme.flush
      width: parent.width; height: parent.height
      transform: Scale { yScale: Prefs.barPosition === "bottom" ? -1 : 1; origin.y: bar.barH / 2 }
      // [from, to, open] pieces along the bottom edge: open pieces have no bottom line
      readonly property var pieces: {
        const gaps = [[bar.notchX, bar.notchX + bar.notchW], [bar.toastX, bar.toastX + bar.toastW]].concat(bar.wsItem ? [[bar.wsItem.x, bar.wsItem.x + bar.wsItem.width]] : [])
                       .filter(g => g[1] > g[0]).map(g => [Math.max(0, Math.min(width, g[0])), Math.max(0, Math.min(width, g[1]))])
                       .sort((p, q) => p[0] - q[0]);
        const out = []; let x = 0;
        for (const g of gaps) { const a = Math.max(x, g[0]); if (a > x) out.push([x, a, false]); if (g[1] > a) out.push([a, g[1], true]); x = Math.max(x, g[1]) }
        out.push([x, width, false]);
        return out;
      }
      Repeater {
        model: frame.pieces
        Item {
          required property var modelData
          clip: true
          x: modelData[0]; width: modelData[1] - modelData[0]; height: frame.height - (modelData[2] ? 1 : 0)
          Rectangle { x: -parent.x; width: frame.width; height: frame.height; radius: Theme.radius
                      bottomLeftRadius: bar.squareLeft ? 0 : radius; bottomRightRadius: bar.squareRight ? 0 : radius
                      color: "transparent"; border.width: 1; border.color: Theme.line }
        }
      }
    }


    RowLayout {   // left (macOS layout, 2026-11-26): logo menu (session dots) | workspace dots | the active app name (bold, like the Mac app menu)
      anchors { left: parent.left; leftMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
      spacing: Theme.sp2
      MouseArea {   // the logo menu = the session button (Apple menu spot): a 3x3 dot matrix. Rest = the centre cross dim, hover = the cross lit, open = all nine in the accent.
                    // A power timer running / paused: the time left in the dot font to the right of the dots (accent running, dim paused), the cross lit.
        id: sessionBtn
        readonly property bool open: bar.popupPanel === "session"
        readonly property var tmr: Tiles.all.powertimer ? Tiles.all.powertimer.api : null   // the module's own PowerTimer instance
        readonly property bool timer: !!tmr && (tmr.on || tmr.paused)
        readonly property bool running: !!tmr && tmr.on
        readonly property bool paused: !!tmr && tmr.paused && !tmr.on
        // the dots tell the state at a glance: idle = the cross (dim; lit on hover); open = all nine; a timer running = the checkerboard inverts every second
        // (accent for Sleep, RED for Power off); paused = a pause sign (two bars, dim)
        readonly property color tone: open ? Theme.accent : running ? (tmr.action === "poweroff" ? Theme.red : Theme.accent) : paused ? Theme.dim : Theme.text
        readonly property int tick: running ? tmr.left % 2 : 0   // flips every second: the checkerboard inverts (a ticking clock)
        implicitWidth: sessRow.implicitWidth + Theme.sp12; implicitHeight: bar.barH
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: bar.panel("session", bar.xOf(sessionBtn))
        UiBarHover { open: sessionBtn.open }
        Row {
          id: sessRow
          anchors.centerIn: parent
          spacing: Theme.sp6
          Grid {
            anchors.verticalCenter: parent.verticalCenter
            columns: 3; spacing: Theme.sp2
            Repeater {
              model: 9
              Rectangle {
                required property int index
                readonly property bool cross: index % 2 === 1 || index === 4   // N, W, E, S + the centre
                width: Theme.sp4; height: Theme.sp4; radius: width / 2
                color: sessionBtn.tone
                opacity: sessionBtn.open ? 1
                         : sessionBtn.running ? ((Math.floor(index / 3) + index % 3) % 2 === sessionBtn.tick ? 1 : 0.16)
                         : sessionBtn.paused ? (index % 3 !== 1 ? 0.9 : 0.16)
                         : cross ? (sessionBtn.containsMouse ? 1 : 0.55) : (sessionBtn.containsMouse ? 0.5 : 0.16)
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
              }
            }
          }
          Text {
            visible: sessionBtn.timer
            anchors.verticalCenter: parent.verticalCenter
            text: !sessionBtn.tmr ? "" : sessionBtn.tmr.paused ? sessionBtn.tmr.clock(sessionBtn.tmr.pausedSec) : sessionBtn.tmr.leftText
            color: sessionBtn.paused ? Theme.dim : sessionBtn.tone
            font.family: Theme.numFont(Math.round(11 * Theme.scale) + 4); font.pixelSize: Theme.numPx(Math.round(11 * Theme.scale) + 4); font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.features: { "tnum": 1 }; renderType: Text.NativeRendering; font.hintingPreference: Font.PreferNoHinting
          }
        }
      }
      Sep {}
      Row {
        visible: false   // Mac left side (user 2026-11-26): workspaces show as an OSD drop on a switch (popups/WsDrop.qml); kept for a later revert
        // was: Prefs.module("hyprland/workspaces")
        spacing: Math.round(6 * Theme.geo)
        Repeater {
          model: Compositor.workspacesOn(bar.screen ? bar.screen.name : "").length   // a count, not objects: delegates survive focus changes, so Behavior can animate
          Rectangle {
            required property int index
            readonly property var ws: Compositor.workspacesOn(bar.screen ? bar.screen.name : "")[index] || ({ idx: index + 1, active: false })
            property var modelData: ws
            anchors.verticalCenter: parent.verticalCenter
            // active = a solid dot that stretches into a bar (the old LWTS look, redone Nothing-crisp: integer px, no overshoot); others = hollow rings
            width: modelData.active ? Math.round(20 * Theme.geo) : Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo)
            Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
            color: modelData.active ? Theme.text : "transparent"
            border.width: modelData.active ? 0 : 1; border.color: Qt.rgba(Theme.dim.r, Theme.dim.g, Theme.dim.b, 0.8)
            Behavior on color { ColorAnimation { duration: Theme.game ? 0 : 60 } }
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Compositor.focusWorkspace(modelData.idx) }
          }
        }
      }

      MouseArea {   // left: the active APP name, bold (Mac: the app menu's name); the window title is the tooltip-free fallback. Click = SysMon
        id: title
        visible: Prefs.module("hyprland/window")
        readonly property bool menuOpen: bar.popupPanel.startsWith("app")
        // the app keeps its name + menus while any shell surface holds the keyboard (a menu, Spotlight, a drop: niri then reports no focused
        // window). Forgotten on a workspace switch (an empty one shows no app) and when the window closes (the object goes null by itself).
        property var last: null
        readonly property var live: ToplevelManager.activeToplevel
        onLiveChanged: if (live) last = live
        Connections { target: Compositor; function onFocusedWorkspaceIdChanged() { title.last = null } }
        readonly property var win: live || last
        readonly property var entry: win ? DesktopEntries.heuristicLookup(win.appId || "") : null
        hoverEnabled: true
        onEntered: if (menuOpen && bar.popupPanel !== "app") bar.panel("app", bar.xOf(title))   // Mac: with a menu open, hovering another one switches
        implicitWidth: Math.min(titleText.implicitWidth, Theme.px(260)) + Theme.sp12; implicitHeight: bar.barH
        cursorShape: Qt.PointingHandCursor
        onClicked: bar.panel("app", bar.xOf(title))   // Mac: the application menu (popups/MacAppMenu.qml; System Monitor is inside)
        UiBarHover { visible: !!title.win; open: bar.popupPanel === "app" }
        UiTitle {   // the app name in the pixel font: the bar's left hero (the clock is the right one)
          id: titleText
          anchors.centerIn: parent
          width: Math.min(implicitWidth, Theme.px(260)); elide: Text.ElideRight
          size: bar.heroPx
          text: !title.win ? "" : title.entry && title.entry.name ? title.entry.name : (title.win.appId || title.win.title || "")
        }
      }
      Repeater {   // the app's menus in the bar (Mac menu bar): File, View, Window -> popups/MacAppMenu.qml
        model: [["appfile", "File"], ["appview", "View"], ["appwindow", "Window"]]   // no Help (user: useless)   // constant: a re-created delegate under a resting cursor fired onEntered and switched menus
        MouseArea {
          id: mItem
          required property var modelData
          visible: !!title.win
          readonly property bool open: bar.popupPanel === modelData[0]
          implicitWidth: mText.implicitWidth + Theme.sp12; implicitHeight: bar.barH
          cursorShape: Qt.PointingHandCursor; hoverEnabled: true
          onClicked: bar.panel(modelData[0], bar.xOf(mItem))
          onEntered: if (title.menuOpen && !open) bar.panel(modelData[0], bar.xOf(mItem))
          UiBarHover { open: mItem.open }
          Label { id: mText; anchors.centerIn: parent; text: mItem.modelData[1]; color: mItem.open || mItem.containsMouse ? Theme.text : Theme.subtext0 }
        }
      }
    }

    // centre: empty (Mac layout); the picker's tab chips use it while open

    Row {   // centre: workspace lines (spec): the active one is a longer text-coloured line, the others short grey ones. Hidden when the strip map or the picker uses the centre
      id: wsLines
      anchors.centerIn: parent
      spacing: Theme.sp6
      visible: !strip2.shown && !bar.optsSource && Prefs.module("hyprland/workspaces")
      Repeater {
        model: Compositor.workspacesOn(bar.screen ? bar.screen.name : "").length
        Rectangle {
          required property int index
          readonly property var ws: Compositor.workspacesOn(bar.screen ? bar.screen.name : "")[index] || ({ idx: index + 1, active: false })
          anchors.verticalCenter: parent.verticalCenter
          width: ws.active ? Theme.sp20 : Theme.sp12; height: Theme.sp2; radius: 1
          color: ws.active ? Theme.text : Theme.overlay1
          Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
          Behavior on color { ColorAnimation { duration: Motion.instant } }
          MouseArea { anchors.fill: parent; anchors.margins: -Theme.sp6; cursorShape: Qt.PointingHandCursor; onClicked: Compositor.focusWorkspace(parent.ws.idx) }
        }
      }
    }

    UiStripMap {   // centre: a mouse scrollbar for niri's strip (the columns of this monitor's workspace); hidden under Spotlight / the picker
      id: strip2
      readonly property var ws: Compositor.workspacesOn(bar.screen ? bar.screen.name : "").find(x => x.active) || null
      cols: {
        if (!ws) return [];
        const by = {};
        for (const w of Compositor.windowsOn(ws.id)) {
          if (w.is_floating || !w.layout || !w.layout.pos_in_scrolling_layout) continue;
          const c = w.layout.pos_in_scrolling_layout[0], t = w.layout.tile_size || [0, 0];
          const o = by[c] || (by[c] = { c, id: w.id, w: 0, vis: false, foc: false });
          o.w = Math.max(o.w, t[0]); if (w.layout.tile_pos_in_workspace_view) o.vis = true;
          if (w.id === ws.activeWindowId) { o.foc = true; o.id = w.id }   // Compositor keeps it camelCase
        }
        return Object.values(by).sort((a, b) => a.c - b.c);
      }
      anchors.centerIn: parent
      shown: cols.length > 1 && !bar.optsSource && !(bar.launcherDrop && bar.launcherDrop.opened) && Prefs.module("hyprland/workspaces")
      onPick: id => Compositor.focusWindow(id)
      onStep: d => Compositor.act([d < 0 ? "focus-column-left" : "focus-column-right"])
    }

    Loader {   // the drawer's tab chips (Wallpaper & Theme | Style) while the personalization picker is open
      active: !!bar.optsSource
      anchors.centerIn: parent
      sourceComponent: PickerOpts { picker: bar.optsSource; compact: true; part: "tabs" }   // the options of the reels sit in the drawer body
    }

    RowLayout {   // right: live activities, layout, the dot (notifications / tray), status icons VOL / NET / BT / BAT
      anchors { right: parent.right; rightMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
      spacing: Theme.sp2

      Repeater {   // live activities from modules (Modules.activities): a pill with a draining ring, slides in and out
        model: Modules.activities
        Item {
          id: act
          required property var modelData
          readonly property bool shown: modelData.visible()
          implicitHeight: bar.barH
          implicitWidth: shown ? pill.width + Math.round(8 * Theme.geo) : 0
          opacity: shown ? 1 : 0
          clip: true
          Behavior on implicitWidth { NumberAnimation { duration: Motion.dropOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
          Behavior on opacity { NumberAnimation { duration: Motion.dropOpen } }
          MouseArea {
            id: pill
            x: 4; anchors.verticalCenter: parent.verticalCenter
            width: pillRow.implicitWidth + Math.round(14 * Theme.geo); height: Math.round(bar.barH * 0.72)
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => { if (m.button === Qt.RightButton && act.modelData.alt) act.modelData.alt(); else if (act.modelData.panel) bar.panel(act.modelData.panel, bar.xOf(pill)) }
            Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: Theme.tint }
            Row {
              id: pillRow
              anchors.centerIn: parent
              spacing: Math.round(6 * Theme.geo)
              Item {   // the ring drains clockwise from the top; repainted once a second at most (the value changes per second)
                id: ring
                width: Math.round(Theme.barPx * 1.15); height: width
                anchors.verticalCenter: parent.verticalCenter
                readonly property real p: act.modelData.progress()
                ProgressRing { anchors.centerIn: parent; d: ring.width; p: ring.p }
                Icon { anchors.centerIn: parent; name: act.modelData.icon(); color: Theme.accent; fill: true; font.pixelSize: Math.round(ring.width * 0.5) }
              }
              Label { anchors.verticalCenter: parent.verticalCenter; text: act.modelData.text(); color: Theme.accent
                      font.features: { "tnum": 1 } }
            }
          }
        }
      }
      MouseArea {   // screen sharing: a tiny red caption while a screencast runs (like MIC by VOL); click = STOP? (2 s), click again = stop it
        id: castInd
        readonly property bool shown: Compositor.castCount > 0
        property bool armed: false
        implicitHeight: bar.barH
        implicitWidth: shown ? castText.implicitWidth + Theme.sp12 : 0
        opacity: shown ? 1 : 0
        clip: true
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        UiBarHover {}
        onShownChanged: armed = false
        Behavior on implicitWidth { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        Timer { id: disarm; interval: 2000; onTriggered: castInd.armed = false }
        onClicked: { if (!armed) { armed = true; disarm.restart() } else { armed = false; Compositor.stopCasts() } }
        Label { id: castText; anchors.centerIn: parent; text: castInd.armed ? "STOP?" : "CAST"; color: Theme.red }
      }
      Row {   // tray (Mac: third-party status items, always shown): left = open the app (menu if it has nothing else), right = its menu, middle = secondary action
        id: dot   // name kept: Popups / toasts anchor under it
        visible: SystemTray.items.values.length > 0
        Repeater {
          model: SystemTray.items
          MouseArea {
            id: item
            required property var modelData
            implicitWidth: Math.round(Theme.barPx * 1.15) + Theme.sp12; implicitHeight: bar.barH
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: m => {
              if (m.button === Qt.MiddleButton) modelData.secondaryActivate();
              else if (modelData.hasMenu && (m.button === Qt.RightButton || modelData.onlyMenu)) bar.menu(modelData.menu, bar.xOf(item));
              else modelData.activate();
            }
            UiBarHover {}
            AppIcon { anchors.centerIn: parent; source: item.modelData.icon; tray: item.modelData; size: Math.round(Theme.barPx * 1.15) }   // the same size as every glyph icon   // one ink for every tray icon, colour only as a signal (widgets/AppIcon.qml)
          }
        }
      }
      Sep { visible: dot.visible }
      UiStat {   // float mode of this workspace: click or Mod+Y (services/FloatMode.qml); off = the scrolling strip. The mark dot = floating
        id: floatBtn
        icon: FloatMode.current ? "app-window" : "columns"
        badge: FloatMode.current ? Theme.mark : "transparent"
        implicitHeight: bar.barH
        onClicked: FloatMode.toggle()
      }
      UiStat {   // layout: click = input menu, right = next layout (two letters in mono caps like the date)
        id: layoutArea
        visible: Prefs.module("hyprland/language")
        implicitHeight: bar.barH
        num: false; value: Keyboard.current || Keyboard.name
        open: bar.popupPanel === "kb"
        onClicked: m => m.button === Qt.RightButton ? Keyboard.switchNext() : bar.panel("kb", bar.xOf(layoutArea))
      }
      UiStat {   // sound (Mac: an icon): click = panel, right = mute, wheel = volume
        id: sound
        visible: Prefs.module("sound")
        implicitHeight: bar.barH
                icon: Audio.muted ? "speaker-slash" : Audio.icon
        tint: Audio.muted ? Theme.red : Theme.text
        badge: Audio.micMuted ? Theme.red : "transparent"   // microphone muted: a red dot (nothing shows while the mic is live)
        open: bar.popupPanel === "audio"
        onClicked: m => m.button === Qt.RightButton ? Audio.toggleMute() : bar.panel("audio", bar.xOf(sound))
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
      }
      Row {   // status icons: network, Bluetooth, battery. One group = one anchor: the System drop (SystemPanel) opens under it on the clicked category
        id: sysGroup
        UiStat {   // battery: laptop only ("BAT 81"; red at 15 % and below while discharging)
          id: battery
          readonly property var dev: Session.bat
          readonly property bool low: !!dev && dev.isLaptopBattery && dev.state === UPowerDeviceState.Discharging && dev.percentage * 100 <= 15
          visible: !!dev && dev.isLaptopBattery && Prefs.module("battery")
          implicitHeight: bar.barH
          icon: "battery-full"; showValue: true; badge: low ? Theme.red : dev && dev.state === UPowerDeviceState.Charging ? Theme.accent : "transparent"
          value: dev ? String(Math.round(dev.percentage * 100)) : ""
          tint: Theme.text
          open: bar.popupPanel === "power"
          onClicked: bar.panel("power", bar.xOf(sysGroup))
        }
        UiStat {   // network (Nothing: "NET ETH" / "NET WIFI" / "NET OFF" in red)
          id: net
          visible: Prefs.module("net")
          readonly property var dev: Networking.devices.values.find(d => d.connected)
          implicitHeight: bar.barH
          icon: dev && dev.type !== DeviceType.Wifi ? "network" : "wifi-high"; badge: dev ? "transparent" : Theme.red
          num: false; value: !dev ? "Off" : dev.type === DeviceType.Wifi ? "Wifi" : "Eth"
          tint: dev ? Theme.text : Theme.dim
          open: bar.popupPanel === "net"
          onClicked: bar.panel("net", bar.xOf(sysGroup))
        }
        UiStat {   // bluetooth: only while there's an adapter ("BT ON" / "BT OFF")
          id: bt
          visible: !!Bluetooth.defaultAdapter && Prefs.module("bt")
          implicitHeight: bar.barH
          icon: "bluetooth"; badge: Bluetooth.devices.values.some(d => d.connected) ? Theme.accent : "transparent"
          num: false; value: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? "On" : "Off"
          tint: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? Theme.text : Theme.dim
          open: bar.popupPanel === "bt"
          onClicked: bar.panel("bt", bar.xOf(sysGroup))
        }

      }
      Sep {}
      UiStat {   // search (Mac: Spotlight) = the launcher, the way the hotkey opens it
        id: searchBtn
        implicitHeight: bar.barH
        icon: "magnifying-glass"
        onClicked: bar.quick()
      }
      UiStat {   // notifications (MacShell: the bell): red badge = unread; click = the notification panel (NotifCenter: Clear all, Do not disturb, list)
        id: bellBtn
        implicitHeight: bar.barH
        icon: Notifs.dnd ? "bell-slash" : "bell"; badge: bar.unread > 0 ? Theme.mark : "transparent"
        tint: Theme.text
        open: bar.popupPanel === "notif"
        onClicked: bar.panel("notif", bar.xOf(bellBtn))
      }
      UiStat {   // Control Center (Mac: two toggles): the CC drop
        id: ccBtn
        implicitHeight: bar.barH
        icon: "toggle-right"; tint: Theme.text
        open: bar.popupPanel === "cc"
        onClicked: bar.panel("cc", bar.xOf(ccBtn))
      }
      Sep {}
      MouseArea {   // clock, the right end (Mac): click = calendar. The bar's right hero: the time in the pixel font, the date in mono caps on the same baseline
        id: clockArea
        // the time drop keeps this clock where it is (same spot as in the launcher: the drop hangs under it and shows only the date + calendar)
        implicitWidth: clockRow.width + Theme.sp12; implicitHeight: bar.barH
        clip: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => bar.timeClick(m.button === Qt.RightButton)
        UiBarHover { open: bar.popupPanel === "cal" }
        Item {
          id: clockRow
          x: Theme.sp6; anchors.verticalCenter: parent.verticalCenter
          width: dateText.implicitWidth + Theme.sp8 + clockText.implicitWidth; height: clockText.implicitHeight
          Label { id: dateText; anchors.baseline: clockText.baseline; color: Theme.subtext0; text: Qt.formatDateTime(clock.date, "ddd dd MMM")
                  opacity: (bar.clockFlying || bar.popupFlying) ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve } } }
          UiNum { id: clockText; x: dateText.implicitWidth + Theme.sp8; size: bar.heroPx
                  opacity: (bar.clockFlying || bar.popupFlying) ? 0 : 1   // instant: the launcher's copy takes over at the same spot
                  text: Qt.formatDateTime(clock.date, (Prefs.get("clock_24h", true) ? "HH:mm" : "h:mm AP") + (Prefs.get("clock_seconds", false) ? ":ss" : "")) }
        }
        SystemClock { id: clock; precision: Prefs.get("clock_seconds", false) ? SystemClock.Seconds : SystemClock.Minutes }
      }
    }
  }
}
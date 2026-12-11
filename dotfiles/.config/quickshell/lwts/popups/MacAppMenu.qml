// The app's menus in the bar (Mac menu bar), Mac names x niri functions by mouse x Nothing skin (user 2026-11-26).
// One file for all of them; `which` = the menu (Popups binds it to the panel name):
//   app        Pin / Unpin in Spotlight | Quit App… | Force Quit App… | System Monitor…
//   appfile    New Window | Screenshot Window | Close Window
//   appview    Enter / Exit Full Screen | Column Width [1/3 1/2 2/3 Full] | Center Column | Tabbed Column
//   appwindow  Zoom (maximize column) | Float / Tile | Merge into Column / Take out of Column | Move to Workspace [1 2 3 …] |
//              Move to Next Monitor | the app's windows (check = this one, click = go there)
// The window is latched when the first menu opens (the drop takes the keyboard and niri then reports no focused window); switching menus
// keeps it. Every window action focuses the latched window first. Edit has no meaning without a global menu on Wayland: left out.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: p
  spacing: 1
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: which === "appwindow" ? 280 : 240
  property string which: "app"
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  property var w: null                       // the latched niri window
  Component.onCompleted: w = Compositor.focusedWindow
  readonly property var live: w ? Compositor.windows[w.id] || w : null   // fresh state of the latched window (floating flag ...)
  readonly property var entry: w ? DesktopEntries.heuristicLookup(w.app_id || "") : null
  readonly property string name: entry && entry.name ? entry.name : w ? (w.app_id || w.title || "") : ""
  readonly property var mine: w ? Compositor.windowList.filter(x => x.app_id === w.app_id) : []
  readonly property var wss: Compositor.workspacesOn(Compositor.focusedOutput)
  readonly property bool multiMon: Object.keys(Compositor.outputs || {}).length > 1
  readonly property bool fs: OsdState.fullscreenFocused
  property string armed: ""
  Timer { id: disarm; interval: 2500; onTriggered: p.armed = "" }
  function sure(k) { if (armed === k) { armed = ""; return true } armed = k; disarm.restart(); return false }
  function run(args, keep) { if (!p.w) return; Compositor.focusWindow(p.w.id); Compositor.act(args); if (!keep) p.closeMe() }
  function ipc(args) { Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call"].concat(args)) }
  component Sep: UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 3 }

  // ---- APP (the bold name) ----
  ColumnLayout {
    visible: p.which === "app"; Layout.fillWidth: true; spacing: 1
    UiMacRow { visible: !!p.entry; Layout.fillWidth: true; title: p.entry && Apps.pinned(p.entry) ? "Unpin from Spotlight" : "Pin to Spotlight"; onAct: Apps.togglePin(p.entry) }
    Sep { visible: !!p.entry }
    UiMacRow { enabled: p.mine.length > 0; Layout.fillWidth: true; title: "Quit " + (p.name || "App"); armed: p.armed === "quit"
               onAct: { if (!p.sure("quit")) return; for (const x of p.mine) Compositor.closeWindow(x.id); p.closeMe() } }
    UiMacRow { enabled: p.mine.length > 0; Layout.fillWidth: true; title: "Force Quit " + (p.name || "App"); danger: true; armed: p.armed === "kill"
               onAct: { if (!p.sure("kill")) return; const pids = [...new Set(p.mine.map(x => x.pid).filter(x => x > 0))]; if (pids.length) Quickshell.execDetached(["kill", "-9"].concat(pids.map(String))); p.closeMe() } }
    Sep {}
    UiMacRow { Layout.fillWidth: true; title: "System Monitor…"; onAct: p.openPanel("sysmon") }
  }
  // ---- FILE ----
  ColumnLayout {
    visible: p.which === "appfile"; Layout.fillWidth: true; spacing: 1
    UiMacRow { visible: !!p.entry; Layout.fillWidth: true; title: "New Window"; onAct: { Apps.launch(p.entry); p.closeMe() } }
    UiMacRow { enabled: !!p.w; Layout.fillWidth: true; title: "Screenshot Window"; onAct: p.run(["screenshot-window"]) }
    Sep {}
    UiMacRow { enabled: !!p.w; Layout.fillWidth: true; title: "Close Window"; onAct: { Compositor.closeWindow(p.w.id); p.closeMe() } }
  }
  // ---- VIEW ----
  ColumnLayout {
    visible: p.which === "appview"; Layout.fillWidth: true; spacing: 1
    UiMacRow { enabled: !!p.w; Layout.fillWidth: true; title: p.fs ? "Exit Full Screen" : "Enter Full Screen"; onAct: p.run(["fullscreen-window"]) }
    Sep {}
    UiCaption { Layout.leftMargin: 8; text: "Column Width" }
    Row {
      Layout.leftMargin: 6; spacing: 4
      Repeater {
        model: [["1/3", "33.333%"], ["1/2", "50%"], ["2/3", "66.667%"], ["Full", "100%"]]
        UiButton { required property var modelData; text: modelData[0]; flat: true; enabled: !!p.w && !(p.live && p.live.is_floating)
                   onClicked: p.run(["set-column-width", modelData[1]], true) }
      }
    }
    UiMacRow { enabled: !!p.w && !(p.live && p.live.is_floating); Layout.fillWidth: true; title: "Center Column"; onAct: p.run(["center-column"]) }
    UiMacRow { enabled: !!p.w && !(p.live && p.live.is_floating); Layout.fillWidth: true; title: "Tabbed Column"; onAct: p.run(["toggle-column-tabbed-display"]) }
  }
  // ---- WINDOW ----
  ColumnLayout {
    visible: p.which === "appwindow"; Layout.fillWidth: true; spacing: 1
    UiMacRow { enabled: !!p.w && !(p.live && p.live.is_floating); Layout.fillWidth: true; title: "Zoom"; onAct: p.run(["maximize-column"]) }
    UiMacRow { enabled: !!p.w; Layout.fillWidth: true; title: p.live && p.live.is_floating ? "Tile Window" : "Float Window"; onAct: p.run(["toggle-window-floating"]) }
    UiMacRow { enabled: !!p.w && !(p.live && p.live.is_floating); Layout.fillWidth: true; title: "Merge into Column"; onAct: p.run(["consume-window-into-column"]) }
    UiMacRow { enabled: !!p.w && !(p.live && p.live.is_floating); Layout.fillWidth: true; title: "Take out of Column"; onAct: p.run(["expel-window-from-column"]) }
    Sep {}
    UiCaption { visible: !!p.w && p.wss.length > 1; Layout.leftMargin: 8; text: "Move to Workspace" }
    Flow {
      visible: !!p.w && p.wss.length > 1
      Layout.fillWidth: true; Layout.leftMargin: 6; Layout.bottomMargin: 2
      spacing: 4
      Repeater {
        model: p.wss
        UiButton { required property var modelData; text: String(modelData.idx); flat: true
                   on: !!p.live && modelData.id === p.live.workspace_id
                   onClicked: p.run(["move-window-to-workspace", String(modelData.idx)]) }
      }
    }
    UiMacRow { visible: p.multiMon; enabled: !!p.w; Layout.fillWidth: true; title: "Move to Next Monitor"; onAct: p.run(["move-window-to-monitor-next"]) }
    Sep { visible: p.mine.length > 0 }
    Repeater {   // Mac: the app's windows at the bottom of the Window menu
      model: p.mine
      UiMacRow {
        required property var modelData
        Layout.fillWidth: true
        title: modelData.title || p.name; checked: !!p.w && modelData.id === p.w.id
        onAct: { Compositor.focusWindow(modelData.id); p.closeMe() }
      }
    }
  }
}

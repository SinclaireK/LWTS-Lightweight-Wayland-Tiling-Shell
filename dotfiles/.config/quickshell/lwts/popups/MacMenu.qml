// Logo menu (the Apple menu spot), macOS layout x Nothing skin (user 2026-11-26; items after MacShell's Apple menu, MIT, github.com/0-ss/MacShell).
// About This Computer | System Settings… | Sleep, Restart…, Shut Down…, Timer… | Lock Screen, Log Out…
// "…" items ask for a second click (the title turns red with "?"), like the Mac's confirm dialog but in place.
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
  readonly property int dropWidth: 236
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  function settings(id) { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settingsId", id]) }
  property string armed: ""
  Timer { id: disarm; interval: 2500; onTriggered: p.armed = "" }
  function sure(what) {   // first click arms, the second one runs
    if (armed !== what) { armed = what; disarm.restart(); return }
    armed = ""; p.closeMe(); Session.power(what)
  }
  readonly property bool hasTimer: !!Tiles.all.powertimer

  UiMacRow { Layout.fillWidth: true; title: "About This Computer"; onAct: p.settings("system") }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 3 }
  UiMacRow { Layout.fillWidth: true; title: "System Settings…"; onAct: { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settings", "0"]) } }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 3 }
  UiMacRow { Layout.fillWidth: true; title: "Sleep"; onAct: { p.closeMe(); Session.power("sleep") } }
  UiMacRow { Layout.fillWidth: true; title: "Restart…"; armed: p.armed === "reboot"; onAct: p.sure("reboot") }
  UiMacRow { Layout.fillWidth: true; title: "Shut Down…"; armed: p.armed === "poweroff"; onAct: p.sure("poweroff") }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 3 }
  UiMacRow { Layout.fillWidth: true; title: "Lock Screen"; onAct: { p.closeMe(); Session.power("lock") } }
  UiMacRow { Layout.fillWidth: true; title: "Log Out…"; armed: p.armed === "logout"; onAct: p.sure("logout") }
}

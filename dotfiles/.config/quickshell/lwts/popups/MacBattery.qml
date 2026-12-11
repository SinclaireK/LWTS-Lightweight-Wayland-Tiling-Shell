// Battery dropdown (laptop), macOS layout x Nothing skin (user 2026-11-26).
// Battery + % | Power Source | Energy mode (power profiles, check = current) | Battery Details… | Battery Settings…
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: p
  spacing: 1
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: 260
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  readonly property var bat: Session.bat
  readonly property bool charging: !!bat && bat.state === UPowerDeviceState.Charging
  readonly property bool onAc: !!bat && bat.state !== UPowerDeviceState.Discharging
  readonly property var names: ({ auto: "Automatic", balanced: "Balanced", performance: "Performance", "power saver": "Low Power" })

  UiMacHead { Layout.fillWidth: true; title: "Battery"; num: true; value: p.bat ? Math.round(p.bat.percentage * 100) + "%" : "" }
  UiMacRow { Layout.fillWidth: true; icon: p.onAc ? "plug" : "battery-full"; active: p.charging
             title: "Power Source"; trail: p.onAc ? (p.charging ? "Charging" : "Power Adapter") : "Battery"; enabled: false }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 2 }
  UiCaption { Layout.leftMargin: 8; text: "Energy Mode" }
  Repeater {
    model: Session.profiles
    UiMacRow {
      required property string modelData
      Layout.fillWidth: true
      title: p.names[modelData] || modelData; checked: Session.profile === modelData
      onAct: Session.setProfile(modelData)
    }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 2 }
  UiMacRow { Layout.fillWidth: true; title: "Battery Settings…"
             onAct: { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settingsId", "power"]) } }
}

// Bluetooth dropdown, macOS layout x Nothing skin (user 2026-11-26; layout after MacShell's Bluetooth popover, MIT, github.com/0-ss/MacShell).
// Bluetooth + switch | Devices + Scan | device rows (check = connected, dots = battery) | Bluetooth Settings…
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.core
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: p
  spacing: 1
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: 284
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  function settings(id) { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settingsId", id]) }
  readonly property var ad: Bluetooth.defaultAdapter
  readonly property bool on: !!ad && ad.enabled
  readonly property var devs: Bluetooth.devices.values.filter(d => d.paired || d.connected || (p.ad && p.ad.discovering))
                                .sort((a, b) => b.connected - a.connected || b.paired - a.paired).slice(0, 7)
  function kindIcon(d) { const i = (d.icon || "").toLowerCase(); return /audio|headset|headphone/.test(i) ? "headphones" : /mouse/.test(i) ? "mouse"
                                                                    : /keyboard/.test(i) ? "keyboard" : /phone/.test(i) ? "device-mobile" : "bluetooth" }

  UiMacHead { Layout.fillWidth: true; title: "Bluetooth"; toggle: true; on: p.on; onAct: if (p.ad) p.ad.enabled = !p.ad.enabled }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 2; Layout.bottomMargin: 2 }
  RowLayout {
    visible: p.on
    Layout.fillWidth: true; Layout.rightMargin: 4
    UiCaption { Layout.leftMargin: 8; text: "Devices" }
    Item { Layout.fillWidth: true }
    UiButton { flat: true; text: p.ad && p.ad.discovering ? "Scanning…" : "Scan"; on: !!p.ad && p.ad.discovering; onClicked: p.ad.discovering = !p.ad.discovering }
  }
  Repeater {
    model: p.on ? p.devs : []
    UiMacRow {
      required property var modelData
      Layout.fillWidth: true
      icon: p.kindIcon(modelData); active: modelData.connected; checked: modelData.connected
      title: modelData.name || modelData.address
      trail: modelData.connected ? "" : modelData.paired ? "Paired" : ""
      meter: modelData.batteryAvailable ? modelData.battery : -1
      onAct: modelData.connected ? modelData.disconnect() : modelData.connect()
    }
  }
  UiCaption { visible: p.on && p.devs.length === 0; Layout.leftMargin: 8; text: "No devices found" }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 2 }
  UiMacRow { Layout.fillWidth: true; title: "Bluetooth Settings…"; onAct: p.settings("bluetooth") }
}

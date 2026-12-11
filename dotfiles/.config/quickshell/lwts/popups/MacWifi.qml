// Network dropdown, macOS layout x Nothing skin (user 2026-11-26; layout after MacShell's Wi-Fi popover, MIT, github.com/0-ss/MacShell).
// Wi-Fi + switch (only with a Wi-Fi card) | Ethernet & VPN | Networks (check = joined, dots = signal) | Network Details… | Network Settings…
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.core
import qs.services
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
  readonly property var devs: Networking.devices.values
  readonly property var wifi: devs.find(d => d.type === DeviceType.Wifi) || null
  readonly property var wired: devs.filter(d => d.type !== DeviceType.Wifi)
  readonly property var nets: wifi && wifi.networks ? wifi.networks.values.slice().sort((a, b) => b.connected - a.connected || b.signalStrength - a.signalStrength).slice(0, 7) : []

  UiMacHead {
    visible: !!p.wifi
    Layout.fillWidth: true; title: "Wi-Fi"; toggle: true; on: Networking.wifiEnabled
    onAct: Networking.wifiEnabled = !Networking.wifiEnabled
  }
  UiMacHead { visible: !p.wifi; Layout.fillWidth: true; title: "Network"; value: p.wired.some(d => d.connected) ? "Online" : "Offline" }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 2; Layout.bottomMargin: 2 }
  UiCaption { visible: p.wired.length > 0; Layout.leftMargin: 8; text: "Ethernet & VPN" }
  Repeater {
    model: p.wired
    UiMacRow {
      required property var modelData
      Layout.fillWidth: true
      icon: "network"; active: modelData.connected
      title: modelData.name || "Ethernet"; trail: modelData.connected ? "Connected" : "Off"
      onAct: p.settings("network")
    }
  }
  UiCaption { visible: !!p.wifi && Networking.wifiEnabled; Layout.leftMargin: 8; Layout.topMargin: 4; text: p.nets.length ? "Networks" : "Searching…" }
  Repeater {
    model: p.wifi && Networking.wifiEnabled ? p.nets : []
    UiMacRow {
      required property var modelData
      Layout.fillWidth: true
      icon: "wifi-high"; active: modelData.connected; checked: modelData.connected
      title: modelData.name; meter: modelData.signalStrength
      onAct: modelData.connected ? modelData.disconnect() : modelData.connect()
    }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 2 }
  UiMacRow { Layout.fillWidth: true; title: "Network Settings…"; onAct: p.settings("network") }
}

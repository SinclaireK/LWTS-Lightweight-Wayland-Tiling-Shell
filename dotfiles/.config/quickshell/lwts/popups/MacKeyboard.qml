// Input source dropdown (bar: the layout letters), macOS layout x Nothing skin (user 2026-11-26; after MacShell's keyboard popover, MIT).
// layouts (check = current, code on the right) | Keyboard Settings…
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
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  Repeater {
    model: Compositor.layoutNames
    UiMacRow {
      required property string modelData
      required property int index
      Layout.fillWidth: true
      title: modelData; trail: Keyboard.code(modelData); checked: index === Compositor.layoutIndex
      onAct: Compositor.act(["switch-layout", String(index)])
    }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 3; Layout.bottomMargin: 3 }
  UiMacRow { Layout.fillWidth: true; title: "Keyboard Settings…"
             onAct: { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settingsId", "keyboard"]) } }
}

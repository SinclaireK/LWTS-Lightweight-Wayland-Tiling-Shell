// Control Center module (macOS layout, Nothing skin; popups/ControlCenter.qml). One outlined plate on the grid.
// Icon mode (`icon` set): small (1x1) = icon over a tiny mono caps label; wide (2x1) = icon square + label + status line.
// Plate mode (no icon): a bare plate, children go inside (sliders, media, the connectivity block).
// Look (cohesive pass 2026-12-10, same language as the bar): a quiet filled plate (`Theme.fill`, no outline, `radiusCtl`), hover = `Theme.fillHover`, on = `Theme.tint` + mark dot + brighter icon (icon fill), focused = focus ring. Click = act, right click = alt (details).
import QtQuick
import qs.core

MouseArea {
  id: m
  property string icon: ""
  property string label: ""
  property string status: ""
  property bool wide: false
  property bool on: false
  property bool focused: false
  property bool info: false        // live data / opens something: drawn bright, never the dim "off" look
  signal act()
  signal alt()
  default property alias content: inner.data
  readonly property bool lit: on || info
  cursorShape: icon !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
  hoverEnabled: icon !== ""
  acceptedButtons: icon !== "" ? (Qt.LeftButton | Qt.RightButton) : Qt.NoButton
  onClicked: e => e.button === Qt.RightButton ? m.alt() : m.act()

  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusCtl
    color: m.icon === "" ? Theme.fill : m.containsMouse ? Theme.fillHover : m.on ? Theme.tint : Theme.fill
    border.width: m.focused ? Theme.borderW * 2 : 0
    border.color: Theme.ring
    Behavior on color { ColorAnimation { duration: Motion.fast } }
  }
  Rectangle {   // the red dot = on
    visible: m.icon !== "" && m.on
    width: Theme.sp6; height: Theme.sp6; radius: width / 2; color: Theme.mark
    anchors { top: parent.top; right: parent.right; margins: Theme.sp6 }
  }
  Item { id: inner; anchors.fill: parent }

  Column {   // small: icon over the label
    visible: m.icon !== "" && !m.wide
    anchors.centerIn: parent
    spacing: Theme.sp2
    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: m.icon; fill: m.on; color: m.lit ? Theme.text : Theme.subtext0 }
    Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, m.width - Theme.sp8); elide: Text.ElideRight
           text: m.label; color: m.lit ? Theme.text : Theme.subtext0
           font.family: Theme.statusFont; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption }
  }
  Row {   // wide: icon square + label / status
    visible: m.icon !== "" && m.wide
    anchors { left: parent.left; leftMargin: Theme.sp12; right: parent.right; rightMargin: Theme.sp12; verticalCenter: parent.verticalCenter }
    spacing: Theme.sp8
    Icon { anchors.verticalCenter: parent.verticalCenter; width: Theme.px(18); name: m.icon; fill: m.on; color: m.lit ? Theme.text : Theme.subtext0 }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - Theme.px(18) - Theme.sp8
      spacing: 0
      Text { width: parent.width; elide: Text.ElideRight; text: m.label; color: Theme.text
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
      Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: m.status; color: Theme.subtext0
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCaption }
    }
  }
}

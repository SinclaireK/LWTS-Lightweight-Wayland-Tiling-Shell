// Dropdown / pop-up button (spec 3, .ui-dropdown): height 28, surface1 + overlay0 border, Inter 13 value + a caret; hover / open surface2 / overlay1.
// `text`, `options` ([[id,"Label"],..]: the button is as wide as the longest one, so UiDropList unfolds out of it at the same width), clicked().
// The owner opens the list from this item (MacSettings: win.popMenu(button, row) -> UiDropList, which hides the button while it is the list).
import QtQuick
import qs.core

Rectangle {
  id: pb
  property string text: ""
  property var options: []
  property bool focusedChip: false
  signal clicked()
  FontMetrics { id: fm; font: t.font }
  readonly property real textW: Math.max(t.implicitWidth, ...(pb.options || []).map(o => fm.advanceWidth(String(o[1]))), 0)
  implicitWidth: Math.ceil(textW) + Theme.sp10 * 2 + Theme.sp8 + Theme.iconMd; implicitHeight: Theme.hMd
  radius: Theme.radiusInner
  color: ma.pressed || ma.containsMouse ? Theme.surface2 : Theme.surface1
  border.width: Theme.borderW; border.color: ma.containsMouse || ma.pressed ? Theme.overlay1 : Theme.overlay0
  Behavior on color { ColorAnimation { duration: Motion.fast } }
  Behavior on border.color { ColorAnimation { duration: Motion.fast } }
  Text { id: t; text: pb.text; color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
         elide: Text.ElideRight; width: Math.min(implicitWidth, pb.width - Theme.sp10 * 2 - Theme.iconMd - Theme.sp8)
         anchors { left: parent.left; leftMargin: Theme.sp10; verticalCenter: parent.verticalCenter } }
  Icon { name: "caret-down"; color: Theme.subtext1; font.pixelSize: Theme.iconMd; anchors { right: parent.right; rightMargin: Theme.sp10; verticalCenter: parent.verticalCenter } }
  MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pb.clicked() }
  UiRing { shown: pb.focusedChip; r: Theme.radiusInner }
}

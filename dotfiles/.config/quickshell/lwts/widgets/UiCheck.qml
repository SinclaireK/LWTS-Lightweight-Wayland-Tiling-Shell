// Checkbox (spec 3, .ui-check): 14 px, surface1 + overlay1 border, check radius; checked = text fill + base tick. `checked`, `text` (label, Inter 13), `focusedChip`, `clicked`.
import QtQuick
import qs.core

MouseArea {
  id: c
  property bool checked: false
  property string text: ""
  property bool focusedChip: false
  implicitWidth: box.width + (text !== "" ? Theme.sp8 + lbl.implicitWidth : 0); implicitHeight: Math.max(Theme.checkSize, Theme.hSm)
  hoverEnabled: true; cursorShape: Qt.PointingHandCursor
  opacity: enabled ? 1 : Theme.opDisabled
  Rectangle {
    id: box
    anchors.verticalCenter: parent.verticalCenter
    width: Theme.checkSize; height: width; radius: Theme.radiusCheck
    color: c.checked ? Theme.text : c.containsMouse ? Theme.surface2 : Theme.surface1
    border.width: Theme.borderW; border.color: c.checked ? Theme.text : c.containsMouse ? Theme.subtext0 : Theme.overlay1
    scale: c.pressed ? 0.92 : 1
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Behavior on scale { NumberAnimation { duration: Motion.instant } }
    Icon { anchors.centerIn: parent; visible: c.checked; name: "check"; color: Theme.base; font.pixelSize: Theme.iconSm }
    UiRing { shown: c.focusedChip; r: box.radius }
  }
  Text { id: lbl; visible: c.text !== ""; anchors { left: box.right; leftMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
         text: c.text; color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
}

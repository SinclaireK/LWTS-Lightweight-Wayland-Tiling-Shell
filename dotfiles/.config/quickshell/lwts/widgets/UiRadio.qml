// Radio (spec 3, .ui-radio): 14 px circle, 6 px dot; checked = text-coloured border + dot. `checked`, `text`, `focusedChip`, `clicked`.
import QtQuick
import qs.core

MouseArea {
  id: c
  property bool checked: false
  property string text: ""
  property bool focusedChip: false
  implicitWidth: ring.width + (text !== "" ? Theme.sp8 + lbl.implicitWidth : 0); implicitHeight: Math.max(Theme.checkSize, Theme.hSm)
  hoverEnabled: true; cursorShape: Qt.PointingHandCursor
  opacity: enabled ? 1 : Theme.opDisabled
  Rectangle {
    id: ring
    anchors.verticalCenter: parent.verticalCenter
    width: Theme.checkSize; height: width; radius: width / 2
    color: c.containsMouse ? Theme.surface2 : Theme.surface1
    border.width: Theme.borderW; border.color: c.checked ? Theme.text : c.containsMouse ? Theme.subtext0 : Theme.overlay1
    scale: c.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: Motion.instant } }
    Rectangle { anchors.centerIn: parent; width: Theme.radioDot; height: width; radius: width / 2; color: c.checked ? Theme.text : "transparent" }
    UiRing { shown: c.focusedChip; r: ring.radius }
  }
  Text { id: lbl; visible: c.text !== ""; anchors { left: ring.right; leftMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
         text: c.text; color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
}

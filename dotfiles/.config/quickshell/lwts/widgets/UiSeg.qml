// One segment of a joined control (the selection is a sliding pill drawn by the owner under the row; hover = a surface0 wash). Inter 340, 12 px.
import QtQuick
import qs.core

MouseArea {
  id: g
  property string text
  property bool on: false
  property bool focusedChip: false
  implicitWidth: label.implicitWidth + Theme.sp8 * 2; implicitHeight: Theme.hSm - Theme.sp2 * 2
  cursorShape: Qt.PointingHandCursor
  hoverEnabled: true
  Rectangle { anchors.fill: parent; radius: Math.max(0, Theme.radiusInner - Theme.sp2)
              color: (g.containsMouse || g.focusedChip) && !g.on ? Theme.surface0 : "transparent"
              Behavior on color { ColorAnimation { duration: Motion.fast } } }
  Text { id: label; anchors.centerIn: parent; text: g.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout
         color: g.on || g.containsMouse || g.focusedChip ? Theme.text : Theme.subtext0
         Behavior on color { ColorAnimation { duration: Motion.fast } } }
  UiRing { shown: g.focusedChip; r: Math.max(0, Theme.radiusInner - Theme.sp2) }
}

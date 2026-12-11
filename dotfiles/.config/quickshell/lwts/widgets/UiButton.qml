// Button / chip (spec 3, style sheet .ui-btn): Inter 340, sentence case, height 28 (`small`: 24). Three looks:
//   primary (or `on`)  inverted: text on the base colour; at most ONE per view
//   default            secondary: surface1 fill, overlay0 border, hover surface2 / overlay1
//   flat               ghost: no fill, subtext1 text, hover surface1
// `focusedChip` = keyboard focus ring (same highlight for mouse hover and keys). `led`: -1 none, 0 = dim dot, 1 = accent dot (a state such as MUTE: lit = active).
import QtQuick
import qs.core

MouseArea {
  id: b
  property string text
  property bool on: false
  property bool primary: false
  property bool small: false
  property bool focusedChip: false
  property bool flat: false          // ghost: no fill at rest (also a chip inside a joined group)
  property real padX: (small ? Theme.sp10 : Theme.sp12) * 2   // total horizontal padding
  property int led: -1
  readonly property bool inv: primary || on
  readonly property bool hot: containsMouse || focusedChip
  readonly property int ledW: led >= 0 ? Theme.dotSm + Theme.sp6 : 0
  implicitWidth: label.implicitWidth + padX + ledW; implicitHeight: small ? Theme.hSm : Theme.hMd
  cursorShape: Qt.PointingHandCursor
  hoverEnabled: true
  opacity: enabled ? (inv && hot ? Theme.opPressed : 1) : Theme.opDisabled
  scale: pressed ? 0.98 : 1
  Behavior on scale { NumberAnimation { duration: Motion.instant } }
  Rectangle {
    anchors.fill: parent; radius: Theme.radiusInner
    color: b.inv ? Theme.text : b.flat ? (b.pressed ? Theme.surface2 : b.hot ? Theme.surface1 : "transparent") : (b.pressed || b.hot ? Theme.surface2 : Theme.surface1)
    border.width: b.flat ? 0 : Theme.borderW
    border.color: b.inv ? Theme.text : b.hot ? Theme.overlay1 : Theme.overlay0
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Behavior on border.color { ColorAnimation { duration: Motion.fast } }
  }
  Row {
    anchors.centerIn: parent; spacing: Theme.sp6
    Rectangle { visible: b.led >= 0; anchors.verticalCenter: parent.verticalCenter
                width: Theme.dotSm; height: width; radius: width / 2
                color: b.led === 1 ? Theme.mark : Theme.overlay2 }
    Text { id: label; text: b.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: b.small ? Theme.tCallout : Theme.tBody
           color: b.inv ? Theme.base : b.flat && !b.hot ? Theme.subtext1 : Theme.text
           Behavior on color { ColorAnimation { duration: Motion.fast } } }
  }
  UiRing { shown: b.focusedChip; r: Theme.radiusInner }
}

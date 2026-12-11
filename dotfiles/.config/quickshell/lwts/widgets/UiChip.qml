// Bar / launcher chip (spec 3, .ui-chip): mono 10, height 20, subtext1; hover surface1; active = surface1 + overlay0 border + text. Click / Enter = act, right click = details.
// `focusedChip` = keyboard focus (ring), `hint` = the Alt-letter shown instead of the label while Alt is held.
import QtQuick
import qs.core

MouseArea {
  id: c
  property string text
  property bool on: false
  property bool focusedChip: false
  property string hint: ""
  signal act()
  signal details()
  property int padX: Theme.sp8
  implicitWidth: lbl.implicitWidth + padX * 2
  implicitHeight: Theme.hXs
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: m => m.button === Qt.RightButton ? details() : act()
  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusInner
    color: c.pressed ? Theme.surface2 : c.on || c.containsMouse ? Theme.surface1 : "transparent"
    border.width: Theme.borderW; border.color: c.on ? Theme.overlay0 : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.fast } }
  }
  UiCaption {
    id: lbl
    anchors.centerIn: parent
    width: parent.width - Theme.sp4; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
    text: c.hint !== "" ? c.hint : c.text
    color: c.hint !== "" ? Theme.text : c.on || c.containsMouse ? Theme.text : Theme.subtext1
  }
  UiRing { shown: c.focusedChip; r: Theme.radiusInner }
}

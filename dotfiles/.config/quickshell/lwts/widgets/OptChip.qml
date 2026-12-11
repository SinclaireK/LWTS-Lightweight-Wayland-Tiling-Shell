// A small outlined chip of the picker's option bar (Nothing: outlined, solid accent when on). `ring` = the keyboard cursor is on it.
import QtQuick
import qs.core

Rectangle {
  id: c
  property string text: ""
  property bool on: false
  property bool ring: false
  property int hh: Math.round(24 * Theme.geo)
  signal clicked()
  implicitWidth: Math.max(Math.round(44 * Theme.geo), lbl.implicitWidth + Math.round(20 * Theme.geo)); implicitHeight: hh
  radius: Math.min(Theme.radiusInner, height / 2)
  color: on ? Theme.accent : hit.containsMouse ? Theme.fillHover : "transparent"
  border.width: ring ? 2 : on ? 0 : 1; border.color: ring ? Theme.ring : Theme.edge
  Behavior on color { ColorAnimation { duration: Motion.duration } }
  Text { id: lbl; anchors.centerIn: parent; text: c.text; color: c.on ? Theme.accentInk : Theme.dim
         font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }   // mono caps like every chip / button
  MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.clicked() }
}

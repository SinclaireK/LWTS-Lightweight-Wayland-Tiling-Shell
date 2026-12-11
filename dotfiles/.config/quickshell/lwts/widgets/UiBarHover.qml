// The one hover / pressed / open plate of every bar item (UiStat, tray icons, app name, menus, clock): same radius (`Theme.radiusCtl`),
// same fills (`Theme.fillHover`, `Theme.tint`), same inset. Put it as the FIRST child of the item's MouseArea; `area` = that MouseArea.
import QtQuick
import qs.core

Rectangle {
  property Item area: parent
  property bool open: false           // the item's panel is out (dock: the app is the focused window)
  property int inset: Theme.sp4       // top / bottom inset (bar: 4; the dock sizes its own wrapper and sets 0)
  anchors { fill: parent; topMargin: inset; bottomMargin: inset }
  radius: Theme.radiusCtl
  color: open || (area && area.pressed) ? Theme.tint : area && area.containsMouse ? Theme.fillHover : "transparent"
  Behavior on color { ColorAnimation { duration: Motion.instant } }
}

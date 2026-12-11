// Mac x Nothing drop row (user 2026-11-26): the row of a macOS menu-bar dropdown, thin, in the LWTS skin.
// [line icon, Fill + red dot when `active`] title (UI font)  ........  trail (mono caps, dim) | check | dot meter
// No icon = a plain menu item ("Sound Settings…"). Hover = quiet fill (Theme.radiusInner). `danger` = red title.
// Keys: `focused` + `act` (popups/panelkeys.js). Right click = `alt`. `armed` = the owner asks for a second click (title turns red).
import QtQuick
import qs.core

MouseArea {
  id: r
  property string icon: ""
  property string title: ""
  property string sub: ""          // a second, dim line (device kind, signal, ...)
  property string trail: ""
  property bool active: false      // icon square in the accent (connected / current)
  property bool checked: false     // a check mark at the end (the chosen one of N)
  property real meter: -1          // 0..1 = four dots (signal / battery); -1 = none
  property bool danger: false
  property bool armed: false
  property bool focused: false
  signal act()
  signal alt()
  implicitHeight: sub !== "" ? Math.max(24, Math.round(30 * Theme.geo)) : Math.max(18, Math.round(22 * Theme.geo))   // user 2026-12-09: smaller (was 34 / 26)
  implicitWidth: Math.round(200 * Theme.geo)
  opacity: enabled ? 1 : 0.4
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: e => e.button === Qt.RightButton ? r.alt() : r.act()

  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusInner
    color: r.containsMouse || r.focused ? Theme.fillHover : "transparent"
    border.width: r.focused ? 1 : 0; border.color: Theme.ring
  }
  Row {
    anchors { left: parent.left; leftMargin: r.icon !== "" ? 4 : 8; verticalCenter: parent.verticalCenter }
    width: parent.width - (r.icon !== "" ? 4 : 8) - tail.width - 10
    spacing: Math.round(8 * Theme.geo)
    Item {   // Nothing: a plain line icon (Fill when active) + the LED dot, no grey square
      visible: r.icon !== ""
      width: Math.round(20 * Theme.geo); height: Math.round(20 * Theme.geo)
      anchors.verticalCenter: parent.verticalCenter
      Icon { anchors.centerIn: parent; name: r.icon; fill: r.active; color: r.active ? Theme.text : Theme.dim }
      Rectangle { visible: r.active; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.mark; anchors { top: parent.top; right: parent.right } }
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - (r.icon !== "" ? 28 : 0)
      Text { width: parent.width; elide: Text.ElideRight; text: r.armed ? r.title + "?" : r.title
             color: r.danger || r.armed ? Theme.red : Theme.text
             font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }
      Text { visible: r.sub !== ""; width: parent.width; elide: Text.ElideRight; text: r.sub; color: Theme.dim
             font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption }
    }
  }
  Row {
    id: tail
    anchors { right: parent.right; rightMargin: Math.round(8 * Theme.geo); verticalCenter: parent.verticalCenter }
    spacing: Math.round(6 * Theme.geo)
    Text { visible: r.trail !== ""; anchors.verticalCenter: parent.verticalCenter; text: r.trail; color: Theme.dim
           font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption }
    Row {   // four dots, Nothing style (signal / battery)
      visible: r.meter >= 0
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Repeater { model: 4; Rectangle { required property int index; width: Math.round(3 * Theme.geo); height: Math.round(3 * Theme.geo); radius: 1.5; color: Theme.text
                                       opacity: r.meter * 4 >= index + 0.5 ? 1 : 0.2 } }
    }
    Icon { visible: r.checked; anchors.verticalCenter: parent.verticalCenter; name: "check"; color: Theme.text; font.pixelSize: Theme.tCallout }
  }
}

// Drop header: the title line of a drop panel. Title (Handjet, UPPERCASE, `Theme.tTitle` min 20) .... value (Handjet numerals or mono) | UiToggle (when `toggle`).
// With a toggle the whole line is a key row (`focused` + `act` = flip it, popups/panelkeys.js).
import QtQuick
import qs.core

MouseArea {
  id: h
  property string title: ""
  property string value: ""
  property bool num: false         // value in the dot font (a number)
  property bool toggle: false
  property bool on: false
  property bool focused: false
  signal act()
  readonly property int titlePx: Math.max(20, Theme.tTitle)
  implicitHeight: Math.max(Theme.hMd + Theme.sp4, titlePx + Theme.sp8)
  implicitWidth: Theme.wField
  enabled: toggle
  hoverEnabled: toggle
  cursorShape: toggle ? Qt.PointingHandCursor : Qt.ArrowCursor
  onClicked: act()

  Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: h.focused ? Theme.tint : h.toggle && h.containsMouse ? Theme.fillHover : "transparent" }
  UiTitle {
    anchors { left: parent.left; leftMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
    text: h.title; size: h.titlePx
  }
  Row {
    anchors { right: parent.right; rightMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
    spacing: Theme.sp8
    UiTitle { visible: h.value !== ""; anchors.verticalCenter: parent.verticalCenter; text: h.value; color: Theme.subtext1; size: h.titlePx }
    UiToggle { visible: h.toggle; anchors.verticalCenter: parent.verticalCenter; on: h.on; onClicked: h.act() }
  }
  UiRing { shown: h.focused && h.toggle; inset: true; r: Theme.radiusInner }
}

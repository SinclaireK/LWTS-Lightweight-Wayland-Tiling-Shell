// Section header (spec 5, .ui-sec-head): accent marker dot, mono UPPERCASE title, hairline rule, mono count. The only place a section gets an accent.
// `title`, `count` (-1 = none, else shown as 2 digits), `dot` (false = no marker).
import QtQuick
import qs.core

Item {
  id: h
  property string title: ""
  property int count: -1
  property bool dot: true
  implicitHeight: Math.max(Theme.dotSm, cap.implicitHeight) + Theme.sp2 * 2
  implicitWidth: Theme.wField
  Row {
    id: lead
    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
    spacing: Theme.sp8
    Rectangle { visible: h.dot; anchors.verticalCenter: parent.verticalCenter; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark }
    UiCaption { id: cap; anchors.verticalCenter: parent.verticalCenter; text: h.title }
  }
  Rectangle { anchors { left: lead.right; leftMargin: Theme.sp8; right: cnt.visible ? cnt.left : parent.right; rightMargin: cnt.visible ? Theme.sp8 : 0; verticalCenter: parent.verticalCenter }
              height: Theme.borderW; color: Theme.overlay0 }
  UiCaption { id: cnt; visible: h.count >= 0; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: (h.count < 10 ? "0" : "") + h.count }
}

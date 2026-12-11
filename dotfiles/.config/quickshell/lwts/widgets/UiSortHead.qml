// Column header of a sortable list (Tasks): mono caps label, a red dot while it is the sort key, an optional total beside it.
import QtQuick
import qs.core

MouseArea {
  id: h
  property string label
  property string total: ""
  property bool active: false
  property bool alignRight: false
  implicitHeight: Math.max(16, Math.round(20 * Theme.geo)); cursorShape: Qt.PointingHandCursor
  Row {
    spacing: Math.round(6 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
    anchors.right: h.alignRight ? parent.right : undefined; anchors.rightMargin: Math.round(6 * Theme.geo)
    anchors.left: h.alignRight ? undefined : parent.left; anchors.leftMargin: Math.round(10 * Theme.geo)
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(5 * Theme.geo); height: Math.round(5 * Theme.geo); radius: 2.5; color: Theme.red; opacity: h.active ? 1 : 0 }
    UiCaption { text: h.label; color: h.active ? Theme.text : Theme.dim }
    UiCaption { text: h.total; color: Theme.text }
  }
}

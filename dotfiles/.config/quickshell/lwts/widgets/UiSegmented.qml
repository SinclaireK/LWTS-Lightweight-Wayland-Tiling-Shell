// Segmented control (spec 3, .ui-segmented): base-coloured track, overlay0 border, padding 2, height 24; ONE surface1 pill glides to the picked segment.
// `options` = [[id, "Label"], ...], `current` = the picked id, signal picked(id). First show has no flight.
import QtQuick
import qs.core

Rectangle {
  id: sg
  property var options: []
  property var current
  signal picked(var id)
  implicitWidth: row.implicitWidth + Theme.sp2 * 2; implicitHeight: Theme.hSm
  radius: Theme.radiusInner; color: Theme.base; border.width: Theme.borderW; border.color: Theme.overlay0

  Rectangle {
    id: pill
    readonly property int idx: sg.options.findIndex(o => String(sg.current) === String(o[0]))
    readonly property Item seg: (row.implicitWidth, idx >= 0 ? rep.itemAt(idx) : null)
    property bool live: false
    Component.onCompleted: Qt.callLater(() => live = true)
    visible: !!seg
    x: seg ? row.x + seg.x : 0; y: row.y; width: seg ? seg.width : 0; height: row.height
    radius: Math.max(0, Theme.radiusInner - Theme.sp2); color: Theme.surface1
    Behavior on x { enabled: pill.live; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
    Behavior on width { enabled: pill.live; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
  }
  Row {
    id: row
    x: Theme.sp2; y: Theme.sp2; height: parent.height - Theme.sp2 * 2
    spacing: Theme.sp2
    Repeater {
      id: rep
      model: sg.options
      UiSeg {
        required property var modelData
        height: row.height
        text: modelData[1]
        on: String(sg.current) === String(modelData[0])
        onClicked: sg.picked(modelData[0])
      }
    }
  }
}

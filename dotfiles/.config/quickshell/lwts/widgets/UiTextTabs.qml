// Tabs (spec 3, .ui-tab): Inter 13, height 28, subtext0; the picked one is text-coloured with a 2 px text-colour bar gliding under it; hover surface1.
// For a 2-3 way view switch that sits INSIDE a card header (Sound: Output / Input). `options` [[id,"Label"],..], `current`, picked(id).
import QtQuick
import qs.core

Item {
  id: tt
  property var options: []
  property var current
  signal picked(var id)
  implicitWidth: row.implicitWidth; implicitHeight: Theme.hMd

  Row {
    id: row
    spacing: Theme.sp4
    Repeater {
      id: rep
      model: tt.options
      Item {
        id: lab
        required property var modelData
        readonly property bool on: String(tt.current) === String(modelData[0])
        implicitWidth: t.implicitWidth + Theme.sp12 * 2; implicitHeight: tt.height
        Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: ma.pressed ? Theme.surface2 : ma.containsMouse ? Theme.surface1 : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } } }
        Text { id: t; anchors.centerIn: parent; text: lab.modelData[1]
               color: lab.on || ma.containsMouse ? Theme.text : Theme.subtext0
               font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
               Behavior on color { ColorAnimation { duration: Motion.fast } } }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: tt.picked(lab.modelData[0]) }
      }
    }
  }
  Rectangle {   // the bar under the picked tab
    id: bar
    readonly property int idx: tt.options.findIndex(o => String(tt.current) === String(o[0]))
    readonly property Item it: (row.implicitWidth, idx >= 0 ? rep.itemAt(idx) : null)
    property bool live: false
    Component.onCompleted: Qt.callLater(() => live = true)
    visible: !!it
    x: it ? it.x : 0; width: it ? it.implicitWidth : 0
    y: tt.height - Theme.sp2; height: Theme.sp2; color: Theme.text
    Behavior on x { enabled: bar.live; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
    Behavior on width { enabled: bar.live; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
  }
}

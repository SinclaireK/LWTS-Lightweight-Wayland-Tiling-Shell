// Desktop widget: CPU / GPU / RAM as thin tracks with the number at the right, temperatures under the caption (idea: Ryoku / Angel OS system tiles, own code).
import QtQuick
import qs.core
import qs.services
import qs.widgets

UiWidgetCard {
  id: w
  caption: "System"
  Binding { target: SysMon; property: "active"; value: w.awake; when: w.awake }
  readonly property var rows: [
    { l: "CPU", v: SysMon.cpu, t: SysMon.cpuTemp > 0 ? SysMon.cpuTemp + "°" : "" },
    { l: "GPU", v: SysMon.gpu, t: SysMon.gpuTemp > 0 ? SysMon.gpuTemp + "°" : "" },
    { l: "RAM", v: SysMon.ram, t: SysMon.ramGb > 0 ? SysMon.ramGb.toFixed(1) + "G" : "" }
  ]
  Column {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    spacing: Math.round(8 * Theme.geo)
    Repeater {
      model: w.rows
      Item {
        required property var modelData
        width: parent.width; height: Math.round(18 * Theme.geo)
        UiCaption { id: lb; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.l; width: Math.round(34 * Theme.geo) }
        DotMeter { anchors.left: lb.right; anchors.right: vl.left; anchors.rightMargin: Math.round(10 * Theme.geo); anchors.verticalCenter: parent.verticalCenter; fit: width; value: parent.modelData.v
                   litColor: parent.modelData.v > 0.9 ? Theme.red : Theme.text }
        Row {
          id: vl; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(6 * Theme.geo)
          UiCaption { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.modelData.t; visible: text !== "" }
          UiNum { anchors.verticalCenter: parent.verticalCenter; text: Math.round(parent.parent.modelData.v * 100); size: Theme.tTitle3; width: Math.round(30 * Theme.geo); horizontalAlignment: Text.AlignRight }
        }
      }
    }
  }
}

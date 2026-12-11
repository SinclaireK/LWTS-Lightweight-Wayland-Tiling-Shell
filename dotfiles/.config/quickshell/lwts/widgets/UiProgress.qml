// Progress / meter (spec 3, .ui-progress): 4 px track (surface2), subtext1 fill (text when `active`), pill ends. `value` 0..1, optional `label` + `valueText` line above.
import QtQuick
import qs.core

Item {
  id: p
  property real value: 0
  property bool active: false
  property string label: ""
  property string valueText: ""
  implicitWidth: Theme.wField
  implicitHeight: (head.visible ? head.height + Theme.sp6 : 0) + Theme.sliderTrack
  Item {
    id: head; visible: p.label !== "" || p.valueText !== ""; width: parent.width; height: visible ? Math.max(l.implicitHeight, v.implicitHeight) : 0
    Text { id: l; text: p.label; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
    UiCaption { id: v; anchors.right: parent.right; text: p.valueText; font.capitalization: Font.MixedCase }
  }
  Rectangle {
    y: parent.height - Theme.sliderTrack; width: parent.width; height: Theme.sliderTrack
    radius: Math.min(Theme.radiusPill, height / 2); color: Theme.surface2; clip: true
    Rectangle { width: parent.width * Math.max(0, Math.min(1, p.value)); height: parent.height; radius: parent.radius; color: p.active ? Theme.text : Theme.subtext1
                Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } } }
  }
}

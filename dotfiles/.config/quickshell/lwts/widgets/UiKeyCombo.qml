// Recordable key combination (Settings shortcuts, Switch layout, Caps Lock): a row of key caps that is also the record button.
// States, one look everywhere: idle = outlined caps (hover / press fill like UiButton), recording = accent caps + red LED before them
// (the caps show the keys held so far), conflict = red outline + red text + red LED (the keys are taken / not possible).
// `keys` (array of cap texts), `recording`, `conflict`, `off` (dimmed, e.g. a switched-off shortcut), `focused` (key cursor ring).
// Owner handles clicked() (start / stop recording); this widget never touches keys or config.
//   UiKeyCombo { keys: ["Mod", "T"]; recording: capt; onClicked: start() }
import QtQuick
import qs.core

MouseArea {
  id: kc
  property var keys: []
  property bool recording: false
  property bool conflict: false
  property bool off: false
  property bool focused: false
  readonly property bool hot: containsMouse || focused
  readonly property int ledW: recording || conflict ? Math.round(6 * Theme.scale) + 6 : 0
  implicitWidth: caps.implicitWidth + ledW; implicitHeight: Math.round(24 * Theme.geo)
  width: implicitWidth; height: implicitHeight
  hoverEnabled: true; cursorShape: Qt.PointingHandCursor

  Rectangle {   // the LED: lit red while recording or on a conflict
    visible: kc.recording || kc.conflict
    anchors.verticalCenter: parent.verticalCenter
    width: Math.round(6 * Theme.scale); height: width; radius: width / 2; color: Theme.red
  }
  Row {
    id: caps
    x: kc.ledW; spacing: Math.round(4 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
    opacity: kc.off && !kc.recording ? 0.45 : 1
    Repeater {
      model: kc.keys
      Rectangle {
        required property string modelData
        height: Math.round(22 * Theme.geo); width: capT.implicitWidth + Math.round(12 * Theme.geo); radius: Theme.radiusCtl
        color: kc.conflict ? "transparent" : kc.recording ? Theme.accent : kc.pressed ? Theme.edge : kc.hot ? Theme.fillHover : Theme.fill
        border.width: 1
        border.color: kc.conflict ? Theme.red : kc.recording ? Theme.accent : kc.hot ? Theme.dim : Theme.edge
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }
        Text { id: capT; anchors.centerIn: parent; text: parent.modelData.toUpperCase(); font.family: Theme.label; font.pixelSize: Theme.tSecond
               color: kc.conflict ? Theme.red : kc.recording ? Theme.accentInk : Theme.text }
      }
    }
  }
  Rectangle {   // keyboard cursor ring
    visible: kc.focused
    anchors { fill: caps; leftMargin: -3; rightMargin: -3; topMargin: -3; bottomMargin: -3 }
    radius: Theme.radiusCtl; color: "transparent"; border.width: 1; border.color: Theme.accent
  }
}

// Switch (spec 3, style sheet .ui-toggle): 32x18 pill, knob 12. Off: surface2 track + overlay1 border + subtext1 knob. On: accent track + accent-fg knob.
// The one definition: Settings rows, pickers. API: `on`, `focusedChip` (keyboard focus ring), `clicked` (MouseArea). Radius follows the preset (None = square).
import QtQuick
import qs.core

MouseArea {
  id: sw
  property bool on: false
  property bool focusedChip: false
  implicitWidth: Theme.toggleW; implicitHeight: Math.max(Theme.toggleH, Theme.hSm)   // the hit area keeps the row height; the track is centred
  cursorShape: Qt.PointingHandCursor
  hoverEnabled: true
  opacity: enabled ? 1 : Theme.opDisabled
  Rectangle {
    id: track
    anchors.centerIn: parent
    width: Theme.toggleW; height: Theme.toggleH
    radius: Math.min(Theme.radiusPill, height / 2)
    color: sw.on ? Theme.mark : Theme.surface2
    border.width: Theme.borderW; border.color: sw.on ? Theme.mark : sw.containsMouse ? Theme.subtext0 : Theme.overlay1
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Behavior on border.color { ColorAnimation { duration: Motion.fast } }
    Rectangle {
      id: knob
      readonly property real pad: (Theme.toggleH - Theme.toggleKnob) / 2
      width: Theme.toggleKnob; height: width; y: pad - Theme.borderW
      radius: Math.min(Theme.radiusPill, width / 2)
      x: (sw.on ? track.width - width - pad : pad) - Theme.borderW
      color: sw.on ? Theme.accentFg : sw.containsMouse ? Theme.text : Theme.subtext1
      scale: sw.pressed ? 0.9 : 1
      Behavior on x { NumberAnimation { duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on color { ColorAnimation { duration: Motion.fast } }
      Behavior on scale { NumberAnimation { duration: Motion.instant } }
    }
    UiRing { shown: sw.focusedChip; r: track.radius }
  }
}

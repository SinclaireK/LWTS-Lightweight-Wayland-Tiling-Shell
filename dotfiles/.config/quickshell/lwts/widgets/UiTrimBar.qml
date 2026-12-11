// Nothing dot timeline for video (clip library): a row of dots, the played part lit, the rest dim, the parts outside the kept range
// faint; red playhead. `trim` shows the in / out brackets (drag them). `duration`, `position`, `inMs`, `outMs` (ms);
// signals seek(ms) (click / drag on the track), moveIn(ms), moveOut(ms) (owner clamps and stores).
import QtQuick
import qs.core

Item {
  id: tb
  property real duration: 0
  property real position: 0
  property real inMs: 0
  property real outMs: 0
  property bool trim: true
  signal seek(real ms)
  signal moveIn(real ms)
  signal moveOut(real ms)
  signal released()
  implicitHeight: Math.round(28 * Theme.geo)

  readonly property int dot: 3
  readonly property int pitch: Math.round(5 * Theme.geo)
  readonly property int count: Math.max(1, Math.floor((width + pitch - dot) / pitch))
  readonly property real dur: Math.max(1, duration)
  function xOf(ms) { return Math.round(width * Math.max(0, Math.min(ms, dur)) / dur) }
  function msOf(x) { return Math.max(0, Math.min(dur, x / Math.max(1, width) * dur)) }

  Row {
    anchors.verticalCenter: parent.verticalCenter
    spacing: tb.pitch - tb.dot
    Repeater {
      model: tb.count
      Rectangle {
        required property int index
        readonly property real ms: (index + 0.5) / tb.count * tb.dur
        readonly property bool kept: !tb.trim || (ms >= tb.inMs && ms <= tb.outMs)
        width: tb.dot; height: tb.dot; radius: tb.dot / 2
        color: Theme.text
        opacity: !kept ? 0.12 : ms <= tb.position ? 1 : 0.32
      }
    }
  }
  MouseArea {   // scrub
    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
    onPressed: e => tb.seek(tb.msOf(e.x))
    onPositionChanged: e => { if (pressed) tb.seek(tb.msOf(e.x)) }
    onReleased: tb.released()
  }
  Rectangle {   // playhead
    x: tb.xOf(tb.position) - 1; width: 2; height: parent.height
    color: Theme.red
  }
  Repeater {   // [ ] brackets
    model: tb.trim ? [0, 1] : []
    Item {
      id: br
      required property int modelData
      readonly property real ms: modelData === 0 ? tb.inMs : tb.outMs
      x: tb.xOf(ms) - (modelData === 0 ? 0 : width); width: Math.round(7 * Theme.geo); height: tb.height
      readonly property color ink: bma.containsMouse || bma.pressed ? Theme.text : Theme.dim
      Rectangle { x: br.modelData === 0 ? 0 : br.width - 1; width: 1; height: parent.height; color: br.ink }
      Rectangle { x: br.modelData === 0 ? 0 : 0; width: br.width; height: 1; color: br.ink }
      Rectangle { y: br.height - 1; width: br.width; height: 1; color: br.ink }
      MouseArea {
        id: bma
        anchors { fill: parent; margins: -6 }
        hoverEnabled: true; cursorShape: Qt.SizeHorCursor
        onPositionChanged: e => {
          if (!pressed) return;
          const ms = tb.msOf(mapToItem(tb, e.x, 0).x);
          if (br.modelData === 0) tb.moveIn(ms); else tb.moveOut(ms);
        }
        onReleased: tb.released()
      }
    }
  }
}

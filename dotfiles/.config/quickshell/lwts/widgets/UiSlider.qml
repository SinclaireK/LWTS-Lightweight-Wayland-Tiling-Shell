// THE slider (spec 3, .ui-slider): 4 px track (surface2), subtext1 fill (text on hover / drag), 12 px thumb. Greys only, never accent.
// One primitive, variants by property (Slider, KnoblessSlider are thin wrappers over this):
//   knob: false            no thumb (Settings sliders)         showValue: true   value text on the right (mono 11, with `unit` / `format`)
//   steps [..] | stepSize  discrete grid, click / drag snaps; none = continuous from..to
//   softMax                the part of the track past this value is drawn in `warning` (volume boost past 100 %)
//   throttleMs             > 0: while dragging moved() is sent at most this often + once on release (settings.toml writes)
// Keys: set `highlighted` and call stepBy(+-1), or give it focus (Left / Right). Wheel steps. Emits moved(value) only; the owner writes it and binds `value` back.
import QtQuick
import qs.core

Item {
  id: s
  property real value: 0
  property real from: 0
  property real to: 1
  property real stepSize: 0
  property var steps: []
  property bool knob: true
  property bool showValue: false
  property string unit: ""
  property var format: null                // optional v => text, wins over unit
  property real softMax: 0                 // 0 = off
  property real wheelStep: 0               // 0 = one grid step, or 5 % of the range when continuous
  property int throttleMs: 0
  property bool highlighted: activeFocus
  signal moved(real value)

  implicitHeight: Theme.hSm
  implicitWidth: Theme.wSlider
  activeFocusOnTab: true
  opacity: enabled ? 1 : Theme.opDisabled

  readonly property real lo: steps.length ? Math.min(...steps) : from
  readonly property real hi: steps.length ? Math.max(...steps) : to
  property real pending: 0
  property bool dragging: false
  readonly property real shown: dragging && throttleMs > 0 ? pending : value
  readonly property real frac: hi > lo ? Math.max(0, Math.min(1, (shown - lo) / (hi - lo))) : 0
  readonly property real softFrac: softMax > 0 && hi > lo ? Math.max(0, Math.min(1, (softMax - lo) / (hi - lo))) : 1
  readonly property string text: format ? format(shown) : (+shown.toFixed(2)) + (unit ? (unit === "%" ? "%" : " " + unit) : "")
  readonly property bool hot: area.containsMouse || dragging
  Timer { id: throttle; interval: s.throttleMs; onTriggered: if (s.dragging && s.pending !== s.value) s.moved(s.pending) }

  function snap(v) {
    if (steps.length) return steps.reduce((a, b) => Math.abs(b - v) < Math.abs(a - v) ? b : a);
    if (stepSize > 0) return Math.max(from, Math.min(to, from + Math.round((v - from) / stepSize) * stepSize));
    return Math.max(lo, Math.min(hi, v));
  }
  function setAt(x) {
    const v = snap(lo + Math.max(0, Math.min(1, x / track.width)) * (hi - lo));
    if (throttleMs <= 0) { if (v !== value) moved(v); return }
    pending = v; if (!throttle.running) throttle.start();
  }
  function stepBy(d) {
    if (steps.length) {
      const sorted = steps.slice().sort((a, b) => a - b), i = sorted.indexOf(snap(value));
      const v = sorted[Math.max(0, Math.min(sorted.length - 1, i + d))];
      if (v !== value) moved(v);
    } else {
      const st = wheelStep > 0 ? wheelStep : stepSize > 0 ? stepSize : (hi - lo) * 0.05;
      const v = snap(value + d * st); if (v !== value) moved(v);
    }
  }
  Keys.onLeftPressed: stepBy(-1)
  Keys.onRightPressed: stepBy(1)

  Item {   // the track + its hit area; ends where the value text begins
    id: track
    anchors { left: parent.left; right: valueText.visible ? valueText.left : parent.right; rightMargin: valueText.visible ? Theme.sp10 : 0; verticalCenter: parent.verticalCenter }
    height: Math.max(Theme.sliderThumb, Theme.sliderTrack)
    Rectangle {
      id: rail
      anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Theme.sliderTrack
      radius: Math.min(Theme.radiusPill, height / 2); color: Theme.surface2
      Rectangle {   // fill
        width: parent.width * s.frac; height: parent.height; radius: parent.radius
        color: s.hot ? Theme.text : Theme.subtext1
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on width { enabled: !s.dragging; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
      }
      Rectangle {   // the boost part (past softMax): warning
        visible: s.softMax > 0 && s.frac > s.softFrac
        x: parent.width * s.softFrac; width: parent.width * (s.frac - s.softFrac); height: parent.height; radius: parent.radius
        color: Theme.warning
      }
    }
    Rectangle {   // thumb
      id: thumb
      visible: s.knob
      width: Theme.sliderThumb; height: width; radius: width / 2
      anchors.verticalCenter: parent.verticalCenter
      x: Math.max(0, Math.min(parent.width - width, parent.width * s.frac - width / 2))
      color: Theme.text; border.width: Theme.borderW; border.color: Theme.base
      scale: area.pressed ? 1.18 : area.containsMouse ? 1.1 : 1
      Behavior on scale { NumberAnimation { duration: Motion.fast } }
      Behavior on x { enabled: !s.dragging; NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
      UiRing { shown: s.highlighted && s.activeFocus; r: width / 2 }
    }
    MouseArea {
      id: area
      anchors { fill: parent; topMargin: -Theme.sp8; bottomMargin: -Theme.sp8 }   // easier to hit than the thin track
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onPressed: m => { s.forceActiveFocus(); s.pending = s.value; s.dragging = true; s.setAt(m.x) }
      onPositionChanged: m => { if (pressed) s.setAt(m.x) }
      onReleased: { throttle.stop(); const v = s.pending; const was = s.throttleMs > 0; s.dragging = false; if (was && v !== s.value) s.moved(v) }
      onCanceled: { throttle.stop(); s.dragging = false }
      onWheel: w => s.stepBy(w.angleDelta.y > 0 ? 1 : -1)
    }
  }
  Item {   // value text: mono 11, subtext1; digits roll to the new value, jump while dragged
    id: valueText
    visible: s.showValue
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    width: Theme.sp32 + Theme.sp20; height: num.height
    UiRollNum {
      id: num
      anchors.right: parent.right
      text: s.text; family: Theme.mono; size: Theme.tSecond; instant: s.dragging
      color: s.hot || s.highlighted ? Theme.text : Theme.subtext1
    }
  }
}

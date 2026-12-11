// Level meter: a solid 3 px track with a fill (the HTML spec's .bar-track; the dot-matrix look is gone, user 2026-12-09).
// Same API as before (value, count, fit, dotSize, gap, hot, hotColor, litColor, wave): callers keep working. Colours only from Theme.
import QtQuick
import qs.core

Row {
  id: m
  property real value: 0        // 0..1
  property int count: 20        // without `fit`: the track is count * 6 px wide
  property real fit: 0          // > 0: fill exactly this width (a slider track)
  property real gap: Math.round(3 * Theme.geo)          // kept for old callers
  property real dotSize: Math.round(4 * Theme.geo)      // sets the meter height (the track itself is 3 px)
  property real hot: 2          // level above which the fill changes colour; 2 = never
  property color hotColor: Theme.accent
  property color litColor: Theme.text
  property bool wave: false     // kept for old callers
  readonly property int n: fit > 0 ? Math.max(2, Math.floor((fit + gap) / (dotSize + gap))) : count   // steps of the old dot row: the lock screen counts password characters with it
  readonly property real trackW: fit > 0 ? fit : count * 6
  readonly property real v: Math.max(0, Math.min(1, value))
  Item {
    width: m.trackW; height: Math.max(3 * Theme.borderW, m.dotSize)
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 3 * Theme.borderW; radius: height / 2; color: Theme.fill }
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter; height: 3 * Theme.borderW; radius: height / 2
      width: parent.width * m.v
      color: m.v > m.hot ? m.hotColor : m.litColor
      Behavior on width { NumberAnimation { duration: Motion.off ? 0 : 60; easing.type: Easing.OutQuad } }
    }
  }
}

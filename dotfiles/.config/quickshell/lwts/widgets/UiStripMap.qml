// Mouse scrollbar for niri's scrolling strip (user 2026-11-26: "how to scroll the strip with the mouse only"): a mini map of the columns
// of one workspace. One segment per column, its width follows the column's width; focused = solid text colour, the rest dim. Click = go to that column (niri scrolls the view), wheel = previous / next column,
// press and drag = scrub along the strip. `cols` = [{ id (a window of the column), w (px), vis (on screen), foc }].
import QtQuick
import qs.core

MouseArea {
  id: m
  property var cols: []
  property real maxW: Math.round(120 * Theme.geo)
  signal pick(int id)
  signal step(int d)
  readonly property real total: cols.reduce((a, c) => a + Math.max(1, c.w), 0)
  readonly property real k: total > 0 ? Math.min(1, (maxW - (cols.length - 1) * gap) / total) : 1
  readonly property int gap: 2
  implicitWidth: row.implicitWidth + Math.round(12 * Theme.geo); implicitHeight: Math.round(20 * Theme.geo)
  hoverEnabled: true
  property bool shown: true   // the owner's condition; the map fades + scales in / out instead of popping
  visible: opacity > 0.01
  opacity: shown ? (containsMouse || pressed ? 1 : 0.55) : 0   // quiet at rest (user: less noticeable), full on hover
  Behavior on opacity { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enterCurve } }
  cursorShape: Qt.PointingHandCursor
  property real acc: 0
  onWheel: w => { acc += (w.angleDelta.y || -w.angleDelta.x); if (Math.abs(acc) < 120) return; m.step(acc > 0 ? -1 : 1); acc = 0 }
  function at(x) { const p = mapToItem(row, x, 0).x; for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (p < it.x + it.width + gap / 2) return i } return rep.count - 1 }
  property int last: -1
  onPressed: e => { last = at(e.x); if (cols[last]) m.pick(cols[last].id) }
  onPositionChanged: e => { if (!pressed) return; const i = at(e.x); if (i !== last && cols[i]) { last = i; m.pick(cols[i].id) } }
  Row {
    id: row
    anchors.centerIn: parent
    spacing: m.gap
    Repeater {
      id: rep
      model: m.cols
      Rectangle {
        required property var modelData
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(Math.round(6 * Theme.geo), Math.round(modelData.w * m.k)); height: m.containsMouse ? Math.round(4 * Theme.geo) : 2; radius: height / 2
        // niri 26.04 gives no on-screen flag (tile_pos_in_workspace_view is null): focused = solid, the rest = dim
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22)   // all dim: the focused one is the gliding thumb below
        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
        Behavior on height { NumberAnimation { duration: Motion.fast } }
      }
    }
  }
  Rectangle {   // the thumb: glides to the focused column (x + width ease together, Motion.normal, no overshoot), like a scrollbar thumb
    id: thumb
    readonly property int fi: m.cols.findIndex(c => c.foc)
    readonly property var it: fi >= 0 && rep.count > fi ? rep.itemAt(fi) : null
    visible: !!it
    x: it ? row.x + it.x : 0
    y: it ? row.y + it.y : 0
    width: it ? it.width : 0; height: it ? it.height : 0; radius: height / 2
    color: Theme.text
    Behavior on x { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
    Behavior on width { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
  }
  scale: shown ? 1 : 0.85
  Behavior on scale { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enterCurve } }
}

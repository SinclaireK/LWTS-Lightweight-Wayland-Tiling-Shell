// Workspace OSD (user 2026-11-26): the bar has no workspace dots any more (Mac left side); on a workspace switch a small drop flows
// out of the bar's centre for ~0.8 s: the dot row (active = a stretched bar, like the old bar dots) over the number in dot-matrix.
// Takes no input (not in the bar's input mask): clicks go to the windows under it. Not over a fullscreen window, not in game mode.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: w
  required property var bar
  anchors.fill: parent
  readonly property bool atBottom: Prefs.barPosition === "bottom"
  readonly property string out: bar.screen ? bar.screen.name : ""
  readonly property var wss: Compositor.workspacesOn(out)
  readonly property var cur: wss.find(x => x.active) || null
  Component.onCompleted: bar.wsDrop = drop
  property bool ready: false
  Timer { interval: 1500; running: true; onTriggered: w.ready = true }   // no OSD for the start-up state
  Connections {
    target: Compositor
    function onFocusedWorkspaceIdChanged() {
      if (!w.ready || Theme.game || w.bar.fsHere || Compositor.focusedOutput !== w.out) return;
      drop.open(); hide.restart();
    }
  }
  Timer { id: hide; interval: 800; onTriggered: drop.close() }

  Droplet {
    id: drop
    flip: w.atBottom
    fullWidth: Math.max(96, dots.implicitWidth + 32)
    fullHeight: col.implicitHeight + 20
    anchorX: -1   // the bar's centre
    y: w.atBottom ? w.height - w.bar.barH - height : w.bar.barH
    Column {
      id: col
      anchors.horizontalCenter: parent.horizontalCenter
      y: 10
      spacing: Math.round(6 * Theme.geo)
      Row {
        id: dots
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.round(6 * Theme.geo)
        Repeater {
          model: w.wss.length
          Rectangle {
            required property int index
            readonly property bool on: !!w.wss[index] && w.wss[index].active
            anchors.verticalCenter: parent.verticalCenter
            width: on ? Math.round(20 * Theme.geo) : Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo)
            Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
            color: on ? Theme.text : "transparent"
            border.width: on ? 0 : 1; border.color: Qt.rgba(Theme.dim.r, Theme.dim.g, Theme.dim.b, 0.8)
          }
        }
      }
      UiNum { anchors.horizontalCenter: parent.horizontalCenter; text: w.cur ? String(w.cur.idx) : ""; size: Math.round(20 * Theme.scale) }
    }
  }
}

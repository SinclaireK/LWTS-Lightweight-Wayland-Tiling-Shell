// Mixer as a drawer (like "Sounds by group" / "Hidden and off"): closed by default, the header shows how many apps play sound.
// Opened, each playing app gets a volume track (click / drag / wheel), a % readout and MUTE. Streams come from the page (win.audioStreams).
import QtQuick
import Quickshell.Services.Pipewire
import qs.core
import qs.services
import qs.widgets

Item {
  id: v
  property var streams: []
  property bool open: false
  property real room: 1e6                     // Settings: the drawer body never grows past the window (UiDrawer.maxBody)
  readonly property real sc: Theme.scale
  readonly property real maxV: Audio.maxVolume
  implicitHeight: box.height
  PwObjectTracker { objects: box.live ? v.streams : [] }   // tracked while open or still folding
  function appName(n) { return (n.properties && n.properties["application.name"]) || n.description || n.name || "App" }

  // ---- keys (keyboard = mouse): cursor -1 = the header (Enter / Space folds), 0.. = apps (Left / Right = -/+5 %, M or Enter = mute)
  activeFocusOnTab: true
  property int cur: -1
  onOpenChanged: if (!open) cur = -1
  function vol(n) { return n && n.audio ? n.audio.volume : 0 }
  function setVol(n, x) { if (n && n.audio) n.audio.volume = Math.max(0, Math.min(v.maxV, x)) }
  Keys.onUpPressed: e => { if (v.cur > -1) v.cur--; else e.accepted = false }
  Keys.onDownPressed: e => { if (v.open && v.cur < v.streams.length - 1) v.cur++; else e.accepted = false }
  Keys.onPressed: e => {
    const n = v.cur >= 0 ? v.streams[v.cur] : null;
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (n) { if (n.audio) n.audio.muted = !n.audio.muted } else v.open = !v.open }
    else if (n && e.key === Qt.Key_M) { if (n.audio) n.audio.muted = !n.audio.muted }
    else if (n && e.key === Qt.Key_Left) v.setVol(n, v.vol(n) - 0.05)
    else if (n && e.key === Qt.Key_Right) v.setVol(n, v.vol(n) + 0.05)
    else return;
    e.accepted = true;
  }

  UiDrawer {
    id: box
    maxBody: v.room
    width: parent.width
    title: "Apps playing sound"; value: String(v.streams.length)
    open: v.open
    focused: v.activeFocus && v.cur === -1
    onAct: { v.open = !v.open; v.cur = -1; v.forceActiveFocus() }
    Text { visible: v.streams.length === 0; height: Math.round(34 * v.sc); verticalAlignment: Text.AlignVCenter
           text: "No apps playing audio"; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody }
    Repeater {
      model: box.live ? v.streams : []
      Item {
        id: appRow
        required property var modelData
        required property int index
        width: box.body.width; height: Math.round(54 * v.sc)   // same row height as the device rows
        readonly property real vol: modelData.audio ? modelData.audio.volume : 0
        readonly property bool muted: !!(modelData.audio && modelData.audio.muted)
        Rectangle { anchors { fill: parent; leftMargin: -Math.round(6 * v.sc); rightMargin: -Math.round(6 * v.sc) } radius: Theme.radiusInner   // key cursor
                    color: v.cur === appRow.index && v.activeFocus ? Theme.fillHover : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } } }
        UiDotLine { visible: appRow.index > 0; width: parent.width; strength: 0.4 }   // dotted rule between apps
        Text { anchors { left: parent.left; top: parent.top; topMargin: Math.round(6 * v.sc) } text: v.appName(appRow.modelData); elide: Text.ElideRight
               width: parent.width; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody }
        Row {
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Math.round(6 * v.sc) }
          spacing: Math.round(10 * v.sc)
          UiButton {   // MUTE: same LED button as the device rows
            id: mt; anchors.verticalCenter: parent.verticalCenter; width: Math.round(84 * v.sc)
            text: appRow.muted ? "Muted" : "Mute"; led: appRow.muted ? 1 : 0
            onClicked: if (appRow.modelData.audio) appRow.modelData.audio.muted = !appRow.modelData.audio.muted
          }
          Item {
            width: parent.width - mt.width - pct.width - 2 * parent.spacing; height: Math.round(16 * v.sc)
            anchors.verticalCenter: parent.verticalCenter
            DotMeter {
              anchors.verticalCenter: parent.verticalCenter
              fit: parent.width; dotSize: Math.round(5 * v.sc); gap: Math.round(3 * v.sc)
              value: appRow.vol / v.maxV; litColor: Theme.text
              hot: v.maxV > 1 ? 1 / v.maxV + 0.001 : 2; hotColor: Theme.red
              wave: !tma.pressed
            }
            MouseArea {
              id: tma
              anchors.fill: parent; cursorShape: Qt.PointingHandCursor
              function setTo(x) { if (appRow.modelData.audio) appRow.modelData.audio.volume = Math.max(0, Math.min(v.maxV, x / width * v.maxV)) }
              onPressed: m => setTo(m.x)
              onPositionChanged: m => { if (pressed) setTo(m.x) }
              onWheel: w => { if (appRow.modelData.audio) appRow.modelData.audio.volume = Math.max(0, Math.min(v.maxV, appRow.vol + (w.angleDelta.y > 0 ? 0.05 : -0.05))) }
            }
          }
          Text { id: pct; anchors.verticalCenter: parent.verticalCenter; width: Math.round(44 * v.sc); horizontalAlignment: Text.AlignRight
                 text: Audio.pct(appRow.vol) + "%"; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody }
        }
      }
    }
  }
}

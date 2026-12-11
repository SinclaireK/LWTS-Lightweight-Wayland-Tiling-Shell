// Screen Saver (Nothing look): idle screen shown before lock (clock | wallpaper | black).
// Driven by Lock.saverActive (IdleManager or `qs -c lwts ipc call screensaver start|toggle`).
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root
  readonly property string mainName: ((Quickshell.screens.find(s => s.name === Prefs.get("primary_monitor", "")) || Quickshell.screens.find(s => s.name === "DP-2" || s.name === "eDP-1") || Quickshell.screens[0]) || ({ name: "" })).name
  property bool armed: false
  Connections {
    target: Lock
    function onSaverActiveChanged() {
      if (Lock.saverActive) { root.armed = false; armTimer.restart() }
      else { armTimer.stop(); root.armed = false; Lock.saverPreview = false }
    }
  }
  Timer { id: armTimer; interval: 600; onTriggered: root.armed = true }

  function wake() {
    if (!Lock.saverActive || !root.armed) return;
    const wasPreview = Lock.saverPreview;
    Lock.saverActive = false;
    Lock.saverPreview = false;
    if (!wasPreview && Prefs.get("screensaver_lock", false) === true) Lock.lock(true);
  }

  Variants {
    model: Lock.saverActive && !Lock.locked && !Lock.want ? Quickshell.screens : []
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      readonly property bool main: !!screen && screen.name === root.mainName
      readonly property string style: Prefs.get("screensaver_style", "clock")
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "lwts-saver"
      WlrLayershell.keyboardFocus: main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }
      color: Theme.surface

      property real dx: 0
      property real dy: 0
      property point lastPt: Qt.point(-1, -1)
      SystemClock { id: clock; precision: SystemClock.Minutes }
      Timer {
        interval: 30000; repeat: true; running: win.main && win.style !== "black"
        onTriggered: {
          win.dx = Math.round((Math.random() - 0.5) * 90);
          win.dy = Math.round((Math.random() - 0.5) * 60);
        }
      }
      Behavior on dx { NumberAnimation { duration: Motion.slow; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on dy { NumberAnimation { duration: Motion.slow; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }

      Image {
        visible: win.main && win.style === "wallpaper" && !Wallpaper.isVideo && Wallpaper.source !== ""
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        opacity: 0.32
        asynchronous: true
        source: Wallpaper.source ? "file://" + Wallpaper.source + (Wallpaper.rev ? "?r=" + Wallpaper.rev : "") : ""
      }

      Column {
        visible: win.main && win.style !== "black"
        anchors.centerIn: parent
        transform: Translate { x: win.dx; y: win.dy }
        spacing: Math.round(14 * Theme.geo)
        UiNum {
          id: tm
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatTime(clock.date, Prefs.get("lock_hour12", false) === true ? "h:mm" : "hh:mm")
          size: Math.round(180 * Theme.scale)
          color: Theme.text
        }
        UiDotLine { width: tm.width; color: Theme.text; strength: 0.35; anchors.horizontalCenter: parent.horizontalCenter }
        Item {
          width: tm.width; height: dt.height; anchors.horizontalCenter: parent.horizontalCenter
          UiCaption { id: dt; anchors.left: parent.left; text: Qt.formatDate(clock.date, "dddd"); color: Theme.text; font.pixelSize: Theme.tTitle3 }
          UiCaption { anchors.right: parent.right; text: Qt.formatDate(clock.date, "d MMMM"); color: Theme.dim; font.pixelSize: Theme.tTitle3 }
        }
      }

      Item {
        focus: win.main
        Keys.onPressed: e => { root.wake(); e.accepted = true }
      }
      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        onPressed: root.wake()
        onPositionChanged: m => {
          if (!root.armed) { win.lastPt = Qt.point(m.x, m.y); return }
          if (win.lastPt.x < 0) { win.lastPt = Qt.point(m.x, m.y); return }
          if (Math.abs(m.x - win.lastPt.x) + Math.abs(m.y - win.lastPt.y) > 16) root.wake();
        }
      }
    }
  }
}

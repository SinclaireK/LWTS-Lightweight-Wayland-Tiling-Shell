// "Roman clip that shi" saved-clip popup (user 2026-12-01: like NVIDIA's in-game pop, NOT a notification).
// A small glass plate in the top-right corner for ~1.6 s: no input, no keyboard, no focus. Where: Settings -> Roman clip that shi ->
// Clips -> Popup when saved (`clip_popup`: game = the focused screen, second = another screen, off).
// Over a fullscreen game the plate makes niri composite instead of scanning the game out; async (tearing) flips go on, only the
// in / out frames are vsync (read from niri-lwts + smithay code, not measured). Hiding it from the recording = planned niri-lwts
// layer-rule on the namespace "lwts-clippop" (D145).
// Test: `qs -c lwts ipc call clips popup "TRIPLE KILL" "30 S · DOTA 2"`
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root
  property string title: ""
  property string detail: ""
  property string detail2: ""
  signal popped()
  property string target: ""   // monitor name, taken at each pop
  property bool shown: false

  function pop(t, d, d2) {
    const where = String(Prefs.get("clip_popup", "game"));
    if (where === "off") return;
    const focused = Compositor.focusedOutput || (Quickshell.screens[0] ? Quickshell.screens[0].name : "");
    const other = Quickshell.screens.map(s => s.name).find(n => n !== focused) || focused;
    target = where === "second" ? other : focused;
    title = String(t || "CLIP SAVED").toUpperCase();
    detail = String(d || "").toUpperCase();
    detail2 = String(d2 || "").toUpperCase();
    shown = true; hideT.restart(); popped();
  }
  Timer { id: hideT; interval: 2200; onTriggered: root.shown = false }

  IpcHandler {
    target: "clips"
    function popup(title: string, detail: string): void { root.pop(title, detail) }
    function card(title: string, detail: string, detail2: string): void { root.pop(title, detail, detail2) }   // test the 3-line card
    function save(): void { Clips.save("Clip") }          // Alt+F10 (niri binds.kdl)
    function saveAs(reason: string): void { Clips.save(reason) }   // auto clips: "Triple kill"...
    function toggle(): void { Clips.toggle() }            // Alt+Shift+F10
    function status(): string { return (Clips.running ? "recording " + Clips.monitor : Clips.enabled ? "armed (no game)" : "off")
                                       + " | dota feed: " + (Clips.gsiAt ? Math.round((Date.now() - Clips.gsiAt) / 1000) + " s ago, " + Clips.gsiWhat : "none") }
  }
  Connections {
    target: Clips
    // card (user 2026-12-01): what / who or how / length + where it went
    function onSaved(path, reason) {
      root.pop(Clips.lastManual ? "Clip saved" : reason, Clips.lastWho || (Clips.lastManual ? "Alt+F10" : (Clips.gameName || "Desktop")),
               Clips.lastLen + " s · saved to " + (Clips.gameName || "Desktop"))
    }
    function onToggled(on) { root.pop(on ? "INSTANT REPLAY ON" : "INSTANT REPLAY OFF", on ? "ALT+F10 SAVES A CLIP" : "") }
  }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      readonly property bool on: root.shown && root.target === modelData.name
      property real k: on ? 1 : 0
      Behavior on k { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      visible: on || k > 0

      anchors { top: true; right: true }
      margins { top: Prefs.barHeight + 16; right: Math.round(16 * Theme.geo) }   // below the bar line (in a fullscreen game the bar is hidden anyway)
      exclusionMode: ExclusionMode.Ignore
      implicitWidth: Math.round(300 * Theme.geo)   // fixed: a resized layer surface flickers; the plate inside sits at the right edge
      implicitHeight: Math.round(104 * Theme.geo)
      color: "transparent"
      mask: Region {}   // clicks pass through
      WlrLayershell.namespace: "lwts-clippop"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      BackgroundEffect.blurRegion: Prefs.blurOn ? blurRgn : null
      // explicit rect, not `item:` (a plate that starts at opacity 0 got no blur, see Osd.qml)
      Region { id: blurRgn; x: Math.round(plate.x); y: Math.round(plate.y); width: Math.max(1, Math.round(plate.width)); height: Math.max(1, Math.round(plate.height)); radius: Theme.radius }

      Rectangle {
        id: plate
        anchors { right: parent.right; top: parent.top }
        width: Math.round(264 * Theme.geo); height: Math.round(col.implicitHeight + Math.round(30 * Theme.geo))   // fixed width: no jump between pops
        radius: Theme.radius
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opPopup)
        border.width: 1; border.color: Theme.glassLine   // glass plate frame (Theme.glassLine)
        opacity: win.k
        transform: Translate { x: Math.round((1 - win.k) * 12) }   // slides in a little from the screen edge

        Rectangle {   // red LED = recorded (Nothing)
          id: led
          width: Math.round(7 * Theme.geo); height: Math.round(7 * Theme.geo); radius: 3.5; color: Theme.red
          anchors { left: parent.left; leftMargin: Math.round(14 * Theme.geo); top: parent.top; topMargin: 10 + Math.round((titleT.implicitHeight - Math.round(7 * Theme.geo)) / 2) }
        }
        Column {
          id: col
          anchors { left: led.right; leftMargin: Math.round(9 * Theme.geo); top: parent.top; topMargin: Math.round(10 * Theme.geo) }
          spacing: Math.round(3 * Theme.geo)
          Text { id: titleT; text: root.title; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tTitle3; width: Math.round(220 * Theme.geo); elide: Text.ElideRight }
          Text { visible: root.detail !== ""; text: root.detail; color: Theme.text; opacity: 0.8; font.family: Theme.label; font.pixelSize: Theme.tSecond; width: Math.round(220 * Theme.geo); elide: Text.ElideRight }
          Text { visible: root.detail2 !== ""; text: root.detail2; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tCaption; width: Math.round(220 * Theme.geo); elide: Text.ElideRight }
        }
        // time left: a thin red line that runs out while the card is up
        Rectangle {
          anchors { left: parent.left; leftMargin: Math.round(14 * Theme.geo); bottom: parent.bottom; bottomMargin: Math.round(8 * Theme.geo) }
          width: Math.round(236 * Theme.geo); height: 1; color: Theme.glassLine
          Rectangle {
            id: bar
            property real v: 0
            height: 1; color: Theme.red
            width: Math.round(parent.width * v)
            NumberAnimation { id: lifeAnim; target: bar; property: "v"; from: 1; to: 0; duration: hideT.interval }
            Connections { target: root; function onPopped() { lifeAnim.restart() } }
          }
        }
      }
    }
  }
}

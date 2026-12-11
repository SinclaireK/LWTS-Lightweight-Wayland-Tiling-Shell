// The display mode picker (Super+P, XF86Display = Fn+F7 on laptops, the Screen Mirroring tile): four plates in the middle of the
// focused monitor. ←/→ or Tab choose, Enter applies, Esc / click outside closes; pressing the hotkey again moves to the next mode.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root
  property int sel: 0
  // five equal plates, Extend first (user 2026-11-29): id, two caption lines, which of the two screens are on, numbers shown
  readonly property var slots: ["extend", "duplicate", "duplicate-native", "main", "second"]
  readonly property var plates: [["extend", "EXTEND", "", [true, true], ["1", "2"]],
                                 ["duplicate", "MIRROR", "BEST FIT", [true, true], ["1", "1"]], ["duplicate-native", "MIRROR", "NATIVE", [true, true], ["1", "1"]],
                                 ["main", "MAIN", "ONLY", [true, false], ["1", ""]], ["second", "SECOND", "ONLY", [false, true], ["", "2"]]]   // Extend first, the "only" ones last (user)
  function slotOf(m) { return Math.max(0, slots.indexOf(m)) }
  function open() { if (!Screens.hasSecond) { Quickshell.execDetached(["notify-send", "-a", "LWTS", "One display", "Connect a second display to switch modes."]); return }
                    sel = slotOf(Screens.mode); Screens.picker = true }
  function step(d) { sel = (sel + d + slots.length) % slots.length }
  function apply() { const m = slots[sel]; Screens.picker = false; Screens.set(m) }
  Connections { target: Screens; function onPickerChanged() { if (Screens.picker) root.sel = root.slotOf(Screens.mode) } }
  IpcHandler {
    target: "screens"
    function picker(): void { if (Screens.picker) root.step(1); else root.open() }   // the hotkey again = next plate (Windows Win+P)
    function set(mode: string): void { Screens.set(mode) }
    function next(): void { Screens.next() }
    function mode(): string { return Screens.mode }
    function close(): void { Screens.picker = false }
  }

  Variants {
    model: Screens.picker ? Quickshell.screens.filter(s => s.name === Compositor.focusedOutput).concat(Quickshell.screens).slice(0, 1) : []
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "lwts-osd"
      BackgroundEffect.blurRegion: Prefs.blurOn ? blurRgn : null
      // explicit rect: `item:` on a plate that starts at opacity 0 gave no blur at all (Region drops it, same bug as Osd.qml 2026-12-01)
      Region { id: blurRgn; x: Math.round(plate.x); y: Math.round(plate.y); width: Math.max(1, Math.round(plate.width)); height: Math.max(1, Math.round(plate.height)); radius: Theme.radius }
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }
      color: Qt.rgba(0, 0, 0, 0.25)
      MouseArea { anchors.fill: parent; onClicked: Screens.picker = false }

      Rectangle {
        id: plate
        width: row.implicitWidth + Math.round(32 * Theme.geo); height: col.implicitHeight + Math.round(32 * Theme.geo)
        anchors.centerIn: parent
        radius: Theme.radius
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.max(Theme.opacityL0, 0.92))
        border.width: 1; border.color: Theme.glassLine   // glass plate: frame as opaque as the fill (Theme.glassLine)
        opacity: 0; scale: 0.97
        Component.onCompleted: { opacity = 1; scale = 1 }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
        MouseArea { anchors.fill: parent }
        focus: true
        Keys.onPressed: e => {
          if (e.key === Qt.Key_Escape) Screens.picker = false;
          else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) root.step(1);
          else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) root.step(-1);
          else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.apply();
          else return;
          e.accepted = true;
        }
        ColumnLayout {
          id: col
          anchors.centerIn: parent
          spacing: Math.round(12 * Theme.geo)
          Text { text: "DISPLAY MODE"; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
          Row {
            id: row
            spacing: Math.round(10 * Theme.geo)
            Repeater {
              model: root.plates
              Rectangle {
                id: tile
                required property var modelData
                required property int index
                readonly property bool cur: Screens.mode === modelData[0]
                readonly property bool hot: root.sel === index
                width: Math.round(116 * Theme.geo); height: Math.round(108 * Theme.geo); radius: Theme.radiusCard
                color: tMa.pressed ? Theme.edge : tMa.containsMouse ? Theme.fill : "transparent"
                border.width: 1; border.color: hot ? Theme.text : Theme.edge
                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }   // the key cursor fades from plate to plate
                Rectangle { visible: tile.cur; width: Math.round(5 * Theme.geo); height: Math.round(5 * Theme.geo); radius: 2.5; color: Theme.red; anchors { right: parent.right; top: parent.top; margins: Math.round(8 * Theme.geo) } }   // red dot = current mode
                // the two screens as outlines: on = text colour with its number, off = dim
                Row {
                  anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(20 * Theme.geo) }
                  spacing: Math.round(6 * Theme.geo)
                  Repeater {
                    model: 2
                    Rectangle {
                      required property int index
                      readonly property bool lit: tile.modelData[3][index]
                      width: Math.round(30 * Theme.geo); height: Math.round(20 * Theme.geo); radius: 2; color: "transparent"
                      border.width: 1; border.color: lit ? (tile.hot || tile.cur ? Theme.text : Theme.dim) : Theme.edge
                      Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                      Text { anchors.centerIn: parent; text: tile.modelData[4][index]; color: tile.hot || tile.cur ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tCaption }
                    }
                  }
                }
                Column {
                  anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(14 * Theme.geo) }
                  spacing: 2
                  Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData[1]; color: tile.hot || tile.cur ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody
                         Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } } }
                  Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData[2] || " "; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
                }
                MouseArea { id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: root.sel = tile.index; onClicked: { root.sel = tile.index; root.apply() } }
              }
            }
          }
        }
      }
    }
  }
}

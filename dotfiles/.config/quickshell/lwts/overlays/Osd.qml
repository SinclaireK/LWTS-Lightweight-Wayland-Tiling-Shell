// OSD like Plasma 6: a plate at the bottom centre of the focused monitor - glass, it sits over
// the content. Same content as the drop (widgets/OsdContent.qml), state in services/OsdState.qml.
// Fades and rises a little in, clicks pass through. Stays in while a bar drop is out (it shows the value already).
// One window per screen: a layer surface does not move cleanly when `screen` changes. Hidden = no surface.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root
  required property var bar
  property string target: ""   // monitor name, taken at each change so the plate does not jump while it is out
  readonly property bool want: OsdState.shown && !bar.dropItem
  Connections { target: OsdState; function onPopped() { root.target = Compositor.focusedOutput !== "" ? Compositor.focusedOutput : root.bar.screen.name } }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: osd
      required property var modelData
      screen: modelData
      readonly property bool on: root.want && root.target === modelData.name
      property real k: on ? 1 : 0   // 0 hidden .. 1 out
      Behavior on k { NumberAnimation { duration: OsdState.kind === "caps" || OsdState.kind === "layout" ? Motion.fast / 2 : Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }   // key OSDs appear at once (lag feel)
      visible: on || k > 0

      anchors.bottom: true
      margins.bottom: Math.round(modelData.height * 0.08)
      exclusionMode: ExclusionMode.Ignore
      implicitWidth: Math.round(360 * Theme.geo)   // fixed: resizing a layer surface flickers, the plate inside follows the content
      implicitHeight: Prefs.barHeight + Math.round(8 * Theme.geo)
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "lwts-osd"
      BackgroundEffect.blurRegion: Prefs.blurOn ? blurRgn : null   // glass only behind the plate
      // explicit rect, not `item:`: with item the region did not follow the plate (no blur behind the OSD, sharp text showed through, user 2026-12-01)
      Region { id: blurRgn; x: Math.round(blurPlate.x); y: Math.round(blurPlate.y); width: Math.max(1, Math.round(blurPlate.width)); height: Math.max(1, Math.round(blurPlate.height)); radius: Theme.radius }
      WlrLayershell.layer: WlrLayer.Overlay

      Rectangle {   // the size and fill of a drop: one look for one role
        id: blurPlate
        anchors.horizontalCenter: parent.horizontalCenter
        // one height for every OSD, the bar's own (user 2026-11-26: thinner than before, but the 18 px workspace pill was too thin)
        // layout / Caps Lock: one fixed width, set at once (a plate that resized with every EN -> RU felt like input lag; user 2026-11-26)
        readonly property bool fixedW: OsdState.kind === "layout" || OsdState.kind === "caps"
        width: Math.round(fixedW ? content.keyW + 24 : content.implicitWidth + (OsdState.kind === "workspace" ? 20 : 24)); height: Prefs.barHeight   // whole px: see Droplet (blur line on a fractional edge)   // workspace dots: side padding = top / bottom (10)
        anchors.verticalCenter: parent.verticalCenter
        Behavior on width { enabled: !blurPlate.fixedW && osd.k >= 1; NumberAnimation { duration: Motion.dropOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
        opacity: osd.k
        transform: Translate { y: (1 - osd.k) * 8 }
        radius: Theme.radius
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opacityL0)
        border.width: 1; border.color: Theme.glassLine   // glass plate: frame as opaque as the fill (Theme.glassLine)
        OsdContent { id: content; anchors.centerIn: parent }
      }
    }
  }
}

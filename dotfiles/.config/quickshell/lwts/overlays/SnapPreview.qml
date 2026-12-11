// Snap layouts drawer + preview. DRAWER: dragging a floating window to the top edge opens a drawer of layouts that slides out
// of the bar (SnapDrawerChanged {output, rect, cells, hovered}); the compositor hit-tests the pointer against the cells and
// snaps on release, this only draws. PREVIEW: while a floating window is dragged to a screen edge the compositor (LWTS niri fork) sends SnapPreviewChanged
// {output, zone, rect}; this draws the frame where the window will land (rect = logical px on that output). Click-through,
// above the windows; the frame slides between zones like the Windows one. Compositor applies the snap on release.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

Variants {
  model: Quickshell.screens
  PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    readonly property var pv: Compositor.snapPreview && Compositor.snapPreview.output === modelData.name ? Compositor.snapPreview : null
    // keep the last rect while fading out, so the frame does not collapse to nothing
    property var last: [0, 0, 0, 0]
    onPvChanged: if (pv) last = pv.rect
    visible: pv !== null || frame.opacity > 0.01 || dr !== null || panel.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lwts-snap-preview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}

    // ---- layouts drawer: clipped at the bar's bottom edge, so it looks pulled out of the bar
    // top bar: the drawer is a drop of the bar (popups/SnapDrop.qml); this panel is only for a bottom bar
    readonly property var dr: Prefs.barPosition === "bottom" && Compositor.snapDrawer && Compositor.snapDrawer.output === modelData.name ? Compositor.snapDrawer : null
    property var drLast: null
    onDrChanged: if (dr) drLast = dr
    readonly property var drShow: dr || drLast
    Item {
      id: clipBox
      readonly property real barBottom: win.drShow ? win.drShow.rect[1] : 0   // the bar's bottom edge = the top of the working area = where the compositor puts the drawer
      x: 0; y: barBottom; width: parent.width; height: parent.height - barBottom
      clip: true
      visible: win.dr !== null || panel.opacity > 0.01
      Rectangle {
        id: panel
        readonly property var r: win.drShow ? win.drShow.rect : [0, 0, 0, 0]
        readonly property real corner: Theme.radius          // the panel reaches up by its corner radius: the clip hides the top corners, so it joins the bar square
        x: r[0]; width: r[2]; height: r[3] + corner
        y: win.dr ? -corner : -height - 4   // slides out of / back into the bar (box coordinates)
        opacity: win.dr ? 1 : 0
        radius: corner
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opBar)   // = the bar plate
        border.width: 1; border.color: Theme.line
        Behavior on y { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
        Behavior on opacity { NumberAnimation { duration: Motion.duration } }
        Repeater {
          model: win.drShow ? win.drShow.cells : []
          Rectangle {
            required property var modelData
            readonly property bool on: win.drShow && win.drShow.hovered === modelData.zone
            x: modelData.rect[0] - panel.r[0]; y: modelData.rect[1] - panel.r[1] + panel.corner   // cell rects are in output space; the panel sits at rect[1]
            width: modelData.rect[2]; height: modelData.rect[3]
            radius: Math.round(4 * Theme.geo)
            color: on ? Theme.ring : Theme.fill
            border.width: 1; border.color: on ? Theme.text : Theme.line
            Behavior on color { ColorAnimation { duration: Motion.duration } }
          }
        }
      }
    }

    Rectangle {
      id: frame
      x: win.last[0]; y: win.last[1]; width: win.last[2]; height: win.last[3]
      radius: Theme.radiusCard
      color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
      border.width: 2; border.color: Theme.ring
      opacity: win.pv ? 1 : 0
      Behavior on x { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on y { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on width { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on height { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      Behavior on opacity { NumberAnimation { duration: Motion.duration } }
    }
  }
}

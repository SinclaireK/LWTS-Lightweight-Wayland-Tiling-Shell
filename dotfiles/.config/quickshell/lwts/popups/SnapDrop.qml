// Snap layouts drawer, part of the bar (user 2026-12-04): while a floating window is dragged onto the bar (LWTS niri fork:
// Compositor.snapDrawer from SnapDrawerChanged) a drop flows out of the bar's centre like the other drops (Droplet: fillets into
// the bar, frame notch, blur) and shows the layouts. The compositor decides the cells and hit-tests the pointer (the drag keeps
// the pointer grab), so this only draws; the drop takes no input (not in the bar's input mask).
// It uses the bar's wsDrop slot (the workspace OSD popups/WsDrop.qml is not instantiated any more): the slot opens the frame notch
// and the blur region. Top bar only: with a bottom bar overlays/SnapPreview.qml draws a plain panel instead.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: s
  required property var bar
  anchors.fill: parent
  readonly property bool atBottom: Prefs.barPosition === "bottom"
  readonly property string out: bar.screen ? bar.screen.name : ""
  readonly property var dr: !atBottom && Compositor.snapDrawer && Compositor.snapDrawer.output === out ? Compositor.snapDrawer : null
  property var last: null          // kept while the drop flows back in
  onDrChanged: if (dr) last = dr
  readonly property bool want: dr !== null
  onWantChanged: { if (want) drop.open(); else drop.close() }
  Component.onCompleted: bar.wsDrop = drop

  Droplet {
    id: drop
    flip: s.atBottom
    growWidth: false             // full width at once, only the height flows out of the bar
    fullWidth: s.last ? s.last.rect[2] : 100
    fullHeight: s.last ? s.last.rect[3] : 40
    anchorX: -1                  // the bar's centre = the output's centre, where the compositor centres the cells
    y: s.atBottom ? s.height - s.bar.barH - height : s.bar.barH
    Repeater {
      model: s.last ? s.last.cells : []
      Rectangle {
        required property var modelData
        readonly property bool on: s.last && s.last.hovered === modelData.zone
        // cell rects are in output pixels; the content starts at the panel's top-left
        x: modelData.rect[0] - s.last.rect[0]; y: modelData.rect[1] - s.last.rect[1]
        width: modelData.rect[2]; height: modelData.rect[3]
        radius: Math.round(4 * Theme.geo)
        color: on ? Theme.ring : Theme.fill
        border.width: 1; border.color: on ? Theme.text : Theme.line
        Behavior on color { ColorAnimation { duration: Motion.fast } }
      }
    }
  }
}

// Icon-only button (spec 3, .ui-icon-btn): 28 square, surface1 + overlay0 border, subtext1 icon; hover surface2 / overlay1; `on` = inverted (text on base).
// `icon`, `on`, `big` (40 px, inverted: THE main action of a view, e.g. play), `size` (28 default), `flat` (no plate at rest: bar / row icons), `focusedChip`.
import QtQuick
import qs.core

MouseArea {
  id: ib
  property string icon
  property bool on: false
  property bool big: false
  property bool flat: false
  property bool focusedChip: false
  property int size: big ? Theme.hMd + Theme.sp12 : Theme.hMd
  readonly property bool inv: big || on
  readonly property bool hot: containsMouse || focusedChip
  implicitWidth: size; implicitHeight: size
  cursorShape: Qt.PointingHandCursor; hoverEnabled: true
  opacity: enabled ? (inv && hot ? Theme.opPressed : 1) : Theme.opDisabled
  scale: pressed ? 0.96 : 1
  Behavior on scale { NumberAnimation { duration: Motion.instant } }
  Rectangle { anchors.fill: parent; radius: Theme.radiusInner
              color: ib.inv ? Theme.text : ib.pressed ? Theme.surface2 : ib.hot ? (ib.flat ? Theme.surface1 : Theme.surface2) : ib.flat ? "transparent" : Theme.surface1
              border.width: ib.flat && !ib.inv ? 0 : Theme.borderW
              border.color: ib.inv ? Theme.text : ib.hot ? Theme.overlay1 : Theme.overlay0
              Behavior on color { ColorAnimation { duration: Motion.fast } } }
  Icon { anchors.centerIn: parent; name: ib.icon; fill: ib.inv
         color: ib.inv ? Theme.base : ib.hot ? Theme.text : Theme.subtext1
         font.pixelSize: ib.big ? Theme.tTitle2 : Theme.iconMd }
  UiRing { shown: ib.focusedChip; r: Theme.radiusInner }
}

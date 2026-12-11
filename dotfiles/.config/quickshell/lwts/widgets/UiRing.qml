// Focus ring (spec 3): 2 px accent outline, offset 2 px from the control. Put it as the LAST child of the control: `UiRing { shown: c.focusedChip; r: radius }`.
// `inset`: drawn inside the control's edge (rows in a clipped card / popup, where an outer ring would be cut off).
import QtQuick
import qs.core

Rectangle {
  property bool shown: false
  property real r: 0          // radius of the control the ring surrounds
  property bool inset: false
  anchors.fill: parent
  anchors.margins: inset ? 0 : -(Theme.ringOffset + Theme.ringW)
  radius: inset ? r : r > 0 ? r + Theme.ringOffset + Theme.ringW : 0
  color: "transparent"
  border.width: Theme.ringW; border.color: Theme.ring
  visible: shown
  z: 10
}

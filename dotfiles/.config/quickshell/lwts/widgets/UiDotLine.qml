// A separator: solid hairline (1 px). The name stays from the dotted era (47 callers). Default colour overlay0 (spec: dividers).
// `color` at `strength` opacity. Set `width` at the call site.
import QtQuick
import qs.core

Item {
  property color color: Theme.overlay0
  property real strength: 1
  height: Theme.borderW
  Rectangle { anchors.fill: parent; color: parent.color; opacity: parent.strength }
}

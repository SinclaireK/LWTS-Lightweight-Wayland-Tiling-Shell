// Tooltip plate (spec 3, .ui-tooltip): mantle at the tooltip opacity, overlay1 border, control radius, text 12. Put it inside the popup / overlay window that shows it.
import QtQuick
import qs.core

Rectangle {
  property string text: ""
  implicitWidth: t.implicitWidth + Theme.sp10 * 2; implicitHeight: t.implicitHeight + Theme.sp4 * 2
  radius: Theme.radiusInner
  color: Qt.rgba(Theme.mantle.r, Theme.mantle.g, Theme.mantle.b, Theme.opTooltip)
  border.width: Theme.borderW; border.color: Theme.overlay1
  Text { id: t; anchors.centerIn: parent; text: parent.text; color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
}

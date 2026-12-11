// Sidebar / rail item (spec 3, .ui-sidebar-item): height 28, icon + label (Inter 13, 340), hover surface0, active = surface1 + a 6 px accent dot at the left.
// `label`, `glyph`, `on`, `link` (trailing arrow: opens another place), `compact` (icon only), `clicked`.
import QtQuick
import QtQuick.Layouts
import qs.core

MouseArea {
  id: ni
  property string label
  property string glyph
  property bool on: false
  property bool link: false
  property bool compact: false   // icon only (a narrow rail)
  property bool focusedChip: false
  Layout.fillWidth: true; implicitHeight: Theme.hMd; cursorShape: Qt.PointingHandCursor; hoverEnabled: true
  Rectangle { anchors.fill: parent; radius: Theme.radiusInner
              color: ni.pressed || ni.on ? Theme.surface1 : ni.containsMouse ? Theme.surface0 : "transparent"
              Behavior on color { ColorAnimation { duration: Motion.fast } } }
  Row {
    anchors.left: ni.compact ? undefined : parent.left; anchors.leftMargin: Theme.sp10; anchors.horizontalCenter: ni.compact ? parent.horizontalCenter : undefined; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp8
    Rectangle { visible: !ni.compact; anchors.verticalCenter: parent.verticalCenter; width: Theme.dotSm; height: width; radius: width / 2; color: ni.on ? Theme.mark : "transparent" }
    Icon { anchors.verticalCenter: parent.verticalCenter; name: ni.glyph; fill: ni.on; color: ni.on || ni.containsMouse ? Theme.text : Theme.subtext1; font.pixelSize: Theme.tTitle3 }
    Text { visible: !ni.compact; anchors.verticalCenter: parent.verticalCenter; text: ni.label; elide: Text.ElideRight
           width: Math.min(implicitWidth, ni.width - Theme.sp10 * 2 - Theme.dotSm - Theme.sp8 * 2 - Theme.tTitle3 - (ni.link ? Theme.tBody + Theme.sp10 : 0)); color: ni.on || ni.containsMouse ? Theme.text : Theme.subtext1
           font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
  }
  Icon { visible: ni.link; anchors.right: parent.right; anchors.rightMargin: Theme.sp10; anchors.verticalCenter: parent.verticalCenter; name: "arrow-up-right"; color: Theme.subtext0; font.pixelSize: Theme.tBody }
  UiRing { shown: ni.focusedChip; r: Theme.radiusInner; inset: true }
}

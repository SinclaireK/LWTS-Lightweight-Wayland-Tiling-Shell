// THE list row (spec 3, .ui-row): title (Inter 13, 340) + optional subtitle (12, subtext1, gap 4), leading icon / dot, trailing text / controls.
// Default = settings row: min height 52, padding 12 v / 16 h, hover + pressed + selected = surface1, focus = inset accent ring.
// `dense` = menu / list row of a popup: height 28 (40 with a subtitle), padding 8. ListRow and UiMacRow are thin wrappers over this.
//   leading : `icon` (Phosphor) | `iconSource` (app image) | `leadDot` (6 px dot: accent when `active`, overlay1 off)   `active` also puts an accent dot on the icon corner
//   trailing: `meter` (0..1, 4 pips), `trail` (text; `trailMono` = mono caption), `checked` (accent dot), then any children (default property `trailing`: switch, slider, dropdown)
//   `danger` / `armed` = title in error colour ("?" added when armed), `divider` = hairline above the row (inside a UiCard), `selected` = surface1 fill, `focused` = key cursor.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.core

MouseArea {
  id: r
  property string icon: ""
  property string iconSource: ""
  property string title: ""
  property string sub: ""
  property string trail: ""
  property bool trailMono: false
  property bool dense: false
  property bool leadDot: false
  property bool active: false
  property bool checked: false
  property bool selected: false
  property real meter: -1
  property bool danger: false
  property bool armed: false
  property bool focused: false
  property bool divider: false
  default property alias trailing: holder.data
  signal act()
  signal alt()
  readonly property int padV: dense ? Theme.sp4 : Theme.padRowV
  readonly property int padH: dense ? Theme.sp8 : Theme.padRowH
  implicitHeight: Math.max(dense ? (sub !== "" ? Theme.hRow - Theme.sp12 : Theme.hMd) : Theme.hRow, body.implicitHeight + padV * 2)
  implicitWidth: Theme.wField
  opacity: enabled ? 1 : Theme.opDisabled
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: m => m.button === Qt.RightButton ? alt() : act()

  Rectangle {
    anchors.fill: parent; radius: Theme.radiusInner
    color: r.pressed || r.selected || r.focused || r.containsMouse ? Theme.surface1 : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.fast } }
  }
  Rectangle { visible: r.divider && r.y > 0; x: r.padH > Theme.sp8 ? 0 : Theme.sp8; width: parent.width - x; height: Theme.borderW; color: Theme.overlay0 }
  RowLayout {
    id: body
    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: r.padH; rightMargin: r.padH }
    spacing: r.dense ? Theme.sp8 : Theme.sp12
    Rectangle { visible: r.leadDot; Layout.alignment: Qt.AlignVCenter; implicitWidth: Theme.dotSm; implicitHeight: Theme.dotSm; radius: width / 2; color: r.active ? Theme.mark : Theme.overlay1 }
    AppIcon { visible: r.iconSource !== ""; source: r.iconSource; size: Theme.iconMd + Theme.sp2; Layout.alignment: Qt.AlignVCenter
              Layout.preferredWidth: Theme.iconMd + Theme.sp2; Layout.preferredHeight: Theme.iconMd + Theme.sp2 }
    Item {
      visible: r.icon !== "" && r.iconSource === ""; Layout.alignment: Qt.AlignVCenter
      Layout.preferredWidth: Theme.iconMd + Theme.sp6; Layout.preferredHeight: Theme.iconMd + Theme.sp6
      Icon { anchors.centerIn: parent; name: r.icon; fill: r.active; color: r.active || r.selected ? Theme.text : Theme.subtext1; font.pixelSize: Theme.iconMd }
      Rectangle { visible: r.active; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark; anchors { top: parent.top; right: parent.right; topMargin: -Theme.sp2; rightMargin: -Theme.sp2 } }
    }
    ColumnLayout {
      Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
      spacing: Theme.gapRowText
      Text { Layout.fillWidth: true; elide: Text.ElideRight; text: r.armed ? r.title + "?" : r.title
             color: r.danger || r.armed ? Theme.error : Theme.text
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
      Text { visible: r.sub !== ""; Layout.fillWidth: true; elide: Text.ElideRight; text: r.sub; color: Theme.subtext1
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
    }
    Row {   // meter, trail, check, custom trailing controls
      Layout.alignment: Qt.AlignVCenter; spacing: Theme.sp8
      Row {
        visible: r.meter >= 0; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp2
        Repeater { model: 4; Rectangle { required property int index; width: Theme.sp4; height: width; radius: width / 2
                                         color: r.meter * 4 >= index + 0.5 ? Theme.subtext1 : Theme.surface2 } }
      }
      Text { visible: r.trail !== ""; anchors.verticalCenter: parent.verticalCenter; text: r.trail; color: Theme.subtext1
             font.family: r.trailMono ? Theme.fontMono : Theme.font; font.weight: r.trailMono ? Theme.wMono : Theme.wUi; font.variableAxes: Theme.ax(r.trailMono ? Theme.wMono : Theme.wUi); font.pixelSize: r.trailMono ? Theme.tCaption : Theme.tCallout }
      Rectangle { visible: r.checked; anchors.verticalCenter: parent.verticalCenter; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark }
      Row { id: holder; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp8 }
    }
  }
  UiRing { shown: r.focused; inset: true; r: Theme.radiusInner }
}

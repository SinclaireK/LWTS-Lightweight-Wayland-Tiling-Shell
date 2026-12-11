// Cycle row (drop panels): pick one of N things in ONE line - caption, glyph, current name, a pager (dots up to 6, "3/9" beyond), chevrons.
// Click / Enter / → = next, right click / ← = previous, wheel steps. The owner maps `step(d)` to its list; it never grows with the count.
// `caption`, `icon`, `text`, `count`, `index`, `focused` (keys; panelkeys), `step(d)`.
import QtQuick
import QtQuick.Layouts
import qs.core

MouseArea {
  id: c
  property string caption
  property string icon
  property string text
  property int count: 0
  property int index: 0
  property bool focused: false
  signal step(int d)
  property int dir: 1             // last step direction: the new name slides in from that side
  Connections { target: c; function onStep(d) { c.dir = d } }
  signal act()
  function nudge(d) { step(d > 0 ? 1 : -1) }   // panelkeys: ← →
  onAct: step(1)
  Layout.fillWidth: true; implicitHeight: Theme.hMd
  hoverEnabled: true; cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: m => step(m.button === Qt.RightButton ? -1 : 1)
  onWheel: w => step(w.angleDelta.y > 0 ? -1 : 1)
  Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: c.pressed || c.focused || c.containsMouse ? Theme.surface1 : "transparent"
              Behavior on color { ColorAnimation { duration: Motion.fast } } }
  RowLayout {
    anchors { fill: parent; leftMargin: Theme.sp8; rightMargin: Theme.sp8 } spacing: Theme.sp8
    UiCaption { text: c.caption; Layout.preferredWidth: Theme.px(84) }
    Item {   // glyph + name change together: the old one slips out, the new one slides in from the step direction
      id: face
      Layout.fillWidth: true; implicitHeight: nameT.implicitHeight; clip: true
      property string shownText: c.text
      property string shownIcon: c.icon
      Connections { target: c; function onTextChanged() { swap.restart() } function onIconChanged() { swap.restart() } }
      SequentialAnimation {
        id: swap
        ParallelAnimation {
          NumberAnimation { target: row; property: "opacity"; to: 0; duration: Motion.off ? 0 : 70 }
          NumberAnimation { target: row; property: "x"; to: -10 * c.dir; duration: Motion.off ? 0 : 70 }
        }
        ScriptAction { script: { face.shownText = c.text; face.shownIcon = c.icon; row.x = 12 * c.dir } }
        ParallelAnimation {
          NumberAnimation { target: row; property: "opacity"; to: 1; duration: Motion.off ? 0 : 130; easing.type: Easing.OutCubic }
          NumberAnimation { target: row; property: "x"; to: 0; duration: Motion.off ? 0 : 130; easing.type: Easing.OutCubic }
        }
      }
      Row {
        id: row
        spacing: Theme.sp8; width: parent.width
        Icon { name: face.shownIcon; visible: face.shownIcon !== ""; color: Theme.text; font.pixelSize: Theme.iconMd; anchors.verticalCenter: parent.verticalCenter }
        Text { id: nameT; text: face.shownText; color: Theme.text; elide: Text.ElideRight; width: parent.width - (face.shownIcon !== "" ? 28 : 0)
               font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody; anchors.verticalCenter: parent.verticalCenter }
      }
    }
    Row {   // pager
      visible: c.count > 1; spacing: Theme.sp4; Layout.alignment: Qt.AlignVCenter
      Repeater { model: c.count <= 6 ? c.count : 0
                 Rectangle { required property int index; width: Theme.sp4; height: Theme.sp4; radius: width / 2; color: index === c.index ? Theme.mark : Theme.overlay1
                             Behavior on color { ColorAnimation { duration: Motion.fast } } } }
      UiCaption { visible: c.count > 6; text: (c.index + 1) + "/" + c.count; font.capitalization: Font.MixedCase }
    }
    Icon { name: "caret-right"; visible: c.count > 1; color: Theme.subtext0; font.pixelSize: Theme.iconMd }
  }
  UiRing { shown: c.focused; inset: true; r: Theme.radiusInner }
}

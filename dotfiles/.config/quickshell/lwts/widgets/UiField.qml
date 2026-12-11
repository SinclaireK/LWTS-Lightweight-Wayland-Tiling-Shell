// Text / search field (spec 3, .ui-field): height 28, base fill, overlay0 border, Inter 13; placeholder overlay2; focus = ring + overlay1 border. Optional `icon` (search) and `hint` (mono key cap, e.g. "/").
// API: `text`, `placeholder`, `hint`, `icon`, `password`, `accepted()`, `edited()`; `forceActiveFocus()` focuses the input.
import QtQuick
import qs.core

Rectangle {
  id: f
  property alias text: input.text
  property string placeholder: ""
  property string hint: ""
  property string icon: ""
  property bool password: false
  readonly property alias input: input
  readonly property bool focused: input.activeFocus
  signal accepted()
  signal edited()
  function forceActiveFocus() { input.forceActiveFocus() }
  implicitWidth: Theme.wField; implicitHeight: Theme.hMd
  radius: Theme.radiusInner; color: ma.containsMouse && !focused ? Theme.base : Theme.base
  border.width: Theme.borderW; border.color: focused || ma.containsMouse ? Theme.overlay1 : Theme.overlay0
  opacity: enabled ? 1 : Theme.opDisabled
  Behavior on border.color { ColorAnimation { duration: Motion.fast } }
  MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.IBeamCursor; onPressed: m => { input.forceActiveFocus(); m.accepted = false } }
  Icon { id: ic; visible: f.icon !== ""; anchors { left: parent.left; leftMargin: Theme.sp10; verticalCenter: parent.verticalCenter } name: f.icon; color: Theme.subtext0; font.pixelSize: Theme.iconMd }
  TextInput {
    id: input
    anchors { left: ic.visible ? ic.right : parent.left; leftMargin: ic.visible ? Theme.sp8 : Theme.sp10; right: kbd.visible ? kbd.left : parent.right; rightMargin: kbd.visible ? Theme.sp8 : Theme.sp10; verticalCenter: parent.verticalCenter }
    color: Theme.text; selectionColor: Theme.surface2; selectedTextColor: Theme.text
    font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
    echoMode: f.password ? TextInput.Password : TextInput.Normal
    clip: true
    onAccepted: f.accepted()
    onTextEdited: f.edited()
    Text { visible: !input.text && !input.preeditText; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: f.placeholder; color: Theme.overlay2
           font: input.font; elide: Text.ElideRight }
  }
  Rectangle { id: kbd; visible: f.hint !== "" && !f.focused; anchors { right: parent.right; rightMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
              width: Math.max(Theme.hXs - Theme.sp4, kt.implicitWidth + Theme.sp8); height: kt.implicitHeight + Theme.sp2; radius: Theme.radiusCheck; color: Theme.surface1; border.width: Theme.borderW; border.color: Theme.overlay0
              UiCaption { id: kt; anchors.centerIn: parent; text: f.hint; font.capitalization: Font.MixedCase } }
  UiRing { shown: f.focused; r: Theme.radiusInner }
}

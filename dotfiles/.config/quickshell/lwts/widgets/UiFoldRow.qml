// Fold row (drop panels): Inter 13 title, an optional subtext1 value, a caret; click / Enter opens or closes a block under it.
// `text`, `value`, `glyphs` (icons), `glyph` (link row), `open`, `focused` (keys; panelkeys finds it by `focused` + `act`), `act()` (default: nothing - the owner flips `open`).
import QtQuick
import QtQuick.Layouts
import qs.core

MouseArea {
  id: f
  property string text
  property string value: ""
  property bool open: false
  property var glyphs: []           // small icons before the caret instead of / next to the value (what is current, no text to squeeze)
  property string glyph: ""        // a link row: this icon instead of the caret (e.g. arrow-up-right = opens Settings)
  property bool focused: false
  signal act()
  Layout.fillWidth: true; implicitHeight: Theme.hMd
  hoverEnabled: true; cursorShape: Qt.PointingHandCursor
  onClicked: act()
  Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: f.pressed || f.focused || f.containsMouse ? Theme.surface1 : "transparent"
              Behavior on color { ColorAnimation { duration: Motion.fast } } }
  RowLayout {
    anchors { fill: parent; leftMargin: Theme.sp8; rightMargin: Theme.sp8 } spacing: Theme.sp8
    Text { text: f.text; color: f.open ? Theme.text : Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
    Item { Layout.fillWidth: true }
    Text { text: f.value; visible: f.value !== ""; color: Theme.subtext1; elide: Text.ElideRight; Layout.maximumWidth: Theme.wField
           font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
    Row { spacing: Theme.sp8; visible: f.glyphs.length > 0; Repeater { model: f.glyphs; Icon { required property string modelData; name: modelData; color: Theme.text; font.pixelSize: Theme.iconMd } } }
    Icon { name: f.glyph !== "" ? f.glyph : f.open ? "caret-up" : "caret-down"; color: Theme.subtext0; font.pixelSize: Theme.iconMd }
  }
  UiRing { shown: f.focused; inset: true; r: Theme.radiusInner }
}

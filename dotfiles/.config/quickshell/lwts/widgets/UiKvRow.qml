// Quiet key/value row (launcher, panel rows): mono caption key in a fixed column, then ONE of: value text, a slider (`track` 0..1 + `trail` number on the right),
// or custom children (default property `extra`, e.g. tray icons). `led` = an accent dot on the right (live). Click / Enter = act, right click = details,
// drag on the track = moved(v). `hint` = Alt letter badge. Look: spec 3 row (hover surface1, key mono 10 subtext0, value Inter 12).
import QtQuick
import QtQuick.Layouts
import qs.core

MouseArea {
  id: r
  property string key
  property string value: ""
  property real track: -1
  property string trail: ""
  property bool led: false
  property bool off: false            // muted / disabled: the slider dims and the number reads Muted
  property bool timed: false          // value shown as hero-style numerals (a running countdown)
  property bool focusedRow: false
  property string hint: ""
  property bool custom: false
  default property alias extra: holder.data
  signal act()
  signal details()
  signal moved(real v)
  property bool keyClickable: false   // the key itself is a button (sound row: switch the output)
  signal keyClicked()
  implicitHeight: Theme.hMd
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: m => { if (r.track < 0) m.button === Qt.RightButton ? details() : act() }
  Rectangle {
    anchors.fill: parent; radius: Theme.radiusInner
    color: r.containsMouse || r.focusedRow ? Theme.surface1 : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.fast } }
  }
  RowLayout {
    anchors { fill: parent; leftMargin: Theme.sp8; rightMargin: Theme.sp8 }
    spacing: Theme.sp10
    UiCaption {
      visible: r.key !== ""   // no key = the content starts at the left edge
      Layout.preferredWidth: Theme.px(60)
      text: r.key; color: keyMa.containsMouse ? Theme.text : r.focusedRow ? Theme.text : Theme.subtext0; elide: Text.ElideRight
      MouseArea { id: keyMa; anchors.fill: parent; enabled: r.keyClickable; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.keyClicked() }
    }
    Slider { visible: r.track >= 0; opacity: r.off ? Theme.opDisabled : 1; Layout.fillWidth: true; value: Math.max(0, r.track); onMoved: v => r.moved(v) }
    Text {
      visible: r.track >= 0
      text: r.off ? "Muted" : r.trail; color: r.off ? Theme.subtext0 : Theme.text; Layout.preferredWidth: Math.max(Theme.sp32, implicitWidth); horizontalAlignment: Text.AlignRight
      font.family: Theme.fontMono; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.pixelSize: Theme.tSecond
    }
    Text {
      visible: r.track < 0 && !r.custom
      Layout.fillWidth: true; elide: Text.ElideRight
      text: r.value; color: Theme.text
      font.family: r.timed ? Theme.numFont(Theme.tTitle3) : Theme.font; font.weight: r.timed ? Theme.wRegular : Theme.wUi; font.variableAxes: Theme.ax(r.timed ? Theme.wRegular : Theme.wUi)
      font.pixelSize: r.timed ? Theme.numPx(Theme.tTitle3) : Theme.tCallout
    }
    Item { id: holder; visible: r.custom; Layout.fillWidth: true; Layout.preferredHeight: Theme.hXs; clip: true }
    Rectangle { visible: r.led && r.hint === ""; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark }
    UiHintBadge { visible: r.hint !== ""; letter: r.hint }
  }
  UiRing { shown: r.focusedRow; inset: true; r: Theme.radiusInner }
}

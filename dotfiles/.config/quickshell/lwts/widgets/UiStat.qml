// Nothing bar status: either a mono-caps key and its value ("VOL 64", "BAT 81"; numbers in dot-matrix) or, with `icon` set,
// a thin Phosphor icon whose value (`value`) is shown beside it only while `showValue` is true. MouseArea: clicks / wheel are the owner's.
import QtQuick
import qs.core

MouseArea {
  id: st
  property string key
  property string icon                // set = icon mode (the key is not drawn)
  property color badge: "transparent"  // icon mode: a 4 px dot in the icon's corner, like the clock's unread dot; transparent = none
  property bool showValue: false      // icon mode: keep the value visible (battery); otherwise it unfolds on hover
  property string value
  property bool num: true            // value drawn in dot-matrix numerals
  property color tint: Theme.text
  property bool open: false           // its panel is out: the plate stays lit
  property int px: Theme.tSecond
  implicitWidth: (icon !== "" ? iconRow.implicitWidth : row.implicitWidth) + Theme.sp12
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  hoverEnabled: true
  UiBarHover { open: st.open }
  Row {   // icon mode
    id: iconRow
    visible: st.icon !== ""
    anchors.centerIn: parent
    Item {
      width: ic.implicitWidth; height: ic.implicitHeight; anchors.verticalCenter: parent.verticalCenter
      Icon { id: ic; anchors.centerIn: parent; name: st.icon; color: st.tint }
      Rectangle {   // the badge: only a state that needs a look (a problem, a connection, charging) lights it
        width: Theme.sp4; height: Theme.sp4; radius: width / 2; color: st.badge; opacity: st.badge.a > 0 ? 1 : 0
        anchors { top: parent.top; right: parent.right; topMargin: 0; rightMargin: -Theme.sp2 }
        Behavior on opacity { NumberAnimation { duration: Motion.duration } }
      }
    }
    Item {   // the value unfolds to the right of the icon: width eases, text clipped
      id: vbox
      readonly property bool open: st.showValue && st.value !== ""   // always-on values only (battery); no hover unfolding
      anchors.verticalCenter: parent.verticalCenter
      height: vt.implicitHeight; clip: true
      width: open ? vt.implicitWidth + Theme.sp4 : 0
      Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
      Text { id: vt; x: Theme.sp4; text: st.value; color: st.tint
             font.family: Theme.statusFont; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.capitalization: Font.AllUppercase; font.pixelSize: st.px }
    }
  }
  Row {
    id: row
    visible: st.icon === ""
    anchors.centerIn: parent
    spacing: Theme.sp4
    Text { visible: st.key !== ""; anchors.verticalCenter: parent.verticalCenter; text: st.key; color: st.containsMouse ? Theme.text : Theme.subtext0
           font.family: Theme.statusFont; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.capitalization: Font.AllUppercase; font.pixelSize: st.px }
    Text { anchors.verticalCenter: parent.verticalCenter; text: st.value; color: st.tint
           font.family: Theme.statusFont; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.capitalization: Font.AllUppercase; font.pixelSize: st.px }
  }
}

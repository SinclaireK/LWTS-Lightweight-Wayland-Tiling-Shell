// Drawer (Settings "expander"): a surface0 card with a header row (Inter `title`, subtext1 `value`, caret) and a body that unfolds
// by height inside the box (Motion.fast, dropCurve, no overshoot; the caret turns 90 deg). Closed body = visible: false (keys never reach it).
// The owner flips `open` on `act()` (like UiFoldRow). `focused` = keyboard cursor on the header. `live` = open or still folding:
// bind the body's models to it so rows stay while the box closes. Children go into the body column.
//   UiDrawer { title: "Apps playing sound"; value: n; open: x; onAct: x = !x; Repeater { model: live ? list : [] ... } }
import QtQuick
import qs.core

Rectangle {
  id: d
  property string title
  property string value: ""
  property bool open: false
  property bool focused: false
  readonly property bool live: open || clipBox.height > 0
  default property alias content: body.data
  readonly property alias body: body
  signal act()
  readonly property int headH: Theme.hMd + Theme.sp12
  readonly property int pad: Theme.padRowH
  readonly property int bodyH: body.implicitHeight + Theme.sp6 + Theme.sp8   // 6 above the rows, 8 under them
  property real maxBody: 1e6   // the owner's room under the header (Settings: what is left of the window); a taller body scrolls inside the box

  width: parent ? parent.width : 0
  implicitHeight: headH + clipBox.height
  height: implicitHeight
  radius: Theme.radiusCard; color: Theme.surface0; clip: true
  border.width: Theme.borderW; border.color: d.focused || hm.containsMouse ? Theme.overlay1 : Theme.overlay0
  Behavior on border.color { ColorAnimation { duration: Motion.fast } }

  MouseArea {
    id: hm
    width: parent.width; height: d.headH
    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
    onClicked: d.act()
    Rectangle {   // hover / press / key cursor on the header (no fill at rest)
      anchors { fill: parent; margins: Theme.borderW }
      radius: Theme.radiusCard
      color: hm.pressed || d.focused || hm.containsMouse ? Theme.surface1 : "transparent"
      Behavior on color { ColorAnimation { duration: Motion.fast } }
    }
    Text {
      anchors { left: parent.left; right: val.left; verticalCenter: parent.verticalCenter; leftMargin: d.pad; rightMargin: d.pad }
      text: d.title; elide: Text.ElideRight
      color: Theme.text
      font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
    }
    Text {
      id: val
      anchors { right: caret.left; verticalCenter: parent.verticalCenter; rightMargin: Theme.sp10 }
      text: d.value; visible: text !== ""
      color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout
    }
    Icon {
      id: caret
      anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: d.pad }
      name: "caret-right"; color: d.open ? Theme.text : Theme.subtext0; font.pixelSize: Theme.iconMd
      rotation: d.open ? 90 : 0
      Behavior on rotation { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
    }
  }

  Item {   // the body unfolds by height; clipped so rows slide out from under the header
    id: clipBox
    y: d.headH; width: parent.width
    height: d.open ? Math.min(d.bodyH, Math.max(Theme.px(80), d.maxBody)) : 0
    visible: height > 0
    clip: true
    Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
    UiDotLine { anchors { left: parent.left; right: parent.right; top: parent.top } }
    Flickable {   // scrolls only when the body is taller than maxBody (a long list in a fixed box; the page never scrolls)
      id: bodyFl
      anchors.fill: parent
      contentHeight: d.bodyH; interactive: d.bodyH > clipBox.height + 1; boundsBehavior: Flickable.StopAtBounds
      Column {
        id: body
        x: d.pad; y: Theme.sp6
        width: bodyFl.width - 2 * d.pad
      }
    }
    Rectangle {   // where the list is: a 2 px thumb, only while it scrolls
      visible: bodyFl.interactive
      x: clipBox.width - Theme.sp6; width: Theme.sp2; radius: 1; color: Theme.overlay1
      y: bodyFl.visibleArea.yPosition * clipBox.height; height: Math.max(Theme.sp16, bodyFl.visibleArea.heightRatio * clipBox.height)
    }
  }
}

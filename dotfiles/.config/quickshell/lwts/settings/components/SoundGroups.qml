// System sounds by group, folded into a drawer (like "Hidden and off" in the devices list): closed by default, the header shows how many
// groups are on, each row is one switch (Sounds.groupOn / setGroup). Keys: Up / Down move, Enter / Space toggles, keyboard = mouse.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: v
  readonly property real sc: Theme.scale
  implicitHeight: box.height
  activeFocusOnTab: true
  property bool open: false
  property real room: 1e6                     // Settings: the drawer body never grows past the window (UiDrawer.maxBody)
  property int cur: -1
  readonly property var groups: Sounds.groups
  readonly property int onCount: groups.filter(g => Sounds.groupOn(g)).length

  // keys: cursor -1 = the header (Enter / Space folds and unfolds, same as Mixer and Hidden and off), 0.. = groups (Enter / Space toggles)
  onOpenChanged: if (!open) cur = -1
  Keys.onUpPressed: e => { if (v.cur > -1) v.cur--; else e.accepted = false }
  Keys.onDownPressed: e => { if (v.open && v.cur < v.groups.length - 1) v.cur++; else e.accepted = false }
  Keys.onReturnPressed: v.keyAct()
  Keys.onEnterPressed: v.keyAct()
  Keys.onSpacePressed: v.keyAct()
  function keyAct() { if (v.cur < 0 || !v.open) v.open = !v.open; else Sounds.setGroup(v.groups[v.cur], !Sounds.groupOn(v.groups[v.cur])) }


  UiDrawer {
    id: box
    maxBody: v.room
    width: parent.width
    title: "Sounds by group"; value: v.onCount + " of " + v.groups.length + " on"
    open: v.open
    focused: v.activeFocus && v.cur === -1   // the key cursor on the header
    onAct: { v.open = !v.open; v.forceActiveFocus() }
    Repeater {
      model: box.live ? v.groups : []
      Item {
        id: gRow
        required property var modelData
        required property int index
        width: box.body.width; height: Math.round(34 * v.sc)
        HoverHandler { id: gHov }
        Rectangle { anchors { fill: parent; leftMargin: -Math.round(6 * v.sc); rightMargin: -Math.round(6 * v.sc) } radius: Theme.radiusInner
                    color: v.cur === gRow.index && v.activeFocus ? Theme.fillHover : gHov.hovered ? Theme.fill : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } } }
        Text { anchors { left: parent.left; verticalCenter: parent.verticalCenter }
               text: gRow.modelData; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody; font.capitalization: Font.AllUppercase }
        UiToggle {
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          on: Sounds.groupOn(gRow.modelData)
          focusedChip: v.cur === gRow.index && v.activeFocus
          onClicked: { v.cur = gRow.index; Sounds.setGroup(gRow.modelData, !Sounds.groupOn(gRow.modelData)) }
        }
      }
    }
  }
}

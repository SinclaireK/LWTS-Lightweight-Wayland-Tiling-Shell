// Notifications (bar: the bell), Mac structure x Nothing skin x our functions (user 2026-11-26).
// Mac: a "Notifications" title with Clear All, the notifications stacked by app (app name + count, a group shows its newest 2,
// "+N more" unfolds it, × dismisses the whole group). Ours kept: the cards (NotifCard: open, actions, Delete, M = mute), muted apps
// (Unmute), Do Not Disturb (also in the Control Center as Focus). Keys: ↑ ↓ cards / rows, Enter acts, Esc closes.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: p
  spacing: Math.round(4 * Theme.geo)
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: Math.round(380 * Theme.geo)
  signal closeMe()
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  Component.onCompleted: Notifs.seen()
  property var open: ({})   // app -> true: the stack is unfolded
  readonly property var groups: {   // [{ app, items }], the app of the newest notification first
    const order = [], by = {};
    for (const x of Notifs.list) { const a = x.appName || "System"; if (!by[a]) { by[a] = []; order.push(a) } by[a].push(x) }
    return order.map(a => ({ app: a, items: by[a] }));
  }

  RowLayout {
    Layout.fillWidth: true; spacing: Math.round(6 * Theme.geo)
    UiMacHead { Layout.fillWidth: true; title: "Notifications"; value: Notifs.list.length ? String(Notifs.list.length) : ""; num: true }
    UiButton { visible: Notifs.list.length > 0; text: "Clear All"; flat: true; onClicked: Notifs.clear() }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 2; Layout.bottomMargin: 2 }
  UiCaption { visible: Notifs.list.length === 0; Layout.leftMargin: Math.round(8 * Theme.geo); Layout.topMargin: Math.round(6 * Theme.geo); Layout.bottomMargin: Math.round(6 * Theme.geo); text: "No notifications" }

  Flickable {   // the stacks (a long list scrolls inside this block only, as before)
    id: flick
    Layout.fillWidth: true; Layout.minimumHeight: 0
    Layout.preferredHeight: Math.min(stacks.implicitHeight, Math.round(440 * Theme.geo))
    visible: Notifs.list.length > 0
    contentHeight: stacks.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
    Column {
      id: stacks
      width: parent.width; spacing: Math.round(10 * Theme.geo)
      Repeater {
        model: p.groups
        Column {
          id: grp
          required property var modelData
          readonly property bool unfolded: !!p.open[modelData.app]
          readonly property int shown: unfolded ? modelData.items.length : Math.min(2, modelData.items.length)
          width: stacks.width; spacing: Math.round(4 * Theme.geo)
          RowLayout {   // the stack's head: app name, count, unfold / fold, dismiss the stack
            width: parent.width; spacing: Math.round(6 * Theme.geo)
            UiCaption { text: grp.modelData.app; color: Theme.text; Layout.leftMargin: Math.round(6 * Theme.geo) }
            UiCaption { visible: grp.modelData.items.length > 1; text: String(grp.modelData.items.length) }
            Item { Layout.fillWidth: true }
            UiButton { visible: grp.modelData.items.length > 2; flat: true; text: grp.unfolded ? "Show less" : "+" + (grp.modelData.items.length - 2) + " more"
                       onClicked: { const o = Object.assign({}, p.open); o[grp.modelData.app] = !grp.unfolded; p.open = o } }
            UiIconButton { size: 22; icon: "x"; onClicked: { for (const x of grp.modelData.items.slice()) Notifs.dismiss(x) } }
          }
          Repeater {
            model: grp.modelData.items.slice(0, grp.shown)
            NotifCard {
              required property var modelData
              n: modelData; width: grp.width
              onFocusedChanged: if (focused) { const y0 = mapToItem(stacks, 0, 0).y; if (y0 < flick.contentY) flick.contentY = y0; else if (y0 + height > flick.contentY + flick.height) flick.contentY = y0 + height - flick.height }
            }
          }
        }
      }
    }
  }

  UiDotLine { Layout.fillWidth: true; Layout.topMargin: Math.round(3 * Theme.geo); Layout.bottomMargin: 2 }
  Repeater {   // muted apps (our function): click / Enter brings one back
    model: Notifs.muted
    UiMacRow { required property string modelData; Layout.fillWidth: true; icon: "bell-slash"; title: "Muted: " + modelData; trail: "Unmute"; onAct: Notifs.unmute(modelData) }
  }
  UiMacRow { Layout.fillWidth: true; icon: "bell-slash"; title: "Do Not Disturb"; active: Notifs.dnd; checked: Notifs.dnd; onAct: Notifs.toggleDnd() }
}

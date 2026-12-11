// A notification card (pop-ups and the centre): app icon / image, app · time, summary, body, action buttons.
// Click = open (default action or the app), right click / × = dismiss.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.core
import qs.services
import qs.widgets

MouseArea {
  id: c
  required property var n
  // the sender's picture (avatar, preview) keeps its colours; an icon-theme image (what Quickshell gives for the app icon) is the app icon
  readonly property string img: n && n.image ? String(n.image) : ""
  readonly property bool themed: img.startsWith("image://icon/") && !img.startsWith("image://icon//")   // a file path (screenshot preview) is a picture, not a themed icon
  readonly property string photo: img !== "" && !themed ? img : ""
  readonly property string appPic: themed ? img : (img === "" && n && n.appIcon ? Quickshell.iconPath(n.appIcon, true) : "")
  property bool focused: false   // keyboard (popups/panelkeys.js): Enter = open, Delete = dismiss, M = mute the app
  signal act()
  onAct: Notifs.open(n)
  function keyed(k) {
    if (k === Qt.Key_Delete || k === Qt.Key_Backspace || k === Qt.Key_X) { Notifs.dismiss(n); return true }
    if (k === Qt.Key_M) { Notifs.mute(n); return true }
    return false
  }
  property bool timed: false   // pop-up: flat Nothing row (no plate of its own, the drop is the plate) + a dotted rule draining while it waits
  readonly property bool openable: Notifs.openable(n)
  readonly property var extra: n ? n.actions.filter(a => a.identifier !== "default") : []
  // pop-up x = hide the pop-up (stays in the centre); in the centre x = delete it
  function close() { timed ? Notifs.hide(n) : Notifs.dismiss(n) }
  implicitHeight: col.implicitHeight + (timed ? Math.round(14 * Theme.geo) : Math.round(16 * Theme.geo))
  hoverEnabled: true
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  // a click on the text opens only where there is something to open; it never silently closes. Right click = close.
  cursorShape: openable ? Qt.PointingHandCursor : Qt.ArrowCursor
  onClicked: m => m.button === Qt.RightButton ? c.close() : openable ? Notifs.open(n) : undefined
  readonly property bool critical: n && n.urgency === NotificationUrgency.Critical
  readonly property bool hot: c.containsMouse || c.focused
  Rectangle {
    anchors.fill: parent; radius: Theme.radiusCtl   // the bar's plate language: quiet fill, no frame (a critical one keeps its red frame, focus keeps the ring)
    color: c.hot ? Theme.fillHover : timed ? "transparent" : Theme.fill
    border.width: c.focused ? 2 : c.critical ? 1 : 0; border.color: c.focused ? Theme.ring : Theme.red
  }
  onContainsMouseChanged: if (timed) Notifs.hold(n, containsMouse)
  UiDotLine {   // the resting rule between pop-ups
    visible: c.timed; strength: 0.22
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Math.round(8 * Theme.geo); rightMargin: Math.round(8 * Theme.geo) }
  }
  UiDotLine {   // time left: the rule drains to the left; hover holds it (restarts full on leave)
    id: bar
    readonly property int life: c.timed && c.n ? Notifs.lifeOf(c.n) : 0
    visible: life > 0 && Prefs.get("notif_bar", true) !== false
    anchors { left: parent.left; bottom: parent.bottom; leftMargin: Math.round(8 * Theme.geo) }
    color: c.critical ? Theme.red : Theme.accent; strength: 0.9
    width: parent.width - Math.round(16 * Theme.geo)
    NumberAnimation on width { running: bar.visible && !c.containsMouse; from: bar.parent.width - 16; to: 0; duration: bar.life }
  }
  RowLayout {
    anchors { fill: parent; margins: c.timed ? Math.round(7 * Theme.geo) : Math.round(8 * Theme.geo); bottomMargin: c.timed ? Math.round(8 * Theme.geo) : Math.round(8 * Theme.geo) }
    spacing: Math.round(9 * Theme.geo)
    AppIcon {   // Mac banner: the app icon big on the left, over the whole height of the text (one ink, red only as a signal)
      Layout.alignment: Qt.AlignTop; Layout.topMargin: 2
      size: 26
      source: c.appPic
      visible: source !== "" && Prefs.get("notif_icon", true) !== false
    }
    ColumnLayout {
      id: col
      Layout.fillWidth: true
      spacing: 2
      RowLayout {
        Layout.fillWidth: true
        spacing: 2
        Rectangle { visible: c.critical; Layout.rightMargin: Math.round(6 * Theme.geo); implicitWidth: Math.round(4 * Theme.geo); implicitHeight: Math.round(4 * Theme.geo); radius: 2; color: Theme.red }   // red dot: critical only
        UiCaption { Layout.fillWidth: true; elide: Text.ElideRight; color: c.critical ? Theme.red : Theme.dim
                    text: c.n && Prefs.get("notif_appname", true) !== false ? c.n.appName : "" }   // Mac banner: APP NAME on the left ...
        UiCaption { text: c.n ? Notifs.timeOf(c.n) : ""; visible: !(c.timed && c.hot) }   // ... the time on the right (the x takes its place on hover) caps
        UiIconButton { visible: !c.timed && c.n && !!c.n.appName; icon: "bell-slash"; size: 18; onClicked: Notifs.mute(c.n) }   // mute this app (centre only; a pop-up keeps just the x)
        UiIconButton { visible: !c.timed || c.hot; icon: "x"; size: 18; onClicked: c.close() }   // a pop-up shows the x on hover (Mac)
      }
      Text { Layout.fillWidth: true; elide: Text.ElideRight; text: c.n ? c.n.summary : ""; color: Theme.text   // title: Nothing mono caps
             font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }
      Text { Layout.fillWidth: true; visible: text !== "" && Number(Prefs.get("notif_lines", 3)) > 0; text: c.n ? c.n.body : ""; color: Theme.dim; wrapMode: Text.Wrap
             maximumLineCount: c.timed ? Math.min(2, Math.max(1, Number(Prefs.get("notif_lines", 3)))) : Math.max(1, Number(Prefs.get("notif_lines", 3)))
             elide: Text.ElideRight; textFormat: Text.PlainText; font.family: Theme.font; font.pixelSize: Theme.tBody }
      Flow {   // the sender's own actions (a pop-up shows two at most, the centre all); a click on the text itself opens
        Layout.fillWidth: true; spacing: Math.round(4 * Theme.geo); Layout.topMargin: Math.round(4 * Theme.geo)
        visible: c.extra.length > 0
        Repeater {
          model: c.timed ? c.extra.slice(0, 2) : c.extra
          UiButton {
            required property var modelData
            text: modelData.text
            onClicked: { const note = c.n; modelData.invoke(); Notifs.dismiss(note) }   // invoke() can close the notification and free this card first
          }
        }
      }
    }
    IconImage {   // image (avatar, preview) on the right, Mac style; keeps its own colours
      Layout.alignment: Qt.AlignTop
      implicitSize: 36
      source: c.photo
      visible: source != "" && Prefs.get("notif_icon", true) !== false
    }
  }
}

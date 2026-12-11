// Notification Center (bar: click the date / time), macOS layout x Nothing skin (user 2026-11-26: "like the Mac").
// One column flush with the right end of the bar: notifications on top (NotifCenter: Do not disturb, Clear all, the list),
// then the widgets, each its own outlined plate: Calendar, Today (Schedule / reminders / weather; module dataw).
// Replaces the launcher's time shade for the bar clock (that shade + its Quick settings / Notes pages stay in Launcher.qml, unused by the bar).
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

ColumnLayout {
  id: p
  spacing: 8
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: 356
  signal closeMe()
  property date day: new Date()
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) { closeMe(); e.accepted = true } }
  Component.onCompleted: center.forceActiveFocus()

  NotifCenter {   // Mac: only when there is something; no empty placeholder, Do not disturb lives in the Control Center (Focus)
    id: center
    visible: Notifs.list.length > 0
    Layout.fillWidth: true
    onCloseMe: p.closeMe()
  }
  UiCcModule {   // widget: Calendar
    Layout.fillWidth: true; Layout.preferredHeight: cal.implicitHeight + 20
    CalendarPanel {
      id: cal
      x: 10; y: 10; width: parent.width - 20
      cellW: 34; cellH: 20
      selected: p.day; marks: agenda.item ? agenda.item.marks : ({})
      onPicked: d => p.day = d
    }
  }
  UiCcModule {   // widget: Today (classes, reminders, weather)
    visible: agenda.active && !!agenda.item && agenda.item.has
    Layout.fillWidth: true; Layout.preferredHeight: (agenda.item ? agenda.item.implicitHeight : 0) + 20
    Loader {
      id: agenda
      x: 10; y: 10; width: parent.width - 20
      active: Modules.enabled("dataw")
      source: "AgendaPanel.qml"
      onLoaded: item.day = Qt.binding(() => p.day)
    }
  }
  Connections { target: agenda.item; ignoreUnknownSignals: true; function onLeave() { center.forceActiveFocus() } function onReset() { p.day = new Date() } }
}

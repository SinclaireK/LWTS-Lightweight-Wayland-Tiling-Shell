// Calendar popover (bar: click the date / time), layout after MacShell's calendar popover (MIT, github.com/0-ss/MacShell), Nothing skin.
// weekday | big date (dot-matrix day + month year) | month browser + grid (CalendarPanel) | Today (classes, reminders, weather; module dataw).
// Notifications have their own bell in the bar.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services
import qs.widgets

ColumnLayout {
  id: p
  spacing: Math.round(6 * Theme.geo)
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: Math.round(310 * Theme.geo)
  signal closeMe()
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) { closeMe(); e.accepted = true }
                         else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) { cal.shift(-1); e.accepted = true }
                         else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { cal.shift(1); e.accepted = true } }
  SystemClock { id: now; precision: SystemClock.Minutes }

  UiCaption { Layout.leftMargin: Math.round(4 * Theme.geo); text: Qt.formatDate(now.date, "dddd"); color: Theme.text }
  RowLayout {
    Layout.leftMargin: Math.round(4 * Theme.geo); spacing: Math.round(8 * Theme.geo)
    UiNum { text: Qt.formatDate(now.date, "d"); size: Math.round(26 * Theme.scale) }
    Text { Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: Math.round(3 * Theme.geo); text: Qt.formatDate(now.date, "MMMM yyyy"); color: Theme.text
           font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 2 }
  property date day: new Date()   // the day picked in the grid: the Today block shows it (our function, kept from the old time drop)
  CalendarPanel { id: cal; Layout.alignment: Qt.AlignHCenter; cellW: 38; cellH: 26
                  selected: p.day; marks: agenda.item ? agenda.item.marks : ({}); onPicked: d => p.day = d }
  UiDotLine { Layout.fillWidth: true; visible: agenda.visible }
  Loader {   // Today: classes (Schedule), reminders (+ add), weather - module dataw (AgendaPanel)
    id: agenda
    active: Modules.enabled("dataw")
    visible: active && !!item && item.has
    Layout.fillWidth: true
    source: "AgendaPanel.qml"
    onLoaded: item.day = Qt.binding(() => p.day)
  }
  Connections { target: agenda.item; ignoreUnknownSignals: true; function onReset() { p.day = new Date() } }
}

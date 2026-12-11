// Desktop widget: the month as a Monday-first grid, today in a 1 px ring, month name in mono caps. Own code, Nothing language.
import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.widgets

UiWidgetCard {
  id: w
  SystemClock { id: clk; precision: SystemClock.Minutes; enabled: w.awake }
  readonly property date today: clk.date
  readonly property int yr: today.getFullYear()
  readonly property int mo: today.getMonth()
  readonly property int lead: (new Date(yr, mo, 1).getDay() + 6) % 7            // empty cells before the 1st (Monday first)
  readonly property int days: new Date(yr, mo + 1, 0).getDate()
  caption: Qt.formatDate(today, "MMMM yyyy")
  readonly property int cellH: Math.max(12, Math.floor((body.height - Math.round(22 * Theme.geo)) / 7))
  Grid {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    columns: 7
    readonly property real cw: width / 7
    Repeater {
      model: ["M", "T", "W", "T", "F", "S", "S"]
      UiCaption { required property string modelData; width: parent.cw; height: w.cellH; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: modelData }
    }
    Repeater {
      model: 42
      Item {
        required property int index
        readonly property int d: index - w.lead + 1
        readonly property bool inMonth: d >= 1 && d <= w.days
        width: parent.cw; height: w.cellH; visible: index < w.lead + w.days || index % 7 !== 0
        Rectangle { anchors.centerIn: parent; width: Math.min(parent.width, parent.height); height: width; radius: Theme.radiusInner; color: "transparent"
                    border.width: parent.inMonth && parent.d === w.today.getDate() ? 1 : 0; border.color: Theme.text }
        Text { anchors.centerIn: parent; visible: parent.inMonth; text: parent.d; font.family: Theme.fontMono; font.pixelSize: Theme.tSecond
               color: parent.d === w.today.getDate() ? Theme.text : (parent.index % 7 > 4 ? Theme.subtext0 : Theme.subtext1) }
      }
    }
  }
}

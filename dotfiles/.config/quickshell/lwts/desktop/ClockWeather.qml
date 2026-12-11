// Desktop widget: dot-matrix clock + date, weather on the right (4x2) or below (2x2). Weather comes from Desk.weather (shared, 30 min).
import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.widgets

UiWidgetCard {
  id: w
  readonly property bool wide: width >= 200
  SystemClock { id: clk; precision: SystemClock.Minutes; enabled: w.awake }

  Column {
    id: left
    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
    spacing: Math.round(4 * Theme.geo)
    UiNum { text: Qt.formatDateTime(clk.date, "HH:mm"); size: Math.round(w.height * (w.wide ? 0.38 : 0.28)) }
    UiCaption { text: Qt.formatDate(clk.date, "ddd d MMM") }
    Row {   // pixel badges (HTML spec): the real size preset and the compositor scale of this screen
      visible: w.height >= 120; spacing: Math.round(6 * Theme.geo)
      UiBadge { text: ["720P", "1080P", "2K", "4K"][Theme.sizePreset] }
      UiBadge { tone: "alert"; text: Screen.devicePixelRatio > 1 ? "HIDPI X" + Screen.devicePixelRatio : "NO HIDPI" }
    }
  }
  Column {
    visible: Desk.weather.value !== "--" || true
    anchors.right: parent.right
    anchors.verticalCenter: w.wide ? parent.verticalCenter : undefined
    anchors.bottom: w.wide ? undefined : parent.bottom
    spacing: 2
    Icon { anchors.right: parent.right; visible: !!Desk.weather.icon; name: Desk.weather.icon || ""; font.pixelSize: Theme.tTitle }
    UiNum { anchors.right: parent.right; text: Desk.weather.value; size: 24 }
    UiCaption { anchors.right: parent.right; text: Desk.weather.sub || ""; width: Math.min(implicitWidth, Math.round(110 * Theme.geo)); elide: Text.ElideRight; horizontalAlignment: Text.AlignRight; visible: w.wide }
  }
}

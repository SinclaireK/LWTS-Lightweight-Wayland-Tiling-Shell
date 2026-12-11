// Desktop widget: the current track (MediaPick.player): LED, title, artist, a thin progress track and the three transport glyphs. Own code, Nothing language.
import QtQuick
import Quickshell.Services.Mpris
import qs.core
import qs.services
import qs.widgets

UiWidgetCard {
  id: w
  caption: "Now playing"
  readonly property var pl: MediaPick.player
  Timer { running: w.awake && !!w.pl && w.pl.isPlaying; interval: 1000; repeat: true; onTriggered: w.pl.positionChanged() }
  Column {
    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
    spacing: Math.round(4 * Theme.geo)
    Text { width: parent.width; elide: Text.ElideRight; text: w.pl ? (w.pl.trackTitle || w.pl.identity) : "Nothing playing"; color: Theme.text
           font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tTitle3 }
    UiCaption { width: parent.width; elide: Text.ElideRight; text: w.pl ? (w.pl.trackArtist || "") : ""; visible: text !== "" }
    DotMeter { width: parent.width; fit: width; value: w.pl && w.pl.lengthSupported && w.pl.length > 0 ? w.pl.position / w.pl.length : 0; litColor: Theme.text }
  }
  Row {
    anchors { right: parent.right; bottom: parent.bottom }
    spacing: Math.round(4 * Theme.geo)
    Repeater {
      model: [{ n: "skip-back", a: 0 }, { n: "play", a: 1 }, { n: "skip-forward", a: 2 }]
      MouseArea {
        required property var modelData
        width: Math.round(28 * Theme.geo); height: width; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: { const p = w.pl; if (!p) return; if (modelData.a === 0) p.previous(); else if (modelData.a === 1) p.togglePlaying(); else p.next() }
        Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: "transparent"; border.width: parent.containsMouse ? 1 : 0; border.color: Theme.edge }
        Icon { anchors.centerIn: parent; name: modelData.a === 1 && w.pl && w.pl.isPlaying ? "pause" : modelData.n; color: Theme.text; font.pixelSize: Theme.tTitle3 }
      }
    }
  }
}

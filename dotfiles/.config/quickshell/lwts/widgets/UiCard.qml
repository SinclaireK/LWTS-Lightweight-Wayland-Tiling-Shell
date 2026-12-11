// Grouped card (spec 3, .ui-card): surface0 fill, overlay0 border, card radius, clipped; children are stacked with no gap, rows draw their own hairline between them (UiRow `divider`).
// Padding 0 (rows carry their own 12 / 16); `padded: true` adds the card padding (16) for free content. A card never sits inside a card (spec 5: no box inside a box).
import QtQuick
import qs.core

Rectangle {
  id: card
  property bool padded: false
  default property alias content: col.data
  implicitWidth: Theme.wField
  implicitHeight: col.implicitHeight + (padded ? Theme.padCard * 2 : 0) + Theme.borderW * 2
  color: Theme.surface0; radius: Theme.radiusCard; border.width: Theme.borderW; border.color: Theme.overlay0
  clip: true
  Column {
    id: col
    x: Theme.borderW + (card.padded ? Theme.padCard : 0); y: Theme.borderW + (card.padded ? Theme.padCard : 0)
    width: card.width - Theme.borderW * 2 - (card.padded ? Theme.padCard * 2 : 0)
    spacing: 0
  }
}

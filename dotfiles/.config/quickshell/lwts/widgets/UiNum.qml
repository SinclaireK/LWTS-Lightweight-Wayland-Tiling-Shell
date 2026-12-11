// Numerals: Handjet (vector) for big numbers (>= 18 px), Martian Mono for small ones. The one definition for every big number: bar clock, lock clock, OSD level.
// Set `size` at the call site (hero = Theme.tHero). One hero number per screen (spec 5).
import QtQuick
import qs.core

Text {
  color: Theme.text
  property int size: Theme.tBody
  font.family: Theme.numFont(size)
  font.pixelSize: Theme.numPx(size)
  font.weight: size >= 18 ? Theme.wRegular : Theme.wMono; font.variableAxes: Theme.ax(size >= 18 ? Theme.wRegular : Theme.wMono)
  renderType: Text.NativeRendering
  font.hintingPreference: Font.PreferNoHinting
}

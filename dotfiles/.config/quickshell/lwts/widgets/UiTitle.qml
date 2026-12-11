// Page / window title (spec 3, 5): Handjet, UPPERCASE, 26 (Theme.tPageTitle), regular weight. Handjet is a vector face: any size is crisp.
// Set `size`, not font.pixelSize. Hero numbers (clock, volume %, battery) are UiNum / UiRollNum at Theme.tHero.
import QtQuick
import qs.core

Text {
  color: Theme.text
  font.family: Theme.fontDot; font.weight: Theme.wRegular; font.variableAxes: Theme.ax(Theme.wRegular); font.capitalization: Font.AllUppercase
  property int size: Theme.tPageTitle
  font.pixelSize: size
  renderType: Text.NativeRendering   // pixel faces go through FreeType, not the distance field
  font.hintingPreference: Font.PreferNoHinting
}

// List row for panels = UiRow, dense (thin wrapper; the look lives in UiRow). `on` = current / connected (accent dot), `led` = a leading dot instead of the icon (drop panels).
// icon, iconSource, title, sub, trail, on, focused, led, meter (0..1 -> 4 pips before the trail); click = act, right click = alt.
import QtQuick
import qs.core

UiRow {
  property bool on: false
  property bool led: false
  dense: true
  leadDot: led; active: led && on; checked: !led && on
  trailMono: led
}

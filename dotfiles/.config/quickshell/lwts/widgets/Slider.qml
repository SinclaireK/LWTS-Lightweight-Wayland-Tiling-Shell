// Drop-panel slider = UiSlider (knob, no value text, continuous 0..maxv, wheel 5 %). Kept as a wrapper so call sites keep working.
// `maxv` 1 = a normal volume; 1.5 = boost (the part past 100 % is drawn in warning). `wave`, `dotSize`, `gap` are the old dot-track options: ignored.
import QtQuick
import qs.core

UiSlider {
  property real maxv: 1
  property bool wave: false
  property real dotSize: 0
  property real gap: 0
  from: 0; to: maxv; softMax: maxv > 1 ? 1 : 0; wheelStep: 0.05
}

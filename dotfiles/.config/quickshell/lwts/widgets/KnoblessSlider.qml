// Settings slider = UiSlider (no knob, value text on the right, throttled writes). Kept as a wrapper so call sites keep working.
// Discrete grid: `steps`; empty = continuous from..to by stepSize; `unit` / `format`; `highlighted` + stepBy(+-1) for the page's key handling.
import QtQuick
import qs.core

UiSlider {
  knob: false; showValue: true; throttleMs: 120
  stepSize: 0.05
  implicitWidth: Theme.wField
}

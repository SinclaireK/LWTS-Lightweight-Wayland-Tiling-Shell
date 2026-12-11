// One trigger for GamepadView: dots lit up to the hand, Start / Full press marks. `view` = the GamepadView.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  property var view: null           // the GamepadView: inline components cannot see the file's ids
  id: tcol
  property int which: 0
  property real h: Math.round(120 * Theme.geo)
  readonly property string side: which ? "r" : "l"
  readonly property real inV: view.trig[which]
  readonly property int n: Math.max(8, Math.round(h / 10))
  width: Math.round(26 * Theme.geo); height: h
  Repeater {
    model: tcol.n
    Rectangle {
      required property int index
      readonly property real at: index / (tcol.n - 1)
      width: Math.round(7 * Theme.geo); height: Math.round(7 * Theme.geo); radius: 3.5; x: 9; y: tcol.h - 7 - at * (tcol.h - 7)
      color: Theme.text; opacity: at <= tcol.inV ? 1 : 0.16
    }
  }
  Repeater {
    model: ["ts", "te"]
    Rectangle {
      required property string modelData
      width: Math.round(26 * Theme.geo); height: 2; color: Theme.accent; y: tcol.h - 4 - view.t[tcol.side + modelData] / 100 * (tcol.h - 7)
    }
  }
}

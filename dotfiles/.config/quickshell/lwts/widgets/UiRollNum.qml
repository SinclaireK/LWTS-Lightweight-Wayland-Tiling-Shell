// Rolling Doto numerals: each digit is a 0-9 reel that rolls to the new value (Motion.fit(220), OutCubic, no overshoot);
// other characters sit still. `text`, `size` (>= 13, Doto is unreadable below), `color`. Motion.off = jumps. Baseline is set, so
// `anchors.baseline: num.baseline` works. Use for live hero numbers (volume, sensitivity); static numbers stay UiNum.
// `family` (Theme.dot; Theme.font = a slider's value text, same reels), `instant` = jump without rolling (while a slider is dragged).
import QtQuick
import qs.core

Row {
  id: r
  property string text: ""
  property int size: Theme.tTitle
  property color color: Theme.text
  property string family: Theme.numFont(size)
  readonly property int px: family === Theme.dot ? Theme.numPx(size) : size
  property bool instant: false
  readonly property int dur: instant ? 0 : Motion.fit(220 * Motion.slowmo)
  baselineOffset: fm.ascent
  FontMetrics { id: fm; font.family: r.family; font.pixelSize: r.px }
  readonly property real cw: fm.advanceWidth("0")
  Repeater {
    model: r.text.length
    Item {
      required property int index
      readonly property string ch: r.text.charAt(index)
      readonly property bool digit: ch >= "0" && ch <= "9"
      width: digit ? r.cw : other.implicitWidth; height: fm.height
      clip: true
      Column {
        visible: parent.digit
        y: parent.digit ? -Number(parent.ch) * fm.height : 0
        Behavior on y { NumberAnimation { duration: r.dur; easing.type: Easing.OutCubic } }
        Repeater {
          model: 10
          Text { required property int index; text: String(index); width: r.cw; height: fm.height
                 horizontalAlignment: Text.AlignHCenter; color: r.color
                 font.family: r.family; font.pixelSize: r.px; renderType: Text.NativeRendering; font.hintingPreference: Font.PreferNoHinting }
        }
      }
      Text { id: other; visible: !parent.digit; text: parent.ch; color: r.color
             font.family: r.family; font.pixelSize: r.px; renderType: Text.NativeRendering; font.hintingPreference: Font.PreferNoHinting }
    }
  }
}

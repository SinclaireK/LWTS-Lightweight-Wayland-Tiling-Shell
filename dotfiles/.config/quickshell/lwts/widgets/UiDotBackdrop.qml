// Nothing style: the quiet dot-matrix grid on a window / content background (style-sheet: radial-gradient 1px dot, 16px step).
// Fill a window with it as the FIRST child; panels above stay opaque or transparent as they like. Painted once, repaints on size / theme colour.
import QtQuick
import qs.core

Canvas {
  id: root
  property int step: 16
  property real dotR: 1
  anchors.fill: parent
  renderTarget: Canvas.Image
  readonly property color ink: Theme.dotMatrix
  onInkChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  Component.onCompleted: requestPaint()
  onPaint: {
    const c = getContext("2d");
    c.reset();
    c.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, ink.a);
    c.beginPath();
    for (let y = step / 2; y < height; y += step)
      for (let x = step / 2; x < width; x += step) { c.moveTo(x + dotR, y); c.arc(x, y, dotR, 0, 2 * Math.PI) }
    c.fill();
  }
}

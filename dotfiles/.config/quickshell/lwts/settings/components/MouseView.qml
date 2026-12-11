// Mouse page, the live picture (like GamepadView overview, Nothing look: outlines, dots, mono caps, Doto).
// The mouse is drawn like our Phosphor Light icons (capsule, one line to the wheel, thin strokes); the pressed half fills with a soft
// accent as the app gets it (left-handed / scroll-by-holding already applied by niri). Clicks and wheel: over the picture.
// SPEED (px/s after Sensitivity / acceleration / DPI compensation) and RATE (pointer events per second this window receives; no root,
// so not the raw USB poll) are measured anywhere in the Settings window (passive HoverHandler on the window's content item).
// WHEEL = wheel steps after Scroll speed. Readouts refresh every 100 ms in fixed-width cells, so nothing jumps.
import QtQuick
import QtQuick.Shapes
import qs.core
import qs.widgets

Item {
  id: v
  readonly property real sc: Theme.scale
  implicitHeight: Math.round(196 * sc)

  // ---- live state: raw sums per tick, shown values smoothed once per tick ----
  property real accDist: 0
  property int accEvents: 0
  property real lastX: -1
  property real lastY: -1
  property real speed: 0          // px/s shown
  property real rate: 0           // events/s shown
  property real wheel: 0          // steps since the page opened (120 = one notch)
  property real phase: 0          // wheel column position
  property bool wheelFlash: false
  readonly property real maxSpeed: 3000
  readonly property Item root: v.Window.contentItem
  function down(b) { return (ma.pressedButtons & b) !== 0 }
  function move(x, y) {   // window coordinates
    if (v.lastX >= 0) v.accDist += Math.hypot(x - v.lastX, y - v.lastY);
    v.lastX = x; v.lastY = y; v.accEvents++;
  }

  HoverHandler {   // the whole window measures speed and rate, never blocks its controls
    id: hov
    parent: v.root ? v.root : v
    onPointChanged: if (hovered) v.move(point.position.x, point.position.y)
    onHoveredChanged: if (!hovered) { v.lastX = -1; v.speed = 0 }
  }
  MouseArea {   // clicks and wheel on the picture (a held button grabs the pointer: count its moves here)
    id: ma
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    preventStealing: true
    onPositionChanged: m => { if (v.root) { const p = ma.mapToItem(v.root, m.x, m.y); v.move(p.x, p.y) } }
    onWheel: w => {
      const st = w.angleDelta.y !== 0 ? w.angleDelta.y / 120 : w.pixelDelta.y / 40;
      v.wheel += st; v.phase += st; v.wheelFlash = true; flash.restart();
      w.accepted = true;
    }
  }
  Timer { id: flash; interval: 160; onTriggered: v.wheelFlash = false }
  Timer {
    interval: 100; repeat: true; running: v.visible && (hov.hovered || ma.pressed || v.speed > 0)
    onTriggered: {
      const sp = v.accDist * 10, ev = v.accEvents * 10;
      v.speed = sp < 1 && v.speed < 20 ? 0 : v.speed * 0.4 + sp * 0.6;
      if (ev > 0) v.rate = v.rate > 0 ? v.rate * 0.5 + ev * 0.5 : ev;   // keeps the last rate while the mouse rests
      v.accDist = 0; v.accEvents = 0;
    }
  }

  component Readout: Column {   // number in a fixed-width cell + unit caption; `roll` = digits roll (event values: wheel steps;
    property string value: "0"  // the 100 ms measured SPEED stays a plain numeral, a reel would never settle)
    property string unit: ""
    property bool roll: false
    spacing: 2
    Item { width: Math.round(76 * v.sc); height: num.implicitHeight
           UiNum { id: num; visible: !parent.parent.roll; text: parent.parent.value; size: Theme.tTitle; anchors.horizontalCenter: parent.horizontalCenter }
           UiRollNum { visible: parent.parent.roll; text: parent.parent.value; size: Theme.tTitle; anchors.horizontalCenter: parent.horizontalCenter } }
    UiCaption { text: parent.unit; font.pixelSize: Theme.tCaption; anchors.horizontalCenter: parent.horizontalCenter }
  }

  readonly property real colH: Math.round(120 * sc)
  readonly property int dots: 12
  readonly property color soft: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

  Row {
    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(6 * sc) }
    spacing: Math.round(48 * sc)

    Column {   // SPEED: dots up to the pointer speed, the number below
      spacing: Math.round(6 * Theme.geo)
      UiCaption { text: "Speed"; anchors.horizontalCenter: parent.horizontalCenter }
      Item {
        width: Math.round(26 * Theme.geo); height: v.colH; anchors.horizontalCenter: parent.horizontalCenter
        Repeater {
          model: v.dots
          Rectangle {
            required property int index
            readonly property real at: index / (v.dots - 1)
            width: Math.round(7 * Theme.geo); height: Math.round(7 * Theme.geo); radius: 3.5; x: 9; y: v.colH - 7 - at * (v.colH - 7)
            color: Theme.text; opacity: v.speed > 0 && at <= v.speed / v.maxSpeed ? 1 : 0.16
            Behavior on opacity { NumberAnimation { duration: Motion.off ? 0 : 60; easing.type: Easing.OutQuad } }   // DotMeter blink
          }
        }
      }
      Readout { value: String(Math.round(v.speed)); unit: "px/s"; anchors.horizontalCenter: parent.horizontalCenter }
    }

    Item {   // the mouse: Phosphor Light "mouse-simple" proportions (capsule 132 x 208, rx 66) in a 132 x 208 box, scaled
      id: body
      readonly property real k: 0.72 * v.sc
      width: Math.round(150 * v.sc); height: Math.round(170 * v.sc)
      Item {
        id: m
        width: 132 * body.k; height: 208 * body.k
        x: Math.round(46 * v.sc); y: Math.round(10 * v.sc)
        Shape {
          anchors.fill: parent
          preferredRendererType: Shape.CurveRenderer
          transform: Scale { xScale: body.k; yScale: body.k }
          ShapePath {   // left button: the upper left quarter of the capsule
            strokeColor: "transparent"; fillColor: v.down(Qt.LeftButton) ? v.soft : "transparent"
            PathSvg { path: "M 66 0 A 66 66 0 0 0 0 66 L 0 84 L 66 84 Z" }
          }
          ShapePath {
            strokeColor: "transparent"; fillColor: v.down(Qt.RightButton) ? v.soft : "transparent"
            PathSvg { path: "M 66 0 A 66 66 0 0 1 132 66 L 132 84 L 66 84 Z" }
          }
          ShapePath {   // the line from the top to the wheel
            strokeColor: Theme.dim; strokeWidth: 1.5 / body.k; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathSvg { path: "M 66 0 L 66 34" }
          }
          ShapePath {   // the capsule
            strokeColor: Theme.dim; strokeWidth: 1.5 / body.k; fillColor: "transparent"
            PathSvg { path: "M 66 0 A 66 66 0 0 1 132 66 L 132 142 A 66 66 0 0 1 0 142 L 0 66 A 66 66 0 0 1 66 0 Z" }
          }
        }
        Rectangle {   // the wheel: a short thick bar, lit while held, flashes on a step
          width: Math.max(Math.round(3 * Theme.geo), 8 * body.k); height: 30 * body.k; radius: width / 2
          x: 66 * body.k - width / 2; y: 42 * body.k
          color: v.down(Qt.MiddleButton) || v.wheelFlash ? Theme.accent : Theme.dim
        }
        Repeater {   // side buttons: two short strokes outside the left edge (Forward above Back, as on most mice)
          model: [["Fwd", Qt.ForwardButton, 98], ["Back", Qt.BackButton, 128]]
          Item {
            required property var modelData
            readonly property bool lit: v.down(modelData[1])
            x: -Math.round(46 * v.sc); y: modelData[2] * body.k; width: Math.round(46 * v.sc); height: 22 * body.k
            Rectangle { width: parent.lit ? Math.round(3 * Theme.geo) : 1.5; height: parent.height; radius: width / 2; x: parent.width - Math.round(6 * v.sc)
                        color: parent.lit ? Theme.accent : Theme.dim }
            UiCaption { text: parent.modelData[0]; font.pixelSize: Theme.tCaption; anchors { right: parent.right; rightMargin: Math.round(14 * v.sc); verticalCenter: parent.verticalCenter }
                  color: parent.lit ? Theme.accent : Theme.dim }
          }
        }
      }
    }

    Column {   // WHEEL: one lit dot runs with the steps, the count below
      spacing: Math.round(6 * Theme.geo)
      UiCaption { text: "Wheel"; anchors.horizontalCenter: parent.horizontalCenter }
      Item {
        width: Math.round(26 * Theme.geo); height: v.colH; anchors.horizontalCenter: parent.horizontalCenter
        Repeater {
          model: v.dots
          Rectangle {
            required property int index
            readonly property int lit: ((Math.round(v.phase) % v.dots) + v.dots) % v.dots
            width: Math.round(7 * Theme.geo); height: Math.round(7 * Theme.geo); radius: 3.5; x: 9; y: v.colH - 7 - index / (v.dots - 1) * (v.colH - 7)
            color: index === lit && v.wheel !== 0 ? Theme.accent : Theme.text; opacity: index === lit && v.wheel !== 0 ? 1 : 0.16
          }
        }
      }
      Readout { value: (v.wheel > 0 ? "+" : "") + (Math.abs(v.wheel % 1) > 0.01 ? v.wheel.toFixed(1) : Math.round(v.wheel)); unit: "steps"; roll: true; anchors.horizontalCenter: parent.horizontalCenter }
    }
  }
  Row {   // bottom line: the event rate (measured over the whole window)
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
    spacing: Math.round(8 * Theme.geo)
    UiCaption { text: "Rate"; anchors.verticalCenter: parent.verticalCenter }
    Item {
      width: Math.round(48 * v.sc); height: rateN.implicitHeight; anchors.verticalCenter: parent.verticalCenter
      UiNum { id: rateN; text: String(Math.round(v.rate)); font.pixelSize: Theme.tBody; anchors.right: parent.right }
    }
    UiCaption { text: "Hz"; anchors.verticalCenter: parent.verticalCenter }
  }
}

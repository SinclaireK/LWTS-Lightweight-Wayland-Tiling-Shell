// One monitor in miniature for Settings > Wallpaper (the hero card): its drawn wallpaper, the Dots grid at this scale, the bar, and (drawer)
// the drawer hanging from the bar holding the theme family card (dark | light; a click on a half = that mode; the mode on screen framed).
// `picked` = the monitor the pickers work on (white outline + red dot); `pick()` on a click outside the drawer.
import QtQuick
import qs.core
import qs.services
import qs.widgets
import "../../launcher"

Rectangle {
  id: dm
  property string src: ""
  property real outW: Math.round(2560 * Theme.geo)          // the monitor's width in px: the Dots spacing
  property bool drawer: true
  property bool picked: false
  property bool multi: false        // several monitors in the card: outline + dot show the picked one
  property var fam: null
  signal pick()
  signal mode(string m)
  radius: multi ? Theme.radiusInner : Theme.radiusCard; color: Theme.surface; clip: true
  border.width: multi && picked ? 2 : 1; border.color: multi && picked ? Theme.text : Theme.edge
  Behavior on border.color { ColorAnimation { duration: Motion.fast } }
  Image {
    anchors { fill: parent; margins: dm.border.width }
    fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 1040
    visible: !Wallpaper.isVideo && dm.src !== ""
    source: visible ? "file://" + dm.src + (Wallpaper.rev ? "?r=" + Wallpaper.rev : "") : ""
    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
  }
  UiCaption { anchors.centerIn: parent; visible: Wallpaper.isVideo; text: "Video" }
  MouseArea { anchors.fill: parent; enabled: dm.multi; cursorShape: Qt.PointingHandCursor; onClicked: dm.pick() }
  Canvas {   // Dots: the baked grid (1 px, 13 %, every 18 screen px) vanishes when scaled down; the card draws it at its own scale, a bit stronger
    anchors { fill: parent; margins: 1 }
    visible: Prefs.get("wallpaper_dots", true) !== false && !Wallpaper.isVideo
    readonly property real step: Math.max(6, 18 * width / Math.max(1, dm.outW))
    readonly property color ink: Theme.text
    onStepChanged: requestPaint(); onInkChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint(); onVisibleChanged: requestPaint()
    onPaint: {
      const c = getContext("2d"); c.reset(); if (!visible) return;
      c.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.38);
      for (let y = step / 2; y < height; y += step) for (let x = step / 2; x < width; x += step) c.fillRect(Math.round(x), Math.round(y), 1.5, 1.5);
    }
  }
  Rectangle {   // the bar
    id: mbar
    x: 5; y: 5; width: parent.width - Math.round(10 * Theme.geo); height: Math.max(Math.round(8 * Theme.geo), Math.round(parent.height * 0.055)); radius: Math.round(3 * Theme.geo)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opacityL0); border.width: 1; border.color: Theme.line
    Row { anchors { left: parent.left; leftMargin: Math.round(5 * Theme.geo); verticalCenter: parent.verticalCenter } spacing: Math.round(3 * Theme.geo)
          Repeater { model: 3; Rectangle { width: Math.round(3 * Theme.geo); height: Math.round(3 * Theme.geo); radius: 1.5; color: Theme.dim } } }
  }
  Rectangle { visible: dm.multi && dm.picked; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.red; anchors { right: parent.right; top: mbar.bottom; margins: Math.round(6 * Theme.geo) } }
  Rectangle {   // the drawer hanging from the bar, the family card in it
    visible: dm.drawer
    anchors.horizontalCenter: parent.horizontalCenter
    y: mbar.y + mbar.height; width: Math.round(parent.width * (dm.multi ? 0.62 : 0.5)); height: Math.round((width - Math.round(12 * Theme.geo)) * 0.56) + Math.round(12 * Theme.geo)
    radius: Math.round(4 * Theme.geo); color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.min(1, Theme.opacityL1 + 0.25)); border.width: 1; border.color: Theme.line
    Item {
      anchors { fill: parent; margins: Math.round(6 * Theme.geo) }
      PaletteCard { anchors.fill: parent; item: dm.fam }
      Row {
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: Math.round(24 * Theme.geo) }
        Repeater { model: dm.fam && dm.fam.pals.length > 1 ? ["dark", "light"] : []
          MouseArea { required property string modelData; width: parent.width / 2; height: parent.height; cursorShape: Qt.PointingHandCursor; onClicked: dm.mode(modelData) } }
      }
      Rectangle {   // the mode on screen
        visible: !!dm.fam && dm.fam.pals.length > 1
        readonly property int side: dm.fam && dm.fam.pals.length > 1 && dm.fam.pals[1].id === Look.currentPalette ? 1 : 0
        x: side * parent.width / 2 - 2; y: -2; width: parent.width / 2 + Math.round(4 * Theme.geo); height: parent.height - Math.round(24 * Theme.geo) + Math.round(4 * Theme.geo)
        radius: Theme.radius + 2; color: "transparent"; border.width: 2; border.color: Theme.text
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
      }
    }
  }
}

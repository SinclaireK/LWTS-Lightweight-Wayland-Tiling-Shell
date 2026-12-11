// Input page, the live picture (same language as MouseView / KeyboardView: outlines, dots, mono caps, Doto numerals).
// Left: the input drawn as a mic cabinet with a dot matrix that shows the live level of the default input (PwNodePeakMonitor on Audio.source,
// one peak value, not per channel). Right: SENSITIVITY numeral, a dot track that is also the control (click / drag / wheel),
// INPUT name, MUTE as a LED row. Keys: Left / Right = -5 / +5 %, M = mute (keyboard = mouse).
import QtQuick
import Quickshell.Services.Pipewire
import qs.core
import qs.services
import qs.widgets

Item {
  id: v
  readonly property real sc: Theme.scale
  implicitHeight: Theme.px(176) + head.height
  activeFocusOnTab: true

  // the page's Output | Input switch and the default-device picker live in this picture (user 2026-12-01)
  property string io: "Input"
  property var pick: null                 // MacSettings defaultPickRow: { opts, get, set }
  signal pickIo(string id)
  signal openPick(Item anchor)

  UiTextTabs {
    id: head
    anchors { left: parent.left; top: parent.top; leftMargin: Theme.sp8; topMargin: Theme.sp4 }
    options: [["Output", "Output"], ["Input", "Input"]]; current: v.io
    onPicked: id => v.pickIo(id)
  }

  readonly property real maxV: 1
  readonly property real vol: Audio.source && Audio.source.audio ? Audio.source.audio.volume : 0

  PwNodePeakMonitor { id: pk; node: Audio.source; enabled: v.visible }

  function setVol(x) {   // x = 0..1 of the track
    const val = Math.round(Math.max(0, Math.min(v.maxV, x * v.maxV)) * 100) / 100;
    Audio.setMicVolume(val);
  }
  Keys.onLeftPressed: Audio.setMicVolume(Math.max(0, v.vol - 0.05))
  Keys.onRightPressed: Audio.setMicVolume(Math.min(1, v.vol + 0.05))
  Keys.onPressed: e => { if (e.key === Qt.Key_M) { Audio.toggleMic(); e.accepted = true } }

  component Cap: UiCaption { }

  // ---- left: speaker cabinet with the live level matrix ----
  Rectangle {
    id: cab
    anchors { left: parent.left; top: head.bottom; bottom: parent.bottom; leftMargin: Theme.sp8; topMargin: Theme.sp8; bottomMargin: Theme.sp8 }
    width: Theme.px(118)
    radius: Theme.radiusCard; color: Theme.base
    border.width: Theme.borderW; border.color: Theme.overlay1
    opacity: Audio.micMuted ? Theme.opDisabled + 0.12 : 1
    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

    readonly property int cols: 7
    readonly property int rows: 9
    readonly property real lvl: Math.max(0, Math.min(1, pk.peak))
    Grid {   // dot matrix: one peak value fills rows from the bottom; the dots above the set volume turn accent
      anchors.centerIn: parent
      columns: cab.cols; spacing: Theme.sp4
      Repeater {
        model: cab.cols * cab.rows
        Rectangle {
          required property int index
          readonly property int row: Math.floor(index / cab.cols)
          readonly property real fromBottom: cab.rows - row - 0.5
          readonly property bool lit: fromBottom <= cab.lvl * cab.rows
          width: Theme.dotSm; height: width; radius: width / 2
          color: !lit ? Theme.surface2 : fromBottom / cab.rows > v.vol / v.maxV - 0.001 ? Theme.accent : Theme.text
          Behavior on color { ColorAnimation { duration: Motion.off ? 0 : Motion.instant } }
        }
      }
    }
  }

  // ---- right: slider, readouts (the one hero numeral is the page's, above) ----
  Column {
    id: side
    anchors { left: cab.right; right: parent.right; top: head.bottom; bottom: parent.bottom; leftMargin: Theme.sp20; rightMargin: Theme.sp8; topMargin: Theme.sp8 }
    spacing: Theme.sp8

    Row {   // VOLUME: the slider is the control (click / drag / wheel / keys); boost past 100 % is drawn in warning
      width: parent.width; height: Theme.hMd
      Cap { text: "Sensitivity"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiSlider {
        width: parent.width - Theme.px(80); anchors.verticalCenter: parent.verticalCenter
        from: 0; to: v.maxV; wheelStep: 0.05; value: v.vol
        showValue: true; format: x => Math.round(x * 100) + "%"
        onMoved: x => Audio.setMicVolume(Math.round(Math.max(0, Math.min(v.maxV, x)) * 100) / 100)
      }
    }

    UiDotLine { width: parent.width }

    Row {   // OUTPUT: the default sink, a pop-up picker
      width: parent.width; height: Theme.hMd
      Cap { text: "Input"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiPopButton {
        id: inPick
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - Theme.px(80))
        text: Audio.source ? Audio.label(Audio.source) : "No input"; options: v.pick ? v.pick.opts : []
        onClicked: if (v.pick) v.openPick(inPick)
      }
    }

    Row {   // MUTE: a switch (click or M toggles)
      width: parent.width; height: Theme.hMd
      Cap { text: "Mute"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiToggle { anchors.verticalCenter: parent.verticalCenter; on: Audio.micMuted; onClicked: Audio.toggleMic() }
    }
  }

}

// Sound page, the live picture (same language as MouseView / KeyboardView: outlines, dots, mono caps, Doto numerals).
// Left: the output drawn as a speaker cabinet with a dot matrix that shows the live level of the default output (PwNodePeakMonitor on Audio.sink,
// one peak value, not per channel). Right: VOLUME numeral, a dot track that is also the control (click / drag, Boost range when overdrive is on),
// OUTPUT name, MUTE as a LED row, APPS = how many streams play now. Keys: Left / Right = -5 / +5 %, M = mute (keyboard = mouse).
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
  property string io: "Output"
  property var pick: null                 // MacSettings defaultPickRow: { opts, get, set }
  signal pickIo(string id)
  signal openPick(Item anchor)

  UiTextTabs {
    id: head
    anchors { left: parent.left; top: parent.top; leftMargin: Theme.sp8; topMargin: Theme.sp4 }
    options: [["Output", "Output"], ["Input", "Input"]]; current: v.io
    onPicked: id => v.pickIo(id)
  }

  readonly property real maxV: Audio.maxVolume
  readonly property real vol: Audio.volume            // 0..maxV, as the sink reports it
  property int audioStreamsCount: 0                  // set by the page (win.audioStreams.length)

  PwNodePeakMonitor { id: pk; node: Audio.sink; enabled: v.visible }

  function setVol(x) {   // x = 0..1 of the track
    const val = Math.round(Math.max(0, Math.min(v.maxV, x * v.maxV)) * 100) / 100;
    Audio.setVolume(val);
  }
  Keys.onLeftPressed: Audio.setVolume(Math.max(0, Audio.volume - 0.05))
  Keys.onRightPressed: Audio.setVolume(Math.min(v.maxV, Audio.volume + 0.05))
  Keys.onPressed: e => { if (e.key === Qt.Key_M) { Audio.toggleMute(); e.accepted = true } }

  component Cap: UiCaption { }

  // ---- left: speaker cabinet with the live level matrix ----
  Rectangle {
    id: cab
    anchors { left: parent.left; top: head.bottom; bottom: parent.bottom; leftMargin: Theme.sp8; topMargin: Theme.sp8; bottomMargin: Theme.sp8 }
    width: Theme.px(118)
    radius: Theme.radiusCard; color: Theme.base
    border.width: Theme.borderW; border.color: Theme.overlay1
    opacity: Audio.muted ? Theme.opDisabled + 0.12 : 1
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
      Cap { text: "Volume"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiSlider {
        width: parent.width - Theme.px(80); anchors.verticalCenter: parent.verticalCenter
        from: 0; to: v.maxV; softMax: v.maxV > 1 ? 1 : 0; wheelStep: 0.05; value: v.vol
        showValue: true; format: x => Audio.pct(x) + "%"
        onMoved: x => Audio.setVolume(Math.round(Math.max(0, Math.min(v.maxV, x)) * 100) / 100)
      }
    }

    UiDotLine { width: parent.width }

    Row {   // OUTPUT: the default sink, a pop-up picker
      width: parent.width; height: Theme.hMd
      Cap { text: "Output"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiPopButton {
        id: outPick
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - Theme.px(80))
        text: Audio.sink ? Audio.label(Audio.sink) : "No output"; options: v.pick ? v.pick.opts : []
        onClicked: if (v.pick) v.openPick(outPick)
      }
    }

    Row {   // MUTE: a switch (click or M toggles)
      width: parent.width; height: Theme.hMd
      Cap { text: "Mute"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      UiToggle { anchors.verticalCenter: parent.verticalCenter; on: Audio.muted; onClicked: Audio.toggleMute() }
    }

    Row {   // APPS: streams playing right now (count only, the list is in Mixer)
      width: parent.width; height: Theme.hMd
      Cap { text: "Apps"; width: Theme.px(80); anchors.verticalCenter: parent.verticalCenter }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: v.audioStreamsCount ? v.audioStreamsCount + " playing" : "None playing"
        color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody
      }
    }
  }

}

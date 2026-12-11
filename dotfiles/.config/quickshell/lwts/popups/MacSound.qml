// Sound dropdown, macOS layout x Nothing skin (user 2026-11-26; layout after MacShell's volume popover, MIT, github.com/0-ss/MacShell).
// Sound + % | [mute] dot slider | Output (check = current) | Apps (dot tracks) | Input | Mixer… | Sound Settings…
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.core
import qs.services
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: p
  spacing: 1
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: 284
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(p, e)) return; e.accepted = true }
  function settings(id) { p.closeMe(); Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "settingsId", id]) }
  readonly property var apps: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio)
  PwObjectTracker { objects: Audio.outs.concat(Audio.ins, p.apps) }
  function kindIcon(n) { const t = ((n.description || "") + " " + (n.name || "")).toLowerCase()
                         return /headphone|headset|airpods|buds/.test(t) ? "headphones" : /hdmi|displayport|monitor/.test(t) ? "monitor" : "speaker-high" }
  function appName(n) { const pr = n.properties || {}; return pr["application.name"] || n.description || n.name || "" }

  UiMacHead { Layout.fillWidth: true; title: "Sound"; value: Audio.muted ? "MUTE" : Audio.pct(Audio.volume) + "%"; num: !Audio.muted }
  RowLayout {
    Layout.fillWidth: true; Layout.leftMargin: 2; Layout.rightMargin: 6; spacing: 6
    UiIconButton { size: 24; icon: Audio.icon; on: Audio.muted; onClicked: Audio.toggleMute() }
    Slider { Layout.fillWidth: true; value: Math.min(1, Audio.volume / Audio.maxVolume); onMoved: v => Audio.setVolume(v * Audio.maxVolume) }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 2 }
  UiCaption { Layout.leftMargin: 8; text: "Output" }
  Repeater {
    model: Audio.outs
    UiMacRow {
      required property var modelData
      Layout.fillWidth: true
      icon: p.kindIcon(modelData); title: Audio.shortName(modelData)
      active: !!Audio.sink && Audio.sink.name === modelData.name; checked: active
      onAct: Pipewire.preferredDefaultAudioSink = modelData
    }
  }
  UiCaption { visible: p.apps.length > 0; Layout.leftMargin: 8; Layout.topMargin: 4; text: "Apps" }
  Repeater {
    model: p.apps.slice(0, 5)
    UiKvRow {
      required property var modelData
      Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4
      key: p.appName(modelData); track: Math.min(1, modelData.audio.volume / Audio.maxVolume); off: modelData.audio.muted
      trail: Audio.pct(modelData.audio.volume) + "%"
      onMoved: v => modelData.audio.volume = v * Audio.maxVolume
      onAct: modelData.audio.muted = !modelData.audio.muted
    }
  }
  UiCaption { visible: Audio.ins.length > 0; Layout.leftMargin: 8; Layout.topMargin: 4; text: "Input" }
  Repeater {
    model: Audio.ins
    UiMacRow {
      required property var modelData
      Layout.fillWidth: true
      readonly property bool cur: !!Audio.source && Audio.source.name === modelData.name
      icon: cur && Audio.micMuted ? "microphone-slash" : "microphone"; title: Audio.shortName(modelData)
      active: cur && !Audio.micMuted; checked: cur
      trail: cur && Audio.micMuted ? "Muted" : ""
      onAct: cur ? Audio.toggleMic() : Pipewire.preferredDefaultAudioSource = modelData
    }
  }
  UiDotLine { Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 2 }
  UiMacRow { Layout.fillWidth: true; title: "Sound Settings…"; onAct: p.settings("sound") }
}

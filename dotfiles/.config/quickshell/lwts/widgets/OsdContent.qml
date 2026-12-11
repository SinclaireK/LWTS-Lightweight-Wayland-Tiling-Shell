// What the OSD plate shows (overlays/Osd.qml): icon + track + percent for volume / brightness,
// icon + text for mute, mic, layout, Caps Lock. No slider thumb.
// A change while it is out (Caps on -> off, layout, mute, another kind) fades the old content out and the new in;
// the level and percent stay live (no fade while the volume moves), the plate follows the width smoothly.
import QtQuick
import qs.core
import qs.services

Row {
  id: c
  // live state, read straight from the sources in one call (bindings between properties update in no fixed order)
  function now() {
    const k = OsdState.kind;
    return {
      kind: k,
      level: (k === "volume" && !Audio.muted) || k === "brightness" || (k === "micvol" && !Audio.micMuted),
      off: (k === "volume" && Audio.muted) || ((k === "mic" || k === "micvol") && Audio.micMuted),
      icon: ({ volume: Audio.icon, brightness: "sun", mic: Audio.micMuted ? "microphone-slash" : "microphone", micvol: Audio.micMuted ? "microphone-slash" : "microphone",
               layout: "keyboard", caps: "arrow-fat-line-up" })[k] || "",
      label: k === "volume" ? "Mute" : k === "mic" || k === "micvol" ? (Audio.micMuted ? "Mic off" : "Mic on")
           : k === "caps" ? (OsdState.caps ? "Caps Lock on" : "Caps Lock off") : Keyboard.name,
      next: k === "layout" ? Keyboard.next : ""
    };
  }
  // a level kind keeps its key while the value moves; a text kind changes it with every new text
  readonly property string key: { const n = now(); return n.level ? n.kind : [n.kind, n.off, n.icon, n.label, n.next].join("|") }

  // what is drawn: copied from the live state at once, or between fade-out and fade-in
  property string kind; property bool level; property bool off; property string icon; property string label; property string next
  function apply() { const n = now(); kind = n.kind; level = n.level; off = n.off; icon = n.icon; label = n.label; next = n.next }
  Component.onCompleted: { apply(); measure() }
  onKeyChanged: {
    // layout -> layout (EN -> RU) and workspace -> workspace swap at once: the fade-out / fade-in read as a flicker (user 2026-11-26)
    const k = now().kind, same = k === kind && (k === "layout" || k === "workspace" || k === "caps");   // caps on <-> off too
    if (!OsdState.shown || Motion.duration === 0 || same) { swap.stop(); opacity = 1; apply() }
    else swap.restart()
  }
  readonly property string liveIcon: Audio.icon
  onLiveIconChanged: if (level && kind === "volume") icon = Audio.icon   // speaker low / high while the volume moves
  SequentialAnimation {
    id: swap
    NumberAnimation { target: c; property: "opacity"; to: 0; duration: Motion.fit(Motion.fast * Motion.exitRatio); easing.type: Motion.type; easing.bezierCurve: Motion.exitCurve }
    ScriptAction { script: c.apply() }
    NumberAnimation { target: c; property: "opacity"; to: 1; duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve }
  }

  readonly property real value: kind === "brightness" ? OsdState.brightness : kind === "micvol" ? Audio.micVolume : Math.min(1, Audio.volume / Audio.maxVolume)
  spacing: Math.round(8 * Theme.geo)
  height: Prefs.barHeight

  TextMetrics { id: tm; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.barPx - 2 }
  property real keyTextW: 0   // measured imperatively (a binding that sets tm.text loops)
  function measure() { let m = 0; for (const t of Compositor.layoutNames.concat(["Caps Lock off", "Caps Lock on"])) { tm.text = t; m = Math.max(m, tm.advanceWidth) } keyTextW = Math.ceil(m) }
  Connections { target: Compositor; function onLayoutNamesChanged() { c.measure() } }
  readonly property real keyW: keyTextW + Theme.barPx + 8 + 2   // icon + spacing + the widest text
  component Label: Text {
    anchors.verticalCenter: parent.verticalCenter
    font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.barPx - 2   // Nothing: mono caps
    color: c.off ? Theme.red : Theme.text
  }

  Icon { visible: c.kind !== "workspace"; anchors.verticalCenter: parent.verticalCenter; fill: true; color: c.off ? Theme.red : Theme.text; name: c.icon }
  Row {   // workspace switch (user 2026-11-26): rings for the workspaces, the active one stretches into a pill; even gaps,
          // the stretch eases (the old pill shrinks while the new one grows: the motion reads as a move without uneven spacing)
    id: wsRow
    visible: c.kind === "workspace"
    anchors.verticalCenter: parent.verticalCenter
    spacing: Math.round(7 * Theme.geo)
    readonly property var wss: Compositor.workspacesOn(Compositor.focusedOutput)
    Repeater {
      model: wsRow.wss.length
      Rectangle {
        required property int index
        readonly property bool on: !!wsRow.wss[index] && wsRow.wss[index].active
        anchors.verticalCenter: parent.verticalCenter
        width: on ? Math.round(18 * Theme.geo) : Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo)
        color: on ? Theme.text : "transparent"
        border.width: on ? 0 : 1; border.color: Qt.rgba(Theme.dim.r, Theme.dim.g, Theme.dim.b, 0.8)
        Behavior on width { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
      }
    }
  }
  DotMeter {   // Nothing style: 20 dots instead of the 120px track; the live value, no fade while the volume moves
    visible: c.level
    anchors.verticalCenter: parent.verticalCenter
    value: Math.max(0, Math.min(1, c.value))
    hot: c.kind === "volume" && Prefs.get("audio_overdrive", false) ? 1 / Audio.maxVolume : 2   // overdrive: dots past 100% volume turn to the accent
  }
  UiNum {   // dot-matrix level number
    visible: c.level; width: Math.round(30 * Theme.geo)
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignRight
    size: Math.round(Theme.barPx * 1.3)
    text: (c.kind === "volume" ? Audio.pct(Audio.volume) : Math.round((c.kind === "brightness" ? OsdState.brightness : Audio.micVolume) * 100))
  }
  Label { visible: !c.level && c.kind !== "workspace"; text: c.label }
  Label {   // layout: what comes next (off: the OSD is one fixed narrow width now, user 2026-11-26)
    visible: false && c.next !== ""
    text: "⇄ " + c.next; color: Theme.dim; font.pixelSize: Theme.barPx - 3; font.weight: Font.Normal
  }
}

// The picker's bars. part "tabs" = the two tab chips (Wallpaper & Theme | Style), drawn in the screen bar while the picker is open;
// part "opts" = the options of the reel, spread over the whole drawer width (left: Wallpapers | Themes, then Tint / Dim / Dots, or
// Dark and light apart); "all" = both, stacked (a plate without a bar). The state and the keys live in launcher/Picker.qml (`picker`).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

Item {
  id: root
  property var picker: null
  property string part: "all"
  property bool compact: false     // in the bar: the chips are a bit lower than the bar, so they never touch its edges
  readonly property int hh: compact ? Math.max(16, Prefs.barHeight - 8) : 24
  readonly property var pk: picker
  readonly property bool tabsOn: false   // the Style tab left the drawer (2026-12-08): one tab = no tabs (was part !== "opts" && part !== "kinds")   // "kinds" (Settings > Wallpaper): only Wallpapers | Themes (+ the palette switch); Tint / Dim / Dots are Settings rows there
  readonly property bool wallOpts: pk.kind === "wallpaper" && part !== "kinds"
  readonly property bool optsOn: part !== "tabs" && pk.reels
  visible: pk.kind !== ""
  // size of ~/.cache/wallpaper-recolor in KB, shown on the Clear cache chip. Clearing has three visible phases: idle | busy (at least 0.9 s, the chip
  // pulses and reads "Clearing…") | done (2.5 s, solid accent, "Freed 970M").
  property real cacheKB: 0
  property string phase: "idle"
  property bool waitDone: false
  property real before: 0
  property real freedKB: 0
  property real busyUntil: 0
  function fmt(kb) { return kb >= 1048576 ? (kb / 1048576).toFixed(1) + "G" : Math.round(kb / 1024) + "M" }
  readonly property string cacheSize: cacheKB > 0 ? fmt(cacheKB) : ""
  Process { id: duP; command: ["sh", "-c", "du -sk \"$HOME/.cache/wallpaper-recolor\" 2>/dev/null | cut -f1"]
            stdout: StdioCollector { onStreamFinished: { root.cacheKB = Number(text.trim()) || 0
              if (root.waitDone) { root.waitDone = false; root.freedKB = Math.max(0, root.before - root.cacheKB); root.phase = "done"; doneT.restart() } } } }
  Timer { id: finishT; onTriggered: { root.waitDone = true; duP.running = true } }   // the process ended: after the minimum busy time, read the size and show the result
  Timer { id: doneT; interval: 2500; onTriggered: root.phase = "idle" }
  // live size: re-read while the wallpaper options are on screen (every 3 s; every 0.5 s while clearing, so the number counts down); warm / a render adds files too
  Timer { running: root.optsOn && root.pk.kind === "wallpaper"; repeat: true; triggeredOnStart: true; interval: pruneP.running ? 500 : 3000
          onTriggered: if (!duP.running) duP.running = true }
  Process { id: pruneP; command: ["python3", Quickshell.env("HOME") + "/.config/themes/theme.py", "prune", "--yes"]
            onRunningChanged: if (!running && root.phase === "busy") { finishT.interval = Math.max(1, root.busyUntil - Date.now()); finishT.restart() } }
  implicitWidth: optsOn || !tabsOn ? 0 : tabsRow.implicitWidth
  implicitHeight: (tabsOn ? hh : 0) + (tabsOn && optsOn ? 8 : 0) + (optsOn ? hh : 0)

  Row {   // what is shown: Wallpaper & Theme | Style (Tab does the same)
    id: tabsRow
    visible: root.tabsOn
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: 4
    Repeater {
      model: [["reels", "Wallpaper & Theme"], ["style", "Style"]]
      OptChip {
        required property var modelData
        hh: root.hh
        text: modelData[1]
        on: modelData[0] === "style" ? root.pk.kind === "style" : root.pk.reels
        implicitWidth: modelData[0] === "style" ? 74 : 150
        onClicked: if (!on) root.pk.goKind(modelData[0] === "style" ? "style" : root.pk.lastReel)
      }
    }
  }

  RowLayout {   // reel options: flush to both edges, the groups spread evenly between
    id: optsRow
    visible: root.optsOn
    anchors { left: parent.left; right: parent.right; leftMargin: root.part === "kinds" ? 0 : 16; rightMargin: root.part === "kinds" ? 0 : 16 }
    y: root.tabsOn ? root.hh + 8 : 0
    height: root.hh
    spacing: 0
    Row {   // one reel, two contents
      spacing: 4
      Repeater {
        model: [["wallpaper", "Wallpapers"], ["palette", "Themes"]]
        OptChip {
          required property var modelData
          hh: root.hh
          text: modelData[1]; on: root.pk.kind === modelData[0]; implicitWidth: 92
          onClicked: if (!on) root.pk.goKind(modelData[0])
        }
      }
    }
    Item { Layout.fillWidth: true }
    Row {   // wallpaper: Tint
      visible: root.wallOpts
      spacing: 4
      UiCaption { text: "Tint"; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
      Repeater {
        model: root.pk.tints
        OptChip {
          required property int index
          required property var modelData
          hh: root.hh
          text: modelData[1]; on: Prefs.get("recolor", "off") === modelData[0]; ring: root.pk.onSwitch && root.pk.optIdx === index
          onClicked: { root.pk.onSwitch = false; Look.setRecolor(modelData[0]); root.pk.warmSoon() }
        }
      }
    }
    Item { Layout.fillWidth: true; visible: root.wallOpts }
    Row {   // wallpaper: Dim
      visible: root.wallOpts
      spacing: 4
      UiCaption { text: "Dim"; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
      Repeater {
        model: root.pk.dims
        OptChip {
          required property int index
          required property var modelData
          hh: root.hh
          text: modelData[1]; on: Prefs.get("wall_dim", "off") === modelData[0]; ring: root.pk.onSwitch && root.pk.optIdx === index + 3
          onClicked: { root.pk.onSwitch = false; Look.setDim(modelData[0]); root.pk.warmSoon() }
        }
      }
    }
    Item { Layout.fillWidth: true; visible: root.wallOpts }
    Row {   // wallpaper: Dots (the dot grid baked into the picture)
      visible: root.wallOpts
      spacing: 4
      UiCaption { text: "Dots"; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
      Repeater {
        model: root.pk.dotsOpts
        OptChip {
          required property int index
          required property var modelData
          hh: root.hh
          text: modelData[1]; on: (Prefs.get("wallpaper_dots", true) !== false) === (modelData[0] === "on"); ring: root.pk.onSwitch && root.pk.optIdx === index + 6
          onClicked: { root.pk.onSwitch = false; root.pk.setDots(modelData[0]) }
        }
      }
    }
    Item { Layout.fillWidth: true; visible: root.wallOpts }
    OptChip {   // wallpaper: clear the render cache (theme.py prune keeps the current copy and the 4 last used); the first click arms it
      id: clearChip
      visible: root.wallOpts
      property bool armed: false
      hh: root.hh
      implicitWidth: 150
      readonly property bool busy: root.phase === "busy"
      text: busy ? "Clearing…" : root.phase === "done" ? "Freed " + root.fmt(root.freedKB) : armed ? "Sure?" : ("Clear cache" + (root.cacheSize ? " · " + root.cacheSize : "")); on: armed || root.phase === "done"
      SequentialAnimation on opacity { running: clearChip.busy; loops: Animation.Infinite
        NumberAnimation { to: 0.35; duration: 450; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.9; duration: 450; easing.type: Easing.InOutSine } }
      onBusyChanged: if (!busy) opacity = 1
      Timer { id: disarm; interval: 3000; onTriggered: clearChip.armed = false }
      onClicked: {
        if (busy) return;   // already clearing
        if (!armed) { armed = true; disarm.restart(); return }
        armed = false; disarm.stop();
        root.before = root.cacheKB; root.busyUntil = Date.now() + 900; root.phase = "busy";
        pruneP.running = true;
      }
    }
    Row {   // palette: the mode (Dark | Light: the family under the cursor in that mode, applied)
      visible: root.pk.kind === "palette"
      spacing: 4
      UiCaption { text: "Mode"; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
      Repeater {
        model: [["dark", "Dark"], ["light", "Light"]]
        OptChip {
          required property int index
          required property var modelData
          hh: root.hh
          text: modelData[1]; on: root.pk.origDark === (index === 0); ring: root.pk.onSwitch && root.pk.optIdx === index
          onClicked: { root.pk.onSwitch = false; root.pk.setMode(modelData[0]) }
        }
      }
    }
    Item { Layout.preferredWidth: 24; visible: root.pk.kind === "palette" }
    Row {   // palette: Dark and light apart (On / Off, the shared switch)
      visible: root.pk.kind === "palette"
      spacing: 8
      UiCaption { text: "Dark and light apart"; anchors.verticalCenter: parent.verticalCenter }
      UiToggle {
        height: root.hh
        on: Look.split; focusedChip: root.pk.onSwitch && root.pk.optIdx === 2
        onClicked: { root.pk.onSwitch = false; Prefs.set("palette_split", !Look.split) }
      }
    }
  }
}

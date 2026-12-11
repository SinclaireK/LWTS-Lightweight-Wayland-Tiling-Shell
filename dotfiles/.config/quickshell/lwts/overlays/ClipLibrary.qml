// Clip library window ("Roman clip that shi", user 2026-12-02: like AMD Adrenalin's gallery). Layout (user): the player on top at
// full width, its controls under it (name, dot timeline with in / out brackets, audio track, actions), the clips as a grid below.
// BEST moves the clip to Highlights/★ Best/<game>/ (the space limit never deletes there), TRIM = exact GPU cut saved as a copy,
// FOLDER, COPY (file to the clipboard), DELETE (to the trash, second click confirms). FULL = fullscreen player on its own overlay
// layer (the video moves there). Files: ~/.local/bin/lwts-clip-lib. niri floats the window (rules.kdl "LWTS Clips").
// Open: Alt+F9 (niri binds.kdl) / `qs -c lwts ipc call cliplib toggle`. Keys: arrows pick a clip, Space play, F fullscreen,
// , / . seek 5 s, B best, I / O in / out at the playhead, T trim, Del delete, Esc close (fullscreen: Esc leaves it).
import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root
  property bool shown: false
  property bool live: false
  onShownChanged: if (shown) live = true
  function toggle() { shown = !shown }

  IpcHandler {
    target: "cliplib"
    function toggle(): void { root.toggle() }
    function open(): void { root.shown = true }
    function close(): void { root.shown = false }
  }

  LazyLoader {
    active: root.live
    FloatingWindow {
      id: win
      visible: root.shown
      title: "LWTS Clips"
      implicitWidth: Math.round(1280 * Theme.geo); implicitHeight: Math.round(960 * Theme.geo)
      color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opPopup)
      onVisibleChanged: { if (!visible) { root.shown = false; full = false; mp.stop() } else { thumbsRan = false; reload(); keys.forceActiveFocus() } }

      readonly property string home: Quickshell.env("HOME")
      readonly property string dir: home + "/Videos/Highlights"
      readonly property string lib: home + "/.local/bin/lwts-clip-lib"
      readonly property int pad: Math.round(24 * Theme.geo)

      // ---- data
      property var all: []          // {p, t, s, best, th, name, game, len, when}
      property string game: "all"
      property bool bestOnly: false
      property string selPath: ""
      property string busy: ""      // "" | "trim" | "move" | "trash"
      property bool armedDel: false
      property bool full: false
      readonly property var view: all.filter(c => (game === "all" || c.game === game) && (!bestOnly || c.best))
      readonly property int selIdx: view.findIndex(c => c.p === selPath)
      readonly property var sel: selIdx >= 0 ? view[selIdx] : null
      readonly property var games: { const g = []; all.forEach(c => { if (g.indexOf(c.game) < 0) g.push(c.game) }); return g.sort() }
      readonly property real totalGb: all.reduce((a, c) => a + c.s, 0) / 1073741824
      onSelPathChanged: armedDel = false

      function parse(text) {
        const out = [];
        text.split("\n").forEach(l => {
          const f = l.split("\t");
          if (f.length < 5) return;
          const rel = f[0].substring(win.dir.length + 1).split("/");
          const best = f[3] === "1";
          const game = best ? (rel[1] || "Desktop") : (rel.length > 1 ? rel[0] : "Desktop");
          const base = rel[rel.length - 1].replace(/\.mp4$/, "");
          const m = base.match(/ \((\d+) s\)( \d+)?$/);
          const d = new Date(Number(f[1]) * 1000);
          out.push({ p: f[0], t: Number(f[1]), s: Number(f[2]), best: best, th: f[4], game: game,
                     name: m ? base.substring(0, m.index) + (m[2] || "") : base, len: m ? m[1] : "",
                     when: String(d.getDate()).padStart(2, "0") + "." + String(d.getMonth() + 1).padStart(2, "0") + " "
                           + String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0") });
        });
        return out;
      }
      function reload() { if (!listP.running) listP.running = true }
      function pick(i) { if (view.length) selPath = view[Math.max(0, Math.min(view.length - 1, i))].p }
      function fileUrl(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
      function run(kind, args) { if (busy !== "" || !sel) return; busy = kind; actP.command = [lib].concat(args); actP.running = true }
      function setBest() { if (sel) { mp.stop(); run("move", [sel.best ? "unbest" : "best", sel.p, dir]) } }
      function trim() { if (sel && cut) run("trim", ["trim", sel.p, (inMs / 1000).toFixed(3), (outMs / 1000).toFixed(3)]) }
      function del() {
        if (!sel) return;
        if (!armedDel) { armedDel = true; armT.restart(); return }
        armedDel = false; mp.stop(); run("trash", ["trash", sel.p]);
      }
      Timer { id: armT; interval: 3000; onTriggered: win.armedDel = false }

      // ---- trim range (ms)
      property real inMs: 0
      property real outMs: 0
      readonly property bool cut: mp.duration > 0 && (inMs > 0 || outMs < mp.duration - 50)
      function setIn(ms) { inMs = Math.max(0, Math.min(ms, outMs - 500)) }
      function setOut(ms) { outMs = Math.min(mp.duration, Math.max(ms, inMs + 500)) }
      function seekBy(d) { mp.position = Math.max(0, Math.min(mp.duration, mp.position + d)) }

      Process {
        id: listP
        command: [win.lib, "list", win.dir]
        stdout: StdioCollector {
          onStreamFinished: {
            win.all = win.parse(text);
            if (win.pendingPick >= 0) { win.pick(win.pendingPick); win.pendingPick = -1 }
            else if (win.selIdx < 0) win.pick(0);
            if (!win.thumbsRan) { win.thumbsRan = true; thumbP.running = true }
          }
        }
      }
      property bool thumbsRan: false   // once per opening
      property bool thumbsMade: false
      Process {   // missing thumbnails, then the list once more so the new pictures load
        id: thumbP
        command: [win.lib, "thumbs", win.dir]
        stdout: SplitParser { onRead: win.thumbsMade = true }
        onExited: if (win.thumbsMade) { win.thumbsMade = false; win.reload() }
      }
      property int pendingPick: -1
      Process {
        id: actP
        property string out: ""
        stdout: StdioCollector { onStreamFinished: actP.out = text.trim() }
        onExited: code => {
          const kind = win.busy; win.busy = "";
          if (kind === "trash") { if (code === 0) { win.pendingPick = win.selIdx; win.selPath = "" } }
          else if (code === 0 && actP.out !== "") win.selPath = actP.out.split("\n").pop();
          win.reload();
        }
      }

      // ---- player (one MediaPlayer; the picture goes to the window or to the fullscreen layer)
      MediaPlayer {
        id: mp
        source: win.sel ? win.fileUrl(win.sel.p) : ""
        videoOutput: win.full && fsLoader.item ? fsLoader.item.out : vo
        audioOutput: AudioOutput { volume: 0.8 }
        property int trackPick: 0
        activeAudioTrack: trackPick
        onSourceChanged: { win.inMs = 0; win.outMs = 0; trackPick = 0 }
        onDurationChanged: if (win.outMs === 0 || win.outMs > duration) win.outMs = duration
        onPositionChanged: if (playing && win.cut && position >= win.outMs) { pause(); position = win.inMs }   // a set range plays as the cut will look
        function toggle() { if (playing) pause(); else { if (win.cut && (position < win.inMs || position >= win.outMs - 50)) position = win.inMs; play() } }
      }
      readonly property var trackNames: {
        const n = mp.audioTracks ? mp.audioTracks.length : 0, out = [];
        for (let i = 0; i < n; i++) {
          const t = mp.audioTracks[i] ? mp.audioTracks[i].stringValue(MediaMetaData.Title) : "";
          out.push([i, t || ("Track " + (i + 1))]);
        }
        return out;
      }
      function fmt(ms) { const s = Math.max(0, ms) / 1000; return Math.floor(s / 60) + ":" + (s % 60).toFixed(1).padStart(4, "0") }
      function keyCommon(e) {   // keys shared by the window and the fullscreen layer
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) mp.toggle();
        else if (e.key === Qt.Key_F) win.full = !win.full;
        else if (e.key === Qt.Key_Comma) win.seekBy(-5000);
        else if (e.key === Qt.Key_Period) win.seekBy(5000);
        else if (e.key === Qt.Key_I) win.setIn(mp.position);
        else if (e.key === Qt.Key_O) win.setOut(mp.position);
        else return false;
        return true;
      }

      IpcHandler {   // TEMP test hooks (remove)
        target: "cliplibtest"
        function sel(i: int): string { win.pick(i); return win.selPath }
        function best(): void { win.setBest() }
        function cut(a: real, b: real): void { win.inMs = a; win.outMs = b; win.trim() }
        function del(): void { win.del() }
        function play(): void { mp.toggle() }
        function full(on: bool): void { win.full = on }
        function track(i: int): void { mp.trackPick = i }
        function state(): string { return JSON.stringify({ sel: win.selPath, busy: win.busy, n: win.all.length, pos: mp.position, dur: mp.duration, playing: mp.playing, track: mp.activeAudioTrack, err: mp.errorString, cut: win.cut, armed: win.armedDel, full: win.full }) }
      }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
          const cols = grid.cols;
          if (e.key === Qt.Key_Escape) root.shown = false;
          else if (win.keyCommon(e)) {}
          else if (e.key === Qt.Key_Right) win.pick(win.selIdx + 1);
          else if (e.key === Qt.Key_Left) win.pick(win.selIdx - 1);
          else if (e.key === Qt.Key_Down) win.pick(win.selIdx + cols);
          else if (e.key === Qt.Key_Up) win.pick(win.selIdx - cols);
          else if (e.key === Qt.Key_B) win.setBest();
          else if (e.key === Qt.Key_T) win.trim();
          else if (e.key === Qt.Key_Delete) win.del();
          else return;
          e.accepted = true;
        }

        // ---- header
        RowLayout {
          id: head
          anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: win.pad; rightMargin: win.pad; topMargin: Math.round(18 * Theme.geo) }
          spacing: Math.round(12 * Theme.geo)
          UiTitle { text: "Clips" }
          Item { Layout.fillWidth: true }
          UiSegmented {
            visible: win.games.length > 1
            options: [["all", "All"]].concat(win.games.map(g => [g, g]))
            current: win.game
            onPicked: id => { win.game = id; win.pick(0) }
          }
          UiButton { text: "Best"; led: win.bestOnly ? 1 : 0; onClicked: { win.bestOnly = !win.bestOnly; win.pick(0) } }
        }

        // ---- stage: the video at full width (fit inside; black only behind the picture)
        Item {
          id: stage
          anchors { left: parent.left; right: parent.right; top: head.bottom; leftMargin: win.pad; rightMargin: win.pad; topMargin: Math.round(16 * Theme.geo) }
          height: Math.round(Math.min(width * 9 / 16, (keys.height - head.height) * 0.56))
          Rectangle {
            id: screenR
            anchors.centerIn: parent
            width: Math.min(parent.width, Math.round(parent.height * 16 / 9)); height: Math.round(width * 9 / 16)
            radius: Theme.radiusCard; color: "black"; clip: true
            border.width: 1; border.color: Theme.line
            VideoOutput { id: vo; anchors.fill: parent; anchors.margins: 1; fillMode: VideoOutput.PreserveAspectFit }
            Image {   // poster until the clip plays (the video surface is black before the first frame)
              anchors.fill: parent; anchors.margins: 1; fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
              visible: !!win.sel && !mp.playing && mp.position === 0
              source: win.sel && win.sel.th !== "-" ? win.fileUrl(win.sel.th) : ""
            }
            Rectangle {   // paused: outlined play square in the middle (Nothing: outline, no filled disc)
              anchors.centerIn: parent
              visible: !!win.sel && !mp.playing && !win.full
              width: Math.round(64 * Theme.geo); height: Math.round(64 * Theme.geo); radius: Theme.radiusCtl
              color: Qt.rgba(0, 0, 0, 0.45); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.6)
              Icon { anchors.centerIn: parent; name: "play"; color: "white"; font.pixelSize: Theme.tLarge }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { mp.toggle(); keys.forceActiveFocus() }
                        onDoubleClicked: win.full = true }
            UiCaption {
              anchors.centerIn: parent
              visible: !win.sel && !listP.running
              text: win.bestOnly ? "No best clips yet" : "No clips yet"
            }
          }
        }

        // ---- under the picture: name + meta | time, play, fullscreen
        RowLayout {
          id: info
          anchors { left: stage.left; right: stage.right; top: stage.bottom; topMargin: Math.round(14 * Theme.geo) }
          spacing: Math.round(10 * Theme.geo)
          ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            Text { Layout.fillWidth: true; text: win.sel ? win.sel.name : ""; elide: Text.ElideRight
                   color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.tTitle2 }
            UiCaption { text: win.sel ? [win.sel.game, win.sel.when, win.sel.len ? win.sel.len + " s" : ""].concat(win.sel.best ? ["best"] : []).filter(x => x).join(" · ") : "" }
          }
          UiNum { text: win.fmt(mp.position); size: Theme.tTitle2; color: Theme.text }
          UiNum { text: "/ " + win.fmt(mp.duration); size: Theme.tTitle2; color: Theme.dim }
          Item { width: Math.round(6 * Theme.geo) }
          UiIconButton { icon: mp.playing ? "pause" : "play"; enabled: !!win.sel; onClicked: { mp.toggle(); keys.forceActiveFocus() } }
          UiIconButton { icon: "corners-out"; enabled: !!win.sel; onClicked: win.full = true }
        }
        UiTrimBar {
          id: bar
          anchors { left: stage.left; right: stage.right; top: info.bottom; topMargin: Math.round(10 * Theme.geo) }
          duration: mp.duration; position: mp.position; inMs: win.inMs; outMs: win.outMs
          onSeek: ms => mp.position = ms
          onMoveIn: ms => { win.setIn(ms); mp.position = win.inMs }
          onMoveOut: ms => { win.setOut(ms); mp.position = win.outMs }
          onReleased: keys.forceActiveFocus()
        }
        // ---- track + actions
        RowLayout {
          id: acts
          anchors { left: stage.left; right: stage.right; top: bar.bottom; topMargin: Math.round(10 * Theme.geo) }
          spacing: Math.round(8 * Theme.geo)
          UiTextTabs {   // audio track to listen to (the file keeps all of them)
            visible: win.trackNames.length > 1
            options: win.trackNames
            current: mp.trackPick
            onPicked: id => { const p = mp.position, was = mp.playing; mp.trackPick = Number(id); mp.position = p; if (was) mp.play() }
          }
          Item { Layout.fillWidth: true }
          UiCaption { visible: win.cut; text: "Keep " + ((win.outMs - win.inMs) / 1000).toFixed(1) + " s" }
          RowLayout {
            spacing: Math.round(8 * Theme.geo)
            enabled: !!win.sel && win.busy === ""
            opacity: enabled || win.busy !== "" ? 1 : 0.4
            UiButton { text: win.busy === "move" ? "Moving…" : "Best"; led: win.sel && win.sel.best ? 1 : 0; onClicked: win.setBest() }
            UiButton { text: win.busy === "trim" ? "Trimming…" : "Trim"; enabled: win.cut || win.busy === "trim"; opacity: enabled ? 1 : 0.4
                       onClicked: win.trim() }
            UiButton { text: "Folder"; onClicked: Quickshell.execDetached(["nautilus", "--select", win.sel.p]) }
            UiButton { text: "Copy"; onClicked: Quickshell.execDetached(["sh", "-c", "printf '%s\\r\\n' \"$1\" | wl-copy -t text/uri-list", "sh", win.fileUrl(win.sel.p)]) }
            UiButton { text: win.armedDel ? "Sure?" : "Delete"; led: win.armedDel ? 1 : -1; onClicked: win.del() }
          }
        }

        UiDotLine { id: rule; anchors { left: stage.left; right: stage.right; top: acts.bottom; topMargin: Math.round(16 * Theme.geo) } }
        RowLayout {
          id: gridHead
          anchors { left: stage.left; right: stage.right; top: rule.bottom; topMargin: Math.round(10 * Theme.geo) }
          UiCaption { text: (win.bestOnly ? "Best" : win.game === "all" ? "All clips" : win.game) + " · " + win.view.length }
          Item { Layout.fillWidth: true }
          UiCaption { text: win.totalGb.toFixed(1) + " GB" }
        }

        // ---- grid
        GridView {
          id: grid
          anchors { left: stage.left; right: stage.right; top: gridHead.bottom; bottom: parent.bottom; topMargin: Math.round(6 * Theme.geo); bottomMargin: Math.round(8 * Theme.geo) }
          anchors.leftMargin: -6; anchors.rightMargin: -6
          clip: true
          readonly property int cols: Math.max(1, Math.floor(width / 210))
          cellWidth: Math.floor(width / cols); cellHeight: Math.round((cellWidth - 12) * 9 / 16) + 52
          model: win.view
          currentIndex: win.selIdx
          highlightFollowsCurrentItem: false
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
          boundsBehavior: Flickable.StopAtBounds
          delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property bool picked: modelData.p === win.selPath
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle {   // the picture: outline when picked, a brighter edge on hover
              id: pic
              x: 6; y: 6; width: parent.width - Math.round(12 * Theme.geo); height: Math.round(width * 9 / 16)
              radius: Theme.radiusInner; color: Theme.fill; clip: true
              Image { anchors.fill: parent; source: card.modelData.th !== "-" ? win.fileUrl(card.modelData.th) : ""
                      asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop; sourceSize.width: 384
                      opacity: card.picked || cma.containsMouse ? 1 : 0.78
                      Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
              Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"
                          border.width: card.picked ? 2 : 1; border.color: card.picked ? Theme.text : cma.containsMouse ? Theme.edge : "transparent" }
              Rectangle {   // length
                visible: card.modelData.len !== ""
                anchors { right: parent.right; bottom: parent.bottom; margins: Math.round(6 * Theme.geo) }
                width: lenT.implicitWidth + Math.round(8 * Theme.geo); height: lenT.implicitHeight + 2; radius: Theme.radiusCtl
                color: Qt.rgba(0, 0, 0, 0.65)
                Text { id: lenT; anchors.centerIn: parent; text: card.modelData.len + " S"; color: "white"; font.family: Theme.label; font.pixelSize: Theme.tCaption }
              }
              Rectangle {   // best = red LED
                visible: card.modelData.best
                anchors { left: parent.left; top: parent.top; margins: Math.round(8 * Theme.geo) }
                width: Math.round(7 * Theme.geo); height: Math.round(7 * Theme.geo); radius: 3.5; color: Theme.red
              }
            }
            Text {
              anchors { left: pic.left; right: pic.right; top: pic.bottom; topMargin: Math.round(7 * Theme.geo) }
              text: card.modelData.name; elide: Text.ElideRight
              color: card.picked ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.85)
              font.family: Theme.font; font.pixelSize: Theme.tSecond
            }
            UiCaption {
              anchors { left: pic.left; right: pic.right; top: pic.bottom; topMargin: Math.round(24 * Theme.geo) }
              text: (win.game === "all" ? card.modelData.game + " · " : "") + card.modelData.when; elide: Text.ElideRight
            }
            MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { win.selPath = card.modelData.p; keys.forceActiveFocus() }
                        onDoubleClicked: { win.selPath = card.modelData.p; mp.play() } }
          }
        }
      }

      // ---- fullscreen player: own overlay layer on the window's screen; controls show on mouse move, hide after 2.5 s of play
      LazyLoader {
        id: fsLoader
        active: win.full
        PanelWindow {
          id: fs
          property alias out: fvo
          screen: win.screen
          anchors { left: true; right: true; top: true; bottom: true }
          exclusionMode: ExclusionMode.Ignore
          color: "black"
          WlrLayershell.namespace: "lwts-clipfull"
          WlrLayershell.layer: WlrLayer.Overlay
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
          property bool ui: true
          function poke() { ui = true; hideT.restart() }
          Timer { id: hideT; interval: 2500; onTriggered: if (mp.playing) fs.ui = false }
          Connections { target: mp; function onPlayingChanged() { fs.poke() } }

          Item {
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
              fs.poke();
              if (e.key === Qt.Key_Escape) win.full = false;
              else if (win.keyCommon(e)) {}
              else if (e.key === Qt.Key_Right) win.seekBy(5000);
              else if (e.key === Qt.Key_Left) win.seekBy(-5000);
              else return;
              e.accepted = true;
            }
            VideoOutput { id: fvo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit }
            MouseArea {
              anchors.fill: parent; hoverEnabled: true
              cursorShape: fs.ui ? Qt.ArrowCursor : Qt.BlankCursor
              onPositionChanged: fs.poke()
              onClicked: { mp.toggle(); fs.poke() }
              onDoubleClicked: win.full = false
            }
            Rectangle {   // control plate (glass, Nothing)
              anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Math.round(28 * Theme.geo) }
              height: fcol.implicitHeight + Math.round(28 * Theme.geo)
              radius: Theme.radius
              color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)
              border.width: 1; border.color: Theme.glassLine
              opacity: fs.ui || !mp.playing ? 1 : 0
              visible: opacity > 0
              Behavior on opacity { NumberAnimation { duration: Motion.fast } }
              HoverHandler { onHoveredChanged: if (hovered) { fs.ui = true; hideT.stop() } else fs.poke() }
              ColumnLayout {
                id: fcol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Math.round(18 * Theme.geo); rightMargin: Math.round(18 * Theme.geo) }
                spacing: Math.round(10 * Theme.geo)
                RowLayout {
                  spacing: Math.round(10 * Theme.geo)
                  UiIconButton { icon: mp.playing ? "pause" : "play"; onClicked: mp.toggle() }
                  UiNum { text: win.fmt(mp.position); size: Theme.tTitle2 }
                  UiNum { text: "/ " + win.fmt(mp.duration); size: Theme.tTitle2; color: Theme.dim }
                  Text { Layout.fillWidth: true; Layout.leftMargin: Math.round(10 * Theme.geo); text: win.sel ? win.sel.name : ""; elide: Text.ElideRight
                         color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.tTitle3 }
                  UiTextTabs {
                    visible: win.trackNames.length > 1
                    options: win.trackNames
                    current: mp.trackPick
                    onPicked: id => { const p = mp.position, was = mp.playing; mp.trackPick = Number(id); mp.position = p; if (was) mp.play() }
                  }
                  UiIconButton { icon: "corners-in"; onClicked: win.full = false }
                }
                UiTrimBar {
                  Layout.fillWidth: true
                  duration: mp.duration; position: mp.position; inMs: win.inMs; outMs: win.outMs; trim: win.cut
                  onSeek: ms => mp.position = ms
                }
              }
            }
          }
        }
      }
    }
  }
}

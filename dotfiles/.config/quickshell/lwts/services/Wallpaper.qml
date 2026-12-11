// Wallpaper state and control for niri (replaces hyprpaper + next-wallpaper.sh). The single owner of "what is on the
// desktop" is theme.py: `theme.py wallpaper-set <file>` picks the recoloured copy, writes the two state files below and makes
// the theme follow it. This service only watches those files (overlays/WallpaperLayer.qml draws them) and offers set/next/prev.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
  id: root
  readonly property string home: Quickshell.env("HOME")
  readonly property string dir: home + "/Pictures/Wallpapers"
  property string original: ""    // the picked file
  property string shown: ""       // what is drawn: the original or its recoloured copy (video files are drawn as they are)
  property int rev: 0             // +1 on every write of the shown file: the same path may hold a re-rendered picture
  readonly property string source: shown !== "" ? shown : (Theme.data.image || "")
  readonly property bool isVideo: Modules.videoUrl !== "" && /\.(mp4|webm|mkv|mov|avi|gif)$/i.test(source)
  property bool paused: false     // set by shell.qml: game mode / locked / idle -> a video stops, nothing is decoded

  // Per monitor (2026-12-08): ~/.local/state/lwts-wallpaper-outputs.json holds the monitors with their own wallpaper ({name: {orig, shown}}),
  // every other monitor shows the shared one above. set(path, out): out = that monitor only; out "" = the shared one (the per-monitor ones stay,
  // the pickers' live preview); every = all monitors (the per-monitor ones are dropped: "All displays" applied).
  property var outs: ({})
  readonly property var outputNames: Object.keys(Compositor.outputs || {}).sort()
  property string target: ""      // the monitor both pickers (the drawer, Settings > Wallpaper) work on; "" = all
  // "Separate displays" switch (user 2026-12-08): off = one wallpaper everywhere (no monitor chips), on = each monitor its own (chips, no All)
  readonly property bool perOutput: outputNames.length > 1 && Prefs.get("wall_per_output", Object.keys(outs).length > 0) === true
  readonly property string targetOk: perOutput ? (outputNames.indexOf(target) >= 0 ? target : outputNames[0]) : ""
  function setPerOutput(on) {
    Prefs.set("wall_per_output", on);
    if (!on && Object.keys(outs).length) set(original, "", true);   // back to one: the shared wallpaper goes to every monitor
  }
  function origFor(out) { return out && outs[out] ? outs[out].orig : original }
  function shownFor(out) { return out && outs[out] && outs[out].shown ? outs[out].shown : source }
  function set(path, out, every) {
    if (!path) return;
    Quickshell.execDetached(["env", "THEME_QUIET=1", "python3", home + "/.config/themes/theme.py", "wallpaper-set", path]
                            .concat(out ? ["--output", out] : every ? ["--all"] : []));
  }
  function unset(out) { if (out) Quickshell.execDetached(["python3", home + "/.config/themes/theme.py", "wallpaper-unset", "--output", out]) }
  // Add pictures: a file chooser (zenity, as the notes' image picker), the files are copied into ~/Pictures/Wallpapers (never moved,
  // an existing name is kept: cp -n), the first one is put on the target monitor. `adding` keeps the drawer open while the chooser has focus.
  property bool adding: false
  function addFiles() { if (!addP.running) { adding = true; addP.running = true } }
  Process {
    id: addP
    command: ["sh", "-c", 'mkdir -p "$1" && f=$(zenity --file-selection --multiple --separator="\n" --title="Add wallpapers" --file-filter="Pictures | *.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG *.WEBP" --file-filter="Videos | *.mp4 *.webm") || exit 0; printf "%s\n" "$f" | while IFS= read -r x; do [ -f "$x" ] || continue; cp -n -- "$x" "$1/" && printf "%s\n" "$1/${x##*/}"; done', "sh", root.dir]
    stdout: StdioCollector { onStreamFinished: { const f = text.split("\n").filter(x => x); if (f.length) root.set(f[0], root.targetOk, root.targetOk === "") } }
    onRunningChanged: if (!running) root.adding = false
  }
  function openFolder() { Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && exec xdg-open "$1"', "sh", dir]) }
  // next / prev through ~/Pictures/Wallpapers (same order as the old script: sorted names), wraps around
  property int _dir: 1
  function step(d) { _dir = d; list.running = true }
  function next() { step(1) }
  function prev() { step(-1) }
  Process {
    id: list
    command: ["sh", "-c", "find \"$1\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' \\) | sort", "sh", root.dir]
    stdout: StdioCollector {
      onStreamFinished: {
        const files = text.split("\n").filter(x => x);
        if (!files.length) return;
        const i = files.indexOf(root.original);
        root.set(files[(i + root._dir + files.length) % files.length]);
      }
    }
  }

  // Stills are drawn by awww-daemon (a separate process, started by niri), not by the shell: the shell only tells it what to show.
  // The daemon keeps the last picture, so a shell restart needs no redraw (first call uses no transition, and skips an output
  // whose `awww query` line already shows this exact file: no decode + upload of a 5K JPEG on every shell start; D123).
  property bool _first: true
  // Debounced: at start `source` is first the theme's original (the state file is not read yet), then the shown copy; two awww calls
  // raced and the original could finish last. One call, for the latest source, 200 ms after the last change.
  function push() { pushTimer.restart() }
  Timer { id: pushTimer; interval: root._first ? 200 : 60; onTriggered: root.doPush() }   // 200 only for the start race; later changes (picker preview) go out after 60 ms
  function doPush() {
    if (isVideo || source === "") { _lastBy = ({}); return }   // a video covers it: the still goes back everywhere afterwards
    const tr = _first ? "none" : "fade";
    _first = false;
    // one call per output with that output's own refresh rate as the transition fps (awww defaults to 30): smooth on every screen, whatever its Hz
    // args: triples output, fps, picture (each monitor its own picture: outs[name] or the shared one); a monitor already showing it is skipped
    // only the monitors whose picture changed (a pick for DP-2 must not fade HDMI-A-1 again); a re-render of the same path (rev) goes everywhere
    const names = Object.keys(Compositor.outputs), last = _lastBy, now = ({});
    const specs = [].concat.apply([], names.map(n => { const o = Compositor.outputs[n], m = o && o.modes ? o.modes[o.current_mode] : null, src = shownFor(n);
                                                       now[n] = src;
                                                       return tr === "none" || _revPush || last[n] !== src ? [n, String(m ? Math.min(240, Math.max(30, Math.round(m.refresh_rate / 1000))) : 60), src] : [] }));
    if (names.length === 0) specs.push("", "60", source);   // outputs not known yet: all outputs, 60 fps
    _lastBy = names.length ? now : ({}); _revPush = false;
    if (specs.length === 0) return;
    Quickshell.execDetached(["sh", "-c", 'tr=$1; shift; q=; [ "$tr" = none ] && q=$(awww query 2>/dev/null); while [ $# -ge 3 ]; do o=$1; f=$2; src=$3; shift 3; ( [ -n "$o" ] && printf \'%s\\n\' "$q" | awk -v o=": $o: " -v t="currently displaying: image: $src" \'index($0, o) == 1 && substr($0, length($0) - length(t) + 1) == t { f = 1 } END { exit !f }\' && exit; for i in 1 2 3 4 5 6 7 8; do awww img "$src" ${o:+--outputs "$o"} --transition-type "$tr" --transition-duration 0.45 --transition-fps "$f" && exit; sleep 0.5; done ) & done; wait', "sh", tr].concat(specs));
  }
  property var _lastBy: ({})
  property bool _revPush: false   // the same path re-rendered: push even if the paths did not change
  onSourceChanged: push()
  onRevChanged: { _revPush = true; push() }
  onOutsChanged: push()
  onIsVideoChanged: push()   // video off -> show the still again
  Connections { target: Compositor; function onOutputsChanged() { root.push() } }   // a monitor plugged in gets its picture (only new / changed ones are sent)
  // Overview backdrop: a second awww-daemon (namespace "backdrop", niri puts it behind the workspaces). One FIXED dithered picture per theme and screen
  // size (~/.local/share/lwts/backdrops/, themes/backdrop.py --pregen writes them all), so only the theme / mode / style matter, never the wallpaper.
  readonly property var _bd: [Theme.c("surface", ""), Theme.c("primary", ""), Session.dark, Prefs.get("backdrop_style", "gradient")]
  // while the picker drawer is open (previews run through many themes) the backdrop is not switched: once, for the final choice, when the drawer closes
  property bool bdHold: false
  property bool _bdPending: false
  onBdHoldChanged: if (!bdHold && _bdPending) { _bdPending = false; bdTimer.restart() }
  on_BdChanged: bdTimer.restart()
  Timer {
    id: bdTimer
    interval: 700
    onTriggered: {
      if (root.bdHold) { root._bdPending = true; return }
      const c = x => String(x), s = c(Theme.c("surface", "#282828"));
      const py = root.home + "/.config/themes/backdrop.py";
      if (Prefs.get("backdrop_style", "gradient") === "off") Quickshell.execDetached(["python3", py, "--off", s]);
      else Quickshell.execDetached(["python3", py, "--current"]);
    }
  }
  FileView {
    path: root.home + "/.local/state/lwts-wallpaper-shown"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: { const t = text().trim(); if (t === root.shown) root.rev++; else root.shown = t }
  }
  FileView {
    path: root.home + "/.local/state/lwts-wallpaper-outputs.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: { try { const d = JSON.parse(text() || "{}"); root.outs = d && typeof d === "object" ? d : ({}) } catch (e) { root.outs = ({}) } }
    onLoadFailed: root.outs = ({})
  }
  FileView {
    path: root.home + "/.local/state/lwts-wallpaper"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.original = text().trim()
  }

  IpcHandler {
    target: "wallpaper"
    function set(path: string): void { root.set(path, "", true) }
    function setOn(path: string, output: string): void { root.set(path, output) }
    function unset(output: string): void { root.unset(output) }
    function target(output: string): void { root.target = output }
    function next(): void { root.next() }
    function prev(): void { root.prev() }
    function current(): string { return root.source }
  }
}

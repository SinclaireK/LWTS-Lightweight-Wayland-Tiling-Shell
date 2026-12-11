// Display modes for a second monitor, like Windows Win+P / Fn+F7 and macOS "Use as":
//   main     - only the main display (the other one off)
//   duplicate - both on, the other one shows the main one (wl-mirror fullscreen on it; niri has no built-in mirroring,
//               see ~/Documents/AI/tasks/niri-fork.md: the fork will replace the one spawn below). Best fit, like Windows: both
//               displays switch to their largest common resolution (best refresh each) for the time of the mirror, 1:1 sharp
//   duplicate-native - the same mirror, each display keeps its own resolution (macOS way: scaled, a bit soft); only from "Use as"
//   extend   - both on, separate (the normal state)
//   second   - only the other display (the main one off)
// Kept in settings.toml (`display_mode`, `dsp_<OUT>_off` -> NiriConf writes `off`), so it survives a niri config reload and a login.
// A mode that turns a display off asks Keep / Revert (Look.confirmChange): no black screen if the other one is not really there.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

Singleton {
  id: root
  readonly property var outs: System.monitors
  // the saved main monitor only while it is connected (a laptop away from its external screen falls back to the built-in one)
  readonly property string main: {
    const pm = String(Prefs.get("primary_monitor", "") || "");
    if (pm !== "" && outs.some(m => m.name === pm)) return pm;
    return (outs.find(m => m.x === 0 && m.y === 0) || outs[0] || {}).name || "";
  }
  readonly property string second: (outs.find(m => m.name !== main) || {}).name || ""
  readonly property bool hasSecond: second !== ""
  readonly property string mode: hasSecond ? String(Prefs.get("display_mode", "extend")) : "extend"
  // id, label, icon
  readonly property var modes: [["extend", "Extend", "arrows-out-line-horizontal"], ["duplicate", "Mirror · best fit", "copy"],
                                ["main", "Main only", "monitor"], ["second", "Second only", "monitor"]]   // next() cycles these
  property bool picker: false   // the Super+P / Fn+F7 / tile picker (Service.qml draws it)
  readonly property var allModes: modes.concat([["duplicate-native", "Mirror · native", "copy"]])
  // largest resolution both displays have (aspect of the second preferred), with the best refresh of each at it
  function parseModes(m) { return (m.modes || []).map(x => { const r = x.match(/^(\d+)x(\d+)@([\d.]+)/); return r ? { w: +r[1], h: +r[2], hz: +r[3], s: x } : null }).filter(x => x) }
  readonly property var common: {
    const a = outs.find(m => m.name === main), b = outs.find(m => m.name === second); if (!a || !b) return null;
    const pa = parseModes(a), pb = parseModes(b), asp = b.width / Math.max(1, b.height);
    const both = pa.filter(x => pb.some(y => y.w === x.w && y.h === x.h));
    if (!both.length) return null;
    both.sort((x, y) => (Math.abs(y.w / y.h - asp) < 0.01) - (Math.abs(x.w / x.h - asp) < 0.01) || y.w * y.h - x.w * x.h);
    const w = both[0].w, h = both[0].h, best = l => l.filter(x => x.w === w && x.h === h).sort((x, y) => y.hz - x.hz)[0].s;
    return { w, h, main: best(pa), second: best(pb) };
  }
  function label(m) { return (allModes.find(x => x[0] === m) || ["", ""])[1] }
  function key(n) { return "dsp_" + n.replace(/-/g, "_") + "_off" }
  function okey(n) { return "dsp_" + n.replace(/-/g, "_") + "_mode_override" }
  function cur(n) { return String(Prefs.get("dsp_" + n.replace(/-/g, "_") + "_mode", "")) }

  function set(m, noConfirm) {
    if (!hasSecond || !allModes.some(x => x[0] === m)) return;
    const prev = mode, o = { display_mode: m }, c = m === "duplicate" ? common : null;
    o[key(main)] = m === "second"; o[key(second)] = m === "main";
    o[okey(main)] = c && c.main !== cur(main) ? c.main : ""; o[okey(second)] = c && c.second !== cur(second) ? c.second : "";   // best fit only while duplicating
    Prefs.setMany(o); NiriConf.apply();
    syncMirror(m);
    if (!noConfirm && (m === "main" || m === "second") && prev !== m) Look.confirmChange(label(m), () => root.set(prev, true), m === "main" ? main : second);   // the dialog on the display that stays on
  }
  function next() { const ids = modes.map(x => x[0]); set(ids[(ids.indexOf(mode) + 1) % ids.length]) }

  // duplicate: wl-mirror shows the main display fullscreen on the other one (cursor included)
  function syncMirror(m) {
    if (m === "duplicate" || m === "duplicate-native") { mirror.running = false; mirrorStart.restart() }   // after a mode change the capture size changes: start fresh
    else { mirrorStart.stop(); mirror.running = false }
  }
  Timer { id: mirrorStart; interval: 900; onTriggered: { mirror.command = ["wl-mirror", "--fullscreen-output", root.second, root.main]; mirror.running = true } }   // after niri turned the display on
  Process {
    id: mirror
    onExited: if (root.mode.indexOf("duplicate") === 0) respawn.restart()   // closed by hand or crashed: back after a moment while the mode stays
  }
  Timer { id: respawn; interval: 2000; onTriggered: if (root.mode.indexOf("duplicate") === 0 && !mirror.running) mirrorStart.restart() }
  // the other display unplugged while it was the only one on: turn the main one back on (never leave no output)
  onHasSecondChanged: if (!hasSecond && (Prefs.get(key(main), false) === true)) { const o = { display_mode: "extend" }; o[key(main)] = false; Prefs.setMany(o); NiriConf.apply() }
  // at shell start, once niri has listed the outputs: re-apply Duplicate (its best-fit modes) or just start the mirror
  property bool started: false
  onOutsChanged: if (!started && hasSecond) { started = true; if (mode === "duplicate") set("duplicate", true); else syncMirror(mode) }
}

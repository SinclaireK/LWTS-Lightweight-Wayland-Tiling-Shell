// Screen backlight (laptop): brightnessctl through logind, no `video` group needed.
// Desktop (no backlight): external monitors over DDC/CI through ~/.local/bin/mon-brightness (one master value, per-monitor trims), if present.
// Every change goes through here (Quick settings bar, `qs -c lwts ipc call brightness up|down`), so no polling.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
  id: root
  property string device: ""
  property real value: 0          // 0..1
  property bool ddc: false        // no backlight, mon-brightness found: device = "ddc"
  readonly property bool available: device !== ""
  readonly property real floor: ddc ? 0.15 : 0.01   // 0% is a black screen on most panels; mon-brightness keeps >= 15
  readonly property string ddcBin: Quickshell.env("HOME") + "/.local/bin/mon-brightness"
  function reapply() { if (ddc) { ddcWant = ["apply"]; ddcKick() } }   // per-monitor trim changed: re-send the same master value

  function set(v) {
    if (!available) return;
    value = Math.max(floor, Math.min(1, v));
    pending = true; if (!apply.running) apply.start();
    OsdState.brightness = value; OsdState.pop("brightness");
  }
  function step(d) { set(Math.round((value + d) * 20) / 20) }
  function refresh() { if (ddc) ddcRead.running = true; else if (available) read.running = true }

  property bool pending: false
  Timer {   // a slider drag fires many moves: one brightnessctl per 40 ms (DDC is slow, ~1 s: 250 ms and never two at once)
    id: apply; interval: root.ddc ? 250 : 40
    onTriggered: {
      root.pending = false;
      if (root.ddc) { root.ddcWant = ["set", String(Math.round(root.value * 100)), "quiet"]; root.ddcKick() }
      else Quickshell.execDetached(["brightnessctl", "-q", "-d", root.device, "set", Math.round(root.value * 100) + "%"])
    }
  }
  property var ddcWant: null
  function ddcKick() { if (!ddcRun.running && ddcWant) { ddcRun.command = [ddcBin].concat(ddcWant); ddcWant = null; ddcRun.running = true } }
  Process { id: ddcRun; onExited: root.ddcKick() }   // the newest wanted value goes next
  Process {   // no backlight: the DDC master value (prints a number; fails when the script is missing)
    id: ddcRead
    command: [root.ddcBin, "getn"]
    stdout: StdioCollector {
      onStreamFinished: { const p = parseInt(text.trim()); if (!isNaN(p)) { root.ddc = true; root.device = "ddc"; if (!root.pending) root.value = p / 100 } }
    }
  }
  Process {   // brightnessctl -m: name,class,current,percent%,max
    id: read
    running: true
    command: ["brightnessctl", "-m", "-c", "backlight"]
    stdout: StdioCollector {
      onStreamFinished: {
        const f = text.trim().split("\n")[0].split(","), p = parseInt(f[3] || "");
        if (f[0] && !isNaN(p)) { root.device = f[0]; if (!root.pending) root.value = p / 100 }
        else ddcRead.running = true;
      }
    }
  }
}

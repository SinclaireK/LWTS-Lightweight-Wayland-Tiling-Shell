// Autosort: talks to the lwts-autosort daemon (Rust, ~/.local/bin/lwts-autosort; source ~/.local/share/lwts/src/autosort).
// The daemon watches the ROOT of Downloads / Pictures / Documents with inotify and moves finished files into subfolders by the rules in
// ~/.config/lwts/autosort.toml. It owns that file; the UI sends it short commands (protocol: ~/Projects/LWTS/ai/autosort-plan.md).
// Started from shell.qml (Autosort.start()). Silent on purpose (no toasts): moves show up in Settings > Auto-sort with Undo.
// Daemon stdin closes when the shell dies, so it never outlives the shell. Restarts after a crash (every 5 s at most).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  property bool started: false
  readonly property bool alive: proc.running
  property bool enabled: true
  property var roots: []       // [{path, base, on}]
  property var rules: []       // [{root, to, name[], ext[], min_mb, max_mb, nexus}]
  property var recent: []      // newest first: {id, kind: moved|dup, name, root, to_dir, to, from, t, undone}
  property var plan: []        // preview of "Sort existing files": [{root, name, to_dir, rule, size}]
  property int planN: -1       // -1 = no preview yet
  property string error: ""
  property string info: ""     // last result line ("Sorted 4 files")
  readonly property string bin: Quickshell.env("LWTS_AUTOSORT") || (Quickshell.env("HOME") + "/.local/bin/lwts-autosort")

  function start() { if (!started) { started = true; proc.running = true } }
  function send(line) { if (proc.running) proc.write(line + "\n") }
  function setEnabled(on) { send("enable " + (on ? 1 : 0)) }
  function setRoot(i, on) { send("root_on " + i + "\t" + (on ? 1 : 0)) }
  function delRule(i) { send("rule_del " + i) }
  function moveRule(i, d) { send("rule_move " + i + "\t" + d) }
  function addRule(root, to, names, exts, minMb, maxMb, nexus) { send("rule_set -1\t" + root + "\t" + to + "\t" + names.join("|") + "\t" + exts.join("|") + "\t" + (minMb || 0) + "\t" + (maxMb || 0) + "\t" + (nexus ? 1 : 0)) }
  function undo(id) { send("undo " + id) }
  function preview() { planN = -1; plan = []; info = ""; send("plan") }
  function sortNow() { info = ""; send("sort") }
  function reload() { send("reload") }
  function openLog() { Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/.local/state/lwts/autosort.log"]) }
  function openConfig() { Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/.config/lwts/autosort.toml"]) }

  // one line of the rule as people read it: "pdf, docx > Study", "Nexus names > FO4"
  function ruleText(r) {
    const w = []
    if (r.nexus) w.push("Nexus names")
    if (r.name.length) w.push(r.name.join(" "))
    if (r.ext.length) w.push("." + r.ext.join(" ."))
    if (r.min_mb > 0) w.push("over " + r.min_mb + " MB")
    if (r.max_mb > 0) w.push("under " + r.max_mb + " MB")
    return w.join(", ")
  }
  function undoable(id) { return root.recent.some(m => m.id === id && !m.undone) }

  function handle(line) {
    let e; try { e = JSON.parse(line) } catch (x) { return }
    if (e.ev === "config") { enabled = e.enabled; roots = e.roots; rules = e.rules }
    else if (e.ev === "moved" || e.ev === "dup") { recent = [{ id: e.id, kind: e.ev, name: e.name, root: e.root, to_dir: e.to_dir, to: e.to, from: e.from, t: e.t, undone: false }].concat(recent).slice(0, 20); error = "" }
    else if (e.ev === "undone") { recent = recent.map(m => m.id === e.id ? Object.assign({}, m, { undone: true }) : m) }
    else if (e.ev === "plan") { plan = plan.concat([e]) }
    else if (e.ev === "plan_end") { planN = e.n }
    else if (e.ev === "sort_end") { info = e.n > 0 ? "Sorted " + e.n + (e.n === 1 ? " file" : " files") : "Nothing to sort"; planN = -1; plan = [] }
    else if (e.ev === "error") { error = e.msg }
  }

  Process {
    id: proc
    command: [root.bin]
    stdinEnabled: true
    stdout: SplitParser { onRead: line => root.handle(line) }
    onExited: (code, status) => { if (root.started) retry.restart() }
  }
  Timer { id: retry; interval: 5000; onTriggered: if (root.started && !proc.running) proc.running = true }
}

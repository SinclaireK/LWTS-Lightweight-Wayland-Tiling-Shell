// The curtain: one black veil over every screen, so the picture never snaps on or off. Session start (black -> lock or desktop),
// sleep / wake, idle screen off / on, power off / reboot / logout. close(why, then): the dock sinks, the bar rises away, the veil
// darkens, then `then` runs. open(delay): the veil melts, then the bar slides in and the dock rises (if the screen is locked: at unlock).
// Drawn by overlays/CurtainLayer.qml (Overlay layer, above fullscreen games) and, while the session is locked (the compositor shows only
// the lock surfaces then), inside overlays/LockScreen.qml. `lwts restart` / reload: no curtain (the marker below survives them).
// Callers: services/LockTriggers.qml (boot lock, logind sleep / shutdown), services/IdleManager.qml (screen off), services/Session.qml (logout).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
  id: root
  property real k: 0                // 0 = clear, 1 = black
  property bool assembled: true     // the bar and the dock are in place
  property string why: ""           // what holds the curtain closed: boot | sleep | screen | power; "" = open / opening
  property var then: null           // runs once the veil is fully black
  readonly property int inMs: Motion.fit(400 * Motion.slowmo)
  readonly property int outMs: Motion.fit(300 * Motion.slowmo)
  // a monitor shows a picture only 1-3 s after resume / power-on / niri's modeset, and nothing tells us when: wait, then fade slower
  // (settings.toml curtain_wake_delay / curtain_wake_ms; 900 ms was too short on DP-2: the lock just appeared, user 2026-11-28)
  readonly property int wakeDelay: Number(Prefs.get("curtain_wake_delay", 1800))
  readonly property int wakeMs: Motion.fit(Number(Prefs.get("curtain_wake_ms", 700)) * Motion.slowmo)

  // the bar and the dock, read by bar/Bar.qml and overlays/Dock.qml: in = bar first, dock 80 ms later; out = the reverse
  property real barK: assembled ? 1 : 0
  property real dockK: assembled ? 1 : 0
  Behavior on barK { SequentialAnimation {
    PauseAnimation { duration: Motion.off || root.assembled ? 0 : 80 }
    NumberAnimation { duration: Motion.slow; easing.type: Motion.type; easing.bezierCurve: Motion.emphasized }
  } }
  Behavior on dockK { SequentialAnimation {
    PauseAnimation { duration: Motion.off || !root.assembled ? 0 : 80 }
    NumberAnimation { duration: Motion.slow; easing.type: Motion.type; easing.bezierCurve: Motion.emphasized }
  } }

  NumberAnimation {
    id: fade; target: root; property: "k"; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve
    onFinished: if (root.k === 1) root.runThen()
  }
  function runThen() { const f = root.then; root.then = null; if (f) f() }
  function fadeTo(v, ms) { fade.stop(); if (ms <= 0) { k = v; if (v === 1) runThen(); return } fade.from = k; fade.to = v; fade.duration = Math.round(ms * Math.abs(v - k)); if (fade.duration === 0) { k = v; if (v === 1) runThen(); return } fade.start() }

  function close(reason, after) {
    openT.stop(); assembleT.stop()
    why = reason || "power"; then = after || null
    assembled = false
    darkT.interval = Motion.off || k > 0 ? 1 : 120   // let the dock and the bar start leaving first
    darkT.restart()
  }
  function open(delay, ms) {   // ms: fade length (default inMs; wakes use wakeMs)
    darkT.stop(); then = null; why = ""
    openMs = ms > 0 ? ms : inMs
    openT.interval = Math.max(1, delay || 0); openT.restart()
  }
  property int openMs: 400
  Timer { id: darkT; onTriggered: root.fadeTo(1, root.outMs) }
  Timer { id: openT; onTriggered: { root.fadeTo(0, root.openMs); if (!Lock.want) assembleT.restart() } }
  Timer { id: assembleT; interval: Motion.off ? 1 : 150; onTriggered: root.assembled = true }
  // a lock that ends after a dark spell (boot, sleep, screen off) brings the bar and the dock back with the unlock fold
  // (after the unlock veil of overlays/LockFade.qml is gone: it sits above the bar and hid the slide-in, user 2026-11-28)
  property bool assembleAfterVeil: false
  Connections { target: Lock
    function onWantChanged() { if (!Lock.want && !root.assembled && root.why === "") { if (Lock.veil) root.assembleAfterVeil = true; else root.assembled = true } }
    function onVeilChanged() { if (!Lock.veil && root.assembleAfterVeil) { root.assembleAfterVeil = false; if (root.why === "") root.assembled = true } }
  }

  // ---- session start: a fresh session (no marker in $XDG_RUNTIME_DIR, wiped at logout / reboot) starts black
  FileView { id: mark; path: Quickshell.env("XDG_RUNTIME_DIR") + "/lwts-curtain"; blockAllReads: true; printErrors: false }
  Process { id: writeMark; command: ["sh", "-c", "echo 1 > \"$XDG_RUNTIME_DIR/lwts-curtain\""] }
  Component.onCompleted: {
    if (mark.text().trim() === "" && !Motion.off) { k = 1; assembled = false; why = "boot"; bootT.start() }
    writeMark.running = true
  }
  // LockTriggers locks the fresh session ~0.8 s in; the lock surface then fades in from black. No boot lock: just open.
  Timer { id: bootT; interval: 1400; onTriggered: if (root.why === "boot" && !Lock.want) root.open(400, root.wakeMs) }
  Connections { target: Lock; function onLockedChanged() { if (Lock.locked && root.why === "boot") root.open(root.wakeDelay, root.wakeMs) } }   // niri's modeset at login also blanks the monitor for a moment

  // ---- never leave a black screen behind: boot that never opened, a shutdown / logout that did not happen
  Timer { running: root.why === "boot"; interval: 6000; onTriggered: root.open(0) }
  Timer { running: root.why === "power"; interval: 15000; onTriggered: root.open(0) }

  IpcHandler {   // `qs -c lwts ipc call curtain intro` replays the session start without the lock; close / open by hand for tests
    target: "curtain"
    function intro(): void { root.close("test", () => root.open(300)) }
    function close(): void { root.close("test", null) }
    function open(): void { root.open(0) }
  }
}

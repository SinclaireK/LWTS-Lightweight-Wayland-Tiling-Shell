// When the screen must be locked without anyone asking: (1) the session start (greetd autologin has no password), (2) every suspend,
// whoever asked for it (power menu, lid, systemctl, idle). Screen-off lock lives in IdleManager. Resume needs nothing: the lock is already up.
// Boot: a marker in $XDG_RUNTIME_DIR (wiped at logout / reboot) tells a fresh session from a shell restart (`lwts restart` must not lock).
// Sleep / shutdown: a logind "delay" inhibitor is held while awake; on PrepareForSleep(true) the curtain fades out (services/Curtain.qml), the lock is raised, then the inhibitor is released so
// the machine really sleeps only after the lock surface exists (max 5 s, InhibitDelayMaxSec). A new one is taken after resume.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

Scope {
  id: root
  property bool sleeping: false

  // ---- session start
  Process {
    id: boot
    running: true
    command: ["sh", "-c", "f=\"$XDG_RUNTIME_DIR/lwts-session-locked\"; if [ -e \"$f\" ]; then echo no; else : > \"$f\"; echo yes; fi"]
    stdout: StdioCollector { onStreamFinished: if (text.trim() === "yes" && Prefs.get("lock_on_start", true) !== false) bootDelay.start() }
  }
  Timer { id: bootDelay; interval: 800; onTriggered: Lock.lock(true) }   // let the screens appear first

  // ---- sleep
  Process {
    id: inhibitor
    running: true
    command: ["systemd-inhibit", "--what=sleep:shutdown", "--who=LWTS", "--why=Lock the screen and fade out before sleep / power off", "--mode=delay", "sleep", "infinity"]
  }
  Process {
    id: watch
    running: true
    command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
    stdout: SplitParser {
      onRead: line => {
        if (line.indexOf(".PrepareForShutdown (") >= 0) {   // power off / reboot, whoever asked (power menu, timer, terminal): fade to black, then let go
          if (line.indexOf("(true") >= 0) { Curtain.close("power", () => { release.stop(); inhibitor.running = false }); release.start() }
          else if (line.indexOf("(false") >= 0) { release.stop(); inhibitor.running = true; Curtain.open(0) }   // cancelled
          return
        }
        if (line.indexOf("PrepareForSleep") < 0) return
        if (line.indexOf("(true") >= 0) {
          root.sleeping = true
          const lockIt = Prefs.get("lock_on_sleep", true) !== false
          Curtain.close("sleep", () => { if (lockIt) Lock.lock(true); else { release.stop(); inhibitor.running = false } })   // fade out, then lock in the dark
          release.start()
        } else if (line.indexOf("(false") >= 0) {
          root.sleeping = false
          release.stop(); inhibitor.running = true
          Curtain.open(Curtain.wakeDelay, Curtain.wakeMs)   // the lock surface fades in from black once the monitors show a picture
        }
      }
    }
  }
  // let go once the lock really engaged (or after 3 s: never block suspend on a failed lock)
  Timer { id: release; interval: 3000; onTriggered: inhibitor.running = false }
  Connections { target: Lock; function onLockedChanged() { if (Lock.locked && root.sleeping) { release.stop(); inhibitor.running = false } } }
}

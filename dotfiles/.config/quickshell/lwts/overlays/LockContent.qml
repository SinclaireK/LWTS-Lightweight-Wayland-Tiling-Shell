// What the lock screen shows (clock, password field, Caps Lock warning, player), shaped by the lock_* keys of Settings -> Appearance -> Lock screen.
// LockScreen.qml owns PAM and the session lock; this file only draws and reports the typed password through submit().
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import qs.core
import qs.services
import qs.widgets

Item {
  id: c
  property string error: ""
  property bool busy: false
  property int shake: 0
  property bool success: false      // the password was right: the dots fill up one by one, then LockScreen unlocks
  property int held: 0              // dots lit when Enter was pressed (the field is cleared at once)
  property real fillV: 0
  property bool ui: true            // draw the lock (the main monitor); the others keep only the hidden input
  onTypedChanged: if (typed !== "") held = typed.length   // also on the monitor that does not get the keys
  property alias typed: pw.text     // the typed password, shared between monitors by LockScreen
  signal submit(string pw)

  function opt(map, key, def) { const v = map[Prefs.get(key, def)]; return v === undefined ? map[def] : v }
  readonly property real k: opt({ small: 0.75, normal: 1, large: 1.35 }, "lock_scale", "normal")
  readonly property real fieldW: opt({ narrow: 220, normal: 280, wide: 360 }, "lock_input", "normal")
  readonly property string timeFmt: Prefs.get("lock_hour12", false) === true ? "h:mm" : "hh:mm"
  readonly property string dateFmt: opt({ "10 Oct": "d MMM", "10.10": "dd.MM", Saturday: "dddd", none: "" }, "lock_date", "10 Oct")
  readonly property bool showLayout: Prefs.get("lock_layout", true) !== false
  readonly property bool showBattery: Prefs.get("lock_battery", true) !== false
  readonly property var bat: UPower.displayDevice
  readonly property string hint: error !== "" ? error : (busy ? "Checking…" : Prefs.get("lock_hint", "Password"))
  property bool caps: false        // Caps Lock LED (any keyboard), read only while the lock is drawn

  onSuccessChanged: if (success) { fillV = Math.min(held, track0) / track0; fillAnim.restart() }
  property int track0: 20           // set by the stage from the real track
  NumberAnimation { id: fillAnim; target: c; property: "fillV"; to: 1; duration: Motion.off ? 0 : Math.round(c.fillMs); easing.type: Easing.Linear }
  readonly property real fillMs: 260 * Lock.anim * Motion.slowmo

  SystemClock { id: clock; precision: SystemClock.Minutes }
  Process { id: capsRead; command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness 2>/dev/null"]
            stdout: StdioCollector { onStreamFinished: c.caps = text.split("\n").some(x => x.trim() !== "" && x.trim() !== "0") } }
  Timer { interval: 400; repeat: true; triggeredOnStart: true; running: c.ui && c.visible; onTriggered: if (!capsRead.running) capsRead.running = true }

  // the real input: invisible, always focused (a lock screen must never lose the keyboard); the plate only draws bullets
  TextInput {
    id: pw
    width: 1; height: 1; opacity: 0
    echoMode: TextInput.Password
    enabled: !c.busy && !c.success
    focus: true
    Component.onCompleted: forceActiveFocus()
    onVisibleChanged: if (visible) forceActiveFocus()
    Keys.onReturnPressed: { c.submit(text); text = "" }
    Keys.onEnterPressed: { c.submit(text); text = "" }
    Keys.onEscapePressed: text = ""
    Connections { target: c; function onShakeChanged() { pw.text = ""; pw.forceActiveFocus() } }
  }
  Timer { interval: 300; repeat: true; running: c.visible && !pw.activeFocus; onTriggered: pw.forceActiveFocus() }   // lost it: take it back

  // ---- Nothing look: hero dot clock, dotted rules, the password as a row of dots, mono caps statuses. Sizes scale with lock_scale.
  readonly property string userName: Prefs.get("lock_user", true) === true ? (Quickshell.env("USER") || "").toUpperCase() : ""
  readonly property bool hasBat: showBattery && !!bat && bat.isLaptopBattery
  readonly property var player: MediaPick.player
  function fmt(sec) { sec = Math.max(0, Math.floor(sec)); return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0") }

  Component {
    id: lwts
    Item {
      id: stage
      readonly property int cap: Math.round(Theme.tBody * c.k)
      readonly property real w: Math.max(timeLine.width, 320)   // the one column everything under the clock is as wide as: the clock

      // top strip: state on the left, layout / battery on the right (mono caps, one red dot = unread)
      Row {
        anchors { left: parent.left; top: parent.top; margins: Math.round(28 * c.k) }
        spacing: Math.round(10 * Theme.geo)
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: c.error !== "" ? Theme.red : Theme.text; opacity: c.error !== "" || c.busy ? 1 : 0.5 }
        UiCaption { anchors.verticalCenter: parent.verticalCenter; text: "Locked"; color: Theme.text; font.pixelSize: stage.cap }
        Rectangle { visible: Notifs.unread > 0; anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.red }
        UiCaption { visible: Notifs.unread > 0; anchors.verticalCenter: parent.verticalCenter; text: Notifs.unread + " new"; font.pixelSize: stage.cap }
      }
      Row {
        anchors { right: parent.right; top: parent.top; margins: Math.round(28 * c.k) }
        spacing: Math.round(16 * Theme.geo)
        UiCaption { visible: c.caps; anchors.verticalCenter: parent.verticalCenter; text: "Caps lock"; color: Theme.red; font.pixelSize: stage.cap }
        UiCaption { visible: c.showLayout && Keyboard.name !== ""; anchors.verticalCenter: parent.verticalCenter; text: Keyboard.name; font.pixelSize: stage.cap }
        Row {
          visible: c.hasBat; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(8 * Theme.geo)
          DotMeter { anchors.verticalCenter: parent.verticalCenter; count: 5; dotSize: 4; gap: 2; value: c.hasBat ? c.bat.percentage : 0; litColor: c.hasBat && c.bat.percentage < 0.15 ? Theme.red : Theme.text }
          UiCaption { anchors.verticalCenter: parent.verticalCenter; text: c.hasBat ? Math.round(c.bat.percentage * 100) + "%" : ""; font.pixelSize: stage.cap }
        }
      }

      Column {
        anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(parent.height * 0.47 - height / 2)
        spacing: Math.round(22 * c.k)
        Column {   // hero: the time, the date under it on one dotted rule
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Math.round(14 * c.k)
          UiNum {
            id: timeLine
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(clock.date, c.timeFmt)
            size: Math.round(220 * c.k * Theme.scale)
          }
          UiDotLine { width: timeLine.width; anchors.horizontalCenter: parent.horizontalCenter }
          Item {
            width: timeLine.width; height: dateCap.height; anchors.horizontalCenter: parent.horizontalCenter
            UiCaption { id: dateCap; anchors.left: parent.left; text: c.dateFmt === "" ? "" : Qt.formatDate(clock.date, "dddd"); color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * c.k) }
            UiCaption { anchors.right: parent.right; text: c.dateFmt === "" ? "" : Qt.formatDate(clock.date, "d MMMM"); font.pixelSize: Math.round(Theme.tTitle2 * c.k) }
          }
        }
        Column {   // the password: one dot per typed character on a track of faint dots; the caption under it says who / what went wrong
          id: pwCol
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Math.round(12 * Theme.geo)
          transform: Translate { id: sh; x: 0 }
          SequentialAnimation { id: shakeAnim
            NumberAnimation { target: sh; property: "x"; to: -10; duration: 50 }
            NumberAnimation { target: sh; property: "x"; to: 10; duration: 80 }
            NumberAnimation { target: sh; property: "x"; to: 0; duration: 50 } }
          Connections { target: c; function onShakeChanged() { shakeAnim.restart() } }
          DotMeter {
            id: track
            onNChanged: c.track0 = n
            Component.onCompleted: c.track0 = n
            anchors.horizontalCenter: parent.horizontalCenter
            fit: stage.w; dotSize: Math.round(7 * c.k); gap: 7
            value: c.success ? c.fillV : c.busy ? Math.min(c.held, n) / n : Math.min(pw.text.length, n) / n
            litColor: c.error !== "" ? Theme.red : Theme.text
          }
          UiCaption {
            anchors.horizontalCenter: parent.horizontalCenter
            text: c.error !== "" ? c.error : c.success ? "Unlocked" : c.busy ? "Checking" : pw.text !== "" ? "Enter" : c.userName
            color: c.error !== "" ? Theme.red : pw.text !== "" ? Theme.text : Theme.dim
            font.pixelSize: stage.cap
          }
        }
      }

      Item {   // the player: one mono line + a dotted progress + the three glyphs, no plate
        id: media
        visible: !!c.player && Prefs.get("lock_media", true) !== false
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height - height - parent.height * 0.06)
        width: stage.w; height: Math.round(64 * Theme.geo)
        Timer { running: media.visible && !!c.player && c.player.isPlaying; interval: 1000; repeat: true; onTriggered: c.player.positionChanged() }
        UiDotLine { width: parent.width }
        Row {
          anchors { left: parent.left; right: ctl.left; rightMargin: Math.round(12 * Theme.geo); top: parent.top; topMargin: Math.round(14 * Theme.geo) }
          spacing: Math.round(8 * Theme.geo)
          Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.text; opacity: !!c.player && c.player.isPlaying ? 1 : 0.16 }
          UiCaption { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Math.round(14 * Theme.geo); elide: Text.ElideRight; color: Theme.text; font.pixelSize: stage.cap
                      text: c.player ? [c.player.trackArtist, c.player.trackTitle || c.player.identity].filter(x => !!x).join(" - ") : "" }
        }
        Row {
          id: ctl
          anchors { right: parent.right; top: parent.top; topMargin: Math.round(8 * Theme.geo) }
          spacing: Math.round(6 * Theme.geo)
          Repeater {
            model: [{ n: "skip-back", a: 0 }, { n: "play", a: 1 }, { n: "skip-forward", a: 2 }]
            MouseArea {
              required property var modelData
              width: Math.round(28 * Theme.geo); height: Math.round(28 * Theme.geo)
              cursorShape: Qt.PointingHandCursor
              onClicked: { const pl = c.player; if (!pl) return; if (modelData.a === 0) pl.previous(); else if (modelData.a === 1) pl.togglePlaying(); else pl.next() }
              Icon { anchors.centerIn: parent; name: modelData.a === 1 && c.player && c.player.isPlaying ? "pause" : modelData.n; color: Theme.text; font.pixelSize: Math.round(Theme.barPx * 1.1) }
            }
          }
        }
        DotMeter {
          visible: !!c.player && c.player.lengthSupported && c.player.length > 0
          anchors { left: parent.left; bottom: parent.bottom }
          fit: parent.width; dotSize: 3; gap: 3
          value: c.player && c.player.length > 0 ? c.player.position / c.player.length : 0
        }
      }
    }
  }

  // ---- Mac lock (lock_style "mac", default since 2026-11-28; layout after MacShell/MacLock, MIT, ~/Projects/_ref/MacShell a4144b3):
  // status + hidden notifications top right, date (+ weather) over the hero dot clock, Now Playing under it, avatar / name / password
  // at the bottom, power in the corner. Nothing look: mono caps, Doto numerals, 1 px outlines, dot track, red = error / armed.
  readonly property bool sharp: Prefs.get("lock_style", "mac") !== "plate"
  readonly property bool showWeather: Prefs.get("lock_weather", true) !== false
  readonly property bool showNotifs: Prefs.get("lock_notifs", true) !== false
  readonly property bool showPower: Prefs.get("lock_power", true) !== false
  readonly property string avatar: Prefs.get("lock_avatar", true) !== false ? "file://" + Quickshell.env("HOME") + "/.face" : ""
  property string armed: ""         // power: the first click arms ("Sure?"), the second within 3 s runs it
  Timer { id: disarm; interval: 3000; onTriggered: c.armed = "" }
  function powerAct(id) { if (c.armed === id) { c.armed = ""; Session.power(id) } else { c.armed = id; disarm.restart() } }
  // weather: the desktop widget's source (Desk.weather), fetched once per lock when nothing has it yet
  Process { id: wx; command: ["sh", Quickshell.shellDir + "/modules/dataw/presets/weather.sh", String(Prefs.get("desk_city", ""))]
            stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (j && j.value) Desk.weather = j } catch (e) {} } } }
  Component.onCompleted: if (c.ui && c.sharp && c.showWeather && Desk.weather.value === "--") wx.running = true

  Component {
    id: mini   // the other monitors: date and clock only (Mac)
    Item {
      readonly property real u: c.k * Theme.userScale * Math.max(0.6, height / 1440)
      Column {
        anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(parent.height * 0.075)
        spacing: Math.round(6 * parent.u)
        UiCaption { anchors.horizontalCenter: parent.horizontalCenter; text: c.dateFmt === "" ? "" : Qt.formatDate(clock.date, "dddd d MMMM"); color: Theme.text; font.pixelSize: Math.round(20 * parent.parent.u) }
        UiNum { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(clock.date, c.timeFmt); size: Math.round(200 * parent.parent.u) }
      }
    }
  }

  // notifications grouped by app, newest first: [{ app, n, time, unread }] (content stays hidden on the lock, like Mac)
  readonly property var notifGroups: {
    const L = Notifs.list, out = [], idx = ({}), fresh = L.slice(Math.max(0, L.length - Notifs.unread))
    for (let i = L.length - 1; i >= 0; i--) {
      const n = L[i], a = n.appName || "App"
      if (idx[a] === undefined) { idx[a] = out.length; out.push({ app: a, n: 0, time: Notifs.timeOf(n), unread: false }) }
      const g = out[idx[a]]; g.n++; if (fresh.includes(n)) g.unread = true
    }
    return out
  }

  Component {
    id: mac
    Item {
      id: ms
      readonly property real u: c.k * Theme.userScale * Math.max(0.6, height / 1440)   // 1 on a 1440 px screen
      readonly property int cap: Math.round(Theme.tBody * c.k)
      readonly property int edgeM: Math.round(28 * u)

      // ---- top left: state (one dot: red = wrong password), top right: caps / layout / battery
      Row {
        anchors { left: parent.left; top: parent.top; margins: ms.edgeM }
        spacing: Math.round(10 * Theme.geo)
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: c.error !== "" ? Theme.red : Theme.text; opacity: c.error !== "" || c.busy ? 1 : 0.5 }
        UiCaption { anchors.verticalCenter: parent.verticalCenter; text: "Locked"; color: Theme.text; font.pixelSize: ms.cap }
      }
      Row {
        id: status
        anchors { right: parent.right; top: parent.top; margins: ms.edgeM }
        spacing: Math.round(16 * Theme.geo)
        UiCaption { visible: c.caps; anchors.verticalCenter: parent.verticalCenter; text: "Caps lock"; color: Theme.red; font.pixelSize: ms.cap }
        UiCaption { visible: c.showLayout && Keyboard.name !== ""; anchors.verticalCenter: parent.verticalCenter; text: Keyboard.name; color: Theme.text; font.pixelSize: ms.cap }
        Row {
          visible: c.hasBat; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(8 * Theme.geo)
          DotMeter { anchors.verticalCenter: parent.verticalCenter; count: 5; dotSize: 4; gap: 2; value: c.hasBat ? c.bat.percentage : 0; litColor: c.hasBat && c.bat.percentage < 0.15 ? Theme.red : Theme.text }
          UiCaption { anchors.verticalCenter: parent.verticalCenter; text: c.hasBat ? Math.round(c.bat.percentage * 100) + "%" : ""; color: Theme.text; font.pixelSize: ms.cap }
        }
      }

      // ---- notifications under the status (Mac place), our rows: no cards; LED (red = unread) | APP | count | time, dotted rules
      Column {
        id: nl
        visible: c.showNotifs && c.notifGroups.length > 0
        anchors { right: parent.right; rightMargin: ms.edgeM; top: status.bottom; topMargin: Math.round(26 * ms.u) }
        width: Math.round(300 * ms.u)
        spacing: Math.round(10 * ms.u)
        Item {
          width: parent.width; height: nh.height
          UiCaption { id: nh; text: "Notifications"; font.pixelSize: ms.cap }
          UiCaption { anchors.right: parent.right; text: String(Notifs.list.length); color: Theme.text; font.pixelSize: ms.cap }
        }
        UiDotLine { width: parent.width }
        Repeater {
          model: c.notifGroups.slice(0, 4)
          Item {
            required property var modelData
            width: nl.width; height: Math.round(18 * ms.u)
            Rectangle { id: led; anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: modelData.unread ? Theme.red : Theme.text; opacity: modelData.unread ? 1 : 0.16 }
            UiCaption { anchors { left: led.right; leftMargin: Math.round(12 * Theme.geo); right: cnt.left; rightMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter }
              elide: Text.ElideRight; text: modelData.app; color: Theme.text; font.pixelSize: ms.cap }
            UiCaption { id: cnt; anchors { right: tm.left; rightMargin: Math.round(16 * Theme.geo); verticalCenter: parent.verticalCenter }
              text: modelData.n > 1 ? String(modelData.n) : ""; font.pixelSize: ms.cap }
            UiCaption { id: tm; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
             text: modelData.time; font.pixelSize: ms.cap }
          }
        }
        UiCaption { visible: c.notifGroups.length > 4; text: "+" + (c.notifGroups.length - 4) + " more"; font.pixelSize: ms.cap }
        UiDotLine { width: parent.width }
      }

      // ---- the hero: date (+ weather) over the dot clock, one dotted rule under it
      Column {
        id: clk
        anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(parent.height * 0.075)
        spacing: Math.round(8 * ms.u)
        Item {
          width: tnum.width; height: Math.max(dcap.height, wx.height)
          UiCaption { id: dcap; anchors { left: parent.left; verticalCenter: parent.verticalCenter }
          text: c.dateFmt === "" ? "" : Qt.formatDate(clock.date, "dddd d MMMM"); color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * c.k) }
          Row {
            id: wx
            visible: c.showWeather && Desk.weather.value !== "--"
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Math.round(8 * ms.u)
            Icon { anchors.verticalCenter: parent.verticalCenter; visible: !!Desk.weather.icon; name: Desk.weather.icon || ""; font.pixelSize: Math.round(Theme.tTitle * c.k) }
            UiCaption { anchors.verticalCenter: parent.verticalCenter; text: Desk.weather.value; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * c.k) }
          }
        }
        UiNum { id: tnum; text: Qt.formatTime(clock.date, c.timeFmt); size: Math.round(220 * ms.u) }
        UiDotLine { width: tnum.width }
      }

      // ---- Now Playing under the clock (Mac place), our form: LED + one mono line + three glyphs, dot progress; no plate
      Item {
        id: np
        visible: !!c.player && Prefs.get("lock_media", true) !== false
        anchors.horizontalCenter: parent.horizontalCenter
        y: clk.y + clk.height + Math.round(14 * ms.u)
        width: tnum.width; height: Math.round(48 * ms.u)
        Timer { running: np.visible && !!c.player && c.player.isPlaying; interval: 1000; repeat: true; onTriggered: c.player.positionChanged() }
        Row {
          anchors { left: parent.left; right: ctl.left; rightMargin: Math.round(12 * Theme.geo); verticalCenter: ctl.verticalCenter }
          spacing: Math.round(10 * Theme.geo)
          Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.text; opacity: !!c.player && c.player.isPlaying ? 1 : 0.16 }
          UiCaption { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Math.round(16 * Theme.geo); elide: Text.ElideRight; color: Theme.text; font.pixelSize: ms.cap
                      text: c.player ? [c.player.trackArtist, c.player.trackTitle || c.player.identity].filter(x => !!x).join(" - ") : "" }
        }
        Row {
          id: ctl
          anchors { right: parent.right; top: parent.top }
          spacing: Math.round(4 * Theme.geo)
          Repeater {
            model: [{ n: "skip-back", a: 0 }, { n: "play", a: 1 }, { n: "skip-forward", a: 2 }]
            MouseArea {
              required property var modelData
              width: Math.round(30 * ms.u); height: width
              hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: { const pl = c.player; if (!pl) return; if (modelData.a === 0) pl.previous(); else if (modelData.a === 1) pl.togglePlaying(); else pl.next() }
              Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: parent.containsMouse ? 1 : 0; border.color: Theme.edge }
              Icon { anchors.centerIn: parent; name: modelData.a === 1 && c.player && c.player.isPlaying ? "pause" : modelData.n; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * c.k) }
            }
          }
        }
        DotMeter {
          visible: !!c.player && c.player.lengthSupported && c.player.length > 0
          anchors { left: parent.left; bottom: parent.bottom }
          fit: parent.width; dotSize: 3; gap: 3
          value: c.player && c.player.length > 0 ? c.player.position / c.player.length : 0
        }
      }

      // ---- bottom (Mac place): avatar in a 1 px square frame, name, the password dot track, the hint / error line
      Column {
        id: login
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - Math.round(78 * ms.u)
        spacing: Math.round(14 * ms.u)
        transform: Translate { id: sh; x: 0 }
        SequentialAnimation { id: shakeAnim
          NumberAnimation { target: sh; property: "x"; to: -10; duration: 50 }
          NumberAnimation { target: sh; property: "x"; to: 10; duration: 80 }
          NumberAnimation { target: sh; property: "x"; to: 0; duration: 50 } }
        Connections { target: c; function onShakeChanged() { shakeAnim.restart() } }
        Item {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.round(64 * ms.u); height: width
          UiNum { anchors.centerIn: parent; visible: av.status !== Image.Ready; text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase(); size: Math.round(30 * ms.u) }
          Image { id: av; anchors.fill: parent; anchors.margins: Math.round(4 * Theme.geo); visible: false; source: c.avatar; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(160, 160); smooth: true; mipmap: true }
          Rectangle { id: avMask; anchors.fill: av; radius: width / 2; visible: false; layer.enabled: true }
          MultiEffect { anchors.fill: av; source: av; visible: av.status === Image.Ready; maskEnabled: true; maskSource: avMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
          Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06); border.width: 1; border.color: c.error !== "" ? Theme.red : Theme.edge; z: -1 }
        }
        UiCaption { anchors.horizontalCenter: parent.horizontalCenter; visible: text !== ""; text: c.userName; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle3 * c.k) }
        Rectangle {   // Mac: the password sits in a soft pill; the dot track fills it as you type
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.round(320 * ms.u); height: Math.round(40 * ms.u); radius: height / 2
          color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
          border.width: 1; border.color: c.error !== "" ? Theme.red : pw.text !== "" ? Theme.ring : Theme.edge
          Behavior on border.color { ColorAnimation { duration: Motion.fast } }
          DotMeter {
            id: track
            onNChanged: c.track0 = n
            Component.onCompleted: c.track0 = n
            anchors.centerIn: parent
            fit: parent.width - Math.round(36 * ms.u); dotSize: Math.round(6 * ms.u); gap: 7
            value: c.success ? c.fillV : c.busy ? Math.min(c.held, n) / n : Math.min(pw.text.length, n) / n
            litColor: c.error !== "" ? Theme.red : Theme.text
          }
        }
        UiCaption {
          anchors.horizontalCenter: parent.horizontalCenter
          text: c.error !== "" ? c.error : c.success ? "Unlocked" : c.busy ? "Checking" : pw.text !== "" ? "Enter" : Prefs.get("lock_hint", "Password")
          color: c.error !== "" ? Theme.red : pw.text !== "" ? Theme.text : Theme.dim
          font.pixelSize: ms.cap
        }
      }

      // ---- power, bottom right: glyph + mono caps; 1 px outline on hover, red outline + "Sure?" when armed (second click runs it)
      Row {
        visible: c.showPower
        anchors { right: parent.right; bottom: parent.bottom; margins: ms.edgeM }
        spacing: Math.round(6 * ms.u)
        Repeater {
          model: [{ id: "sleep", n: "moon", t: "Sleep" }, { id: "reboot", n: "arrow-clockwise", t: "Restart" }, { id: "poweroff", n: "power", t: "Shut down" }]
          MouseArea {
            id: pb
            required property var modelData
            readonly property bool on: c.armed === modelData.id
            width: Math.max(Math.round(80 * ms.u), pcap.implicitWidth + Math.round(20 * ms.u)); height: Math.round(60 * ms.u)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: c.powerAct(modelData.id)
            Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: pb.containsMouse || pb.on ? 1 : 0; border.color: pb.on ? Theme.red : Theme.edge }
            Column {
              anchors.centerIn: parent; spacing: Math.round(6 * ms.u)
              Icon { anchors.horizontalCenter: parent.horizontalCenter; name: pb.modelData.n; color: pb.on ? Theme.red : Theme.text; font.pixelSize: Math.round(Theme.tTitle * c.k) }
              UiCaption { id: pcap; anchors.horizontalCenter: parent.horizontalCenter; text: pb.on ? "Sure?" : pb.modelData.t; color: pb.on ? Theme.red : Theme.dim; font.pixelSize: Math.round(Theme.tCaption * c.k) }
            }
          }
        }
      }
    }
  }

  // lock_style: "grid" (default, the global style: LockGrid.qml), "mac" (centred Mac copy), "plate" (parked centred look)
  readonly property bool grid: Prefs.get("lock_style", "grid") !== "mac" && Prefs.get("lock_style", "grid") !== "plate"
  Component { id: gridC; LockGrid { lk: c } }
  Loader {
    anchors.fill: parent; active: c.ui || c.sharp
    sourceComponent: c.grid ? (c.ui ? gridC : null) : !c.sharp ? lwts : c.ui ? mac : mini   // lwts = the parked centred look (lock_style "plate")
  }
}

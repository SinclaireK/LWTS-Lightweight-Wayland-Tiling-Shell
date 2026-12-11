// Lock "grid", v2: the global style as a structure, not a centred clock. One oversized Handjet time (HH:MM, one row) is the spine of the
// screen; the weekday (Handjet) + weather above it and the date below it are exactly as wide as the time (one `clockW`), closed by hairlines.
// Header strip with a hairline (LOCKED | battery), a vertical hairline between the time block and the right column (notifications, player),
// login bottom left (square avatar, name, ONE outlined field: dot track | layout | Caps Lock), power bottom right.
// Nothing here animates except the shake and the dot track; no scaling of big text (no re-rasterising), the dot canvas lives in LockStage.
// LockContent.qml owns the state (PAM result, typed text, player); this file only draws it. `lk` = that LockContent.
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core
import qs.services
import qs.widgets

Item {
  id: g
  required property var lk
  readonly property real u: lk.k * Theme.userScale * Math.max(0.6, height / 1440)   // 1 on a 1440 px screen
  readonly property int cap: Math.round(Theme.tBody * lk.k)
  readonly property int colX: Math.round(96 * u)                                   // left / right margin of everything
  readonly property int edgeM: Math.round(48 * u)
  readonly property bool err: lk.error !== ""
  readonly property real hs: Math.round(Math.min(width * 0.19, height * 0.31) * Math.min(1, lk.k))   // the time's font size (user: the first version was too huge, halved)
  // the INK of the time string (tight bounding box): the block is exactly as wide / tall as the visible digits, not the text item
  TextMetrics { id: tm; font: clock.font; text: clock.text }
  FontMetrics { id: fm; font: clock.font }
  readonly property real inkX: tm.tightBoundingRect.x
  readonly property real inkTop: fm.ascent + tm.tightBoundingRect.y
  readonly property real clockW: Math.round(tm.tightBoundingRect.width)             // the one width of the time block (time, rules, weekday row, date row)
  readonly property real digitH: Math.round(tm.tightBoundingRect.height)
  readonly property real blockY: Math.round(height * 0.15)
  readonly property real sideW: Math.min(Math.round(540 * u), width - colX * 2 - clockW - Math.round(80 * u))
  readonly property bool hasSide: sideW >= Math.round(240 * u)

  SystemClock { id: sysClock; precision: SystemClock.Minutes }

  // ---- header strip: LED + LOCKED (red = wrong password) | battery, one hairline under it
  Row {
    id: hdrL
    x: g.colX; y: g.edgeM
    spacing: Math.round(10 * Theme.geo)
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: width; radius: width / 2; color: g.err ? Theme.red : Theme.mark }
    UiCaption { anchors.verticalCenter: parent.verticalCenter; text: "Locked"; color: Theme.text; font.pixelSize: g.cap }
  }
  Row {
    id: hdrR
    anchors { right: parent.right; rightMargin: g.colX }
    y: g.edgeM
    spacing: Math.round(8 * Theme.geo)
    visible: lk.hasBat
    DotMeter { anchors.verticalCenter: parent.verticalCenter; count: 5; dotSize: 4; gap: 2; value: lk.hasBat ? lk.bat.percentage : 0; litColor: lk.hasBat && lk.bat.percentage < 0.15 ? Theme.red : Theme.text }
    UiCaption { anchors.verticalCenter: parent.verticalCenter; text: lk.hasBat ? Math.round(lk.bat.percentage * 100) + "%" : ""; color: Theme.text; font.pixelSize: g.cap }
  }
  UiDotLine { x: g.colX; y: g.edgeM + hdrL.height + Math.round(14 * g.u); width: g.width - g.colX * 2 }

  // ---- the time block: weekday (Handjet) + weather | rule | HH:MM | rule | date + unread. All rows = clockW wide.
  Item {
    id: blk
    x: g.colX; y: g.blockY
    width: g.clockW
    height: rowA.height + gap * 2 + 2 * rule + digits.height + rowC.height + gap * 2
    readonly property int gap: Math.round(16 * g.u)
    readonly property int rule: 1

    Item {
      id: rowA
      width: parent.width; height: Math.max(wd.height, wx.height)
      UiTitle { id: wd; text: Qt.formatDate(sysClock.date, "dddd"); size: Math.round(64 * g.u) }
      Row {   // weather, the desktop widget's source; the temperature is a Handjet numeral
        id: wx
        visible: lk.showWeather && Desk.weather.value !== "--"
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: Math.round(12 * g.u)
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: !!Desk.weather.icon; name: Desk.weather.icon || ""; font.pixelSize: Math.round(Theme.tLarge * lk.k) }
        UiNum { anchors.verticalCenter: parent.verticalCenter; text: Desk.weather.value; size: Math.round(40 * g.u) }
      }
    }
    UiDotLine { id: rule1; y: rowA.height + blk.gap; width: parent.width }
    Item {   // the digits sit inside a taller line box: the wrapper is exactly as tall as the glyphs
      id: digits
      y: rule1.y + blk.rule + blk.gap
      width: parent.width; height: g.digitH
      UiNum { id: clock; x: -g.inkX; y: -g.inkTop; text: Qt.formatTime(sysClock.date, lk.timeFmt); size: g.hs }
    }
    UiDotLine { id: rule2; y: digits.y + digits.height + blk.gap; width: parent.width }
    Item {
      id: rowC
      y: rule2.y + blk.rule + blk.gap
      width: parent.width; height: dcap.height
      UiCaption { id: dcap; text: lk.dateFmt === "" ? "" : Qt.formatDate(sysClock.date, "d MMMM yyyy"); color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * lk.k) }
      Row {
        visible: Notifs.unread > 0
        anchors.right: parent.right; spacing: Math.round(10 * Theme.geo)
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: width; radius: width / 2; color: Theme.red }
        UiCaption { anchors.verticalCenter: parent.verticalCenter; text: Notifs.unread + " new"; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * lk.k) }
      }
    }
  }

  // ---- right column: notifications (grouped by app, content stays hidden), then the player; a vertical hairline on its left
  Rectangle { visible: g.hasSide; x: side.x - Math.round(28 * g.u); y: blk.y; width: 1; height: blk.height; color: Theme.line }
  Column {
    id: side
    visible: g.hasSide
    x: g.width - g.colX - g.sideW; y: blk.y
    width: g.sideW
    spacing: Math.round(34 * g.u)
    Column {
      id: nl
      visible: lk.showNotifs && lk.notifGroups.length > 0
      width: parent.width
      spacing: Math.round(10 * g.u)
      Item {
        width: parent.width; height: Math.max(nh.height, nn.height)
        UiCaption { id: nh; anchors.verticalCenter: parent.verticalCenter; text: "Notifications"; font.pixelSize: g.cap }
        UiNum { id: nn; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          text: String(Notifs.list.length); size: Math.round(44 * g.u) }
      }
      UiDotLine { width: parent.width }
      Repeater {
        model: lk.notifGroups.slice(0, 5)
        Item {
          required property var modelData
          width: nl.width; height: Math.round(26 * g.u)
          Rectangle { id: led; anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: width; radius: width / 2; color: modelData.unread ? Theme.red : Theme.overlay1 }
          UiCaption { anchors { left: led.right; leftMargin: Math.round(12 * Theme.geo); right: cnt.left; rightMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight; text: modelData.app; color: Theme.text; font.pixelSize: g.cap }
          UiCaption { id: cnt; anchors { right: tm.left; rightMargin: Math.round(16 * Theme.geo); verticalCenter: parent.verticalCenter }
            text: modelData.n > 1 ? String(modelData.n) : ""; font.pixelSize: g.cap }
          UiCaption { id: tm; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: modelData.time; font.pixelSize: g.cap }
        }
      }
      UiCaption { visible: lk.notifGroups.length > 5; text: "+" + (lk.notifGroups.length - 5) + " more"; font.pixelSize: g.cap }
    }
    Item {   // now playing: the cover (square, 1 px frame) | title, artist, three glyphs, dot progress
      id: np
      visible: !!lk.player && Prefs.get("lock_media", true) !== false
      width: parent.width; height: Math.round(120 * g.u)
      readonly property string art: lk.player ? String(lk.player.trackArtUrl || "") : ""
      Timer { running: np.visible && !!lk.player && lk.player.isPlaying; interval: 1000; repeat: true; onTriggered: lk.player.positionChanged() }
      Item {
        id: cover
        width: np.height; height: width
        Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: 1; border.color: Theme.edge }
        Icon { anchors.centerIn: parent; visible: art.status !== Image.Ready; name: "music-notes"; color: Theme.dim; font.pixelSize: Math.round(Theme.tLarge * lk.k) }
        Image { id: art; anchors.fill: parent; anchors.margins: Math.round(4 * Theme.geo); visible: false; source: np.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(300, 300); smooth: true }
        Rectangle { id: artMask; anchors.fill: art; radius: Math.max(0, Theme.radiusCtl - 3); visible: false; layer.enabled: true }
        MultiEffect { anchors.fill: art; source: art; visible: art.status === Image.Ready; maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
      }
      Column {
        anchors { left: cover.right; leftMargin: Math.round(18 * g.u); right: parent.right; top: parent.top; bottom: parent.bottom }
        spacing: Math.round(4 * g.u)
        UiCaption { width: parent.width; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle3 * lk.k)
                    text: lk.player ? (lk.player.trackTitle || lk.player.identity || "") : "" }
        UiCaption { width: parent.width; elide: Text.ElideRight; font.pixelSize: g.cap
                    text: lk.player ? (lk.player.trackArtist || "") : "" }
        Item { width: 1; height: Math.round(6 * g.u) }
        Row {
          spacing: Math.round(4 * Theme.geo)
          Repeater {
            model: [{ n: "skip-back", a: 0 }, { n: "play", a: 1 }, { n: "skip-forward", a: 2 }]
            MouseArea {
              required property var modelData
              width: Math.round(32 * g.u); height: width
              hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: { const pl = lk.player; if (!pl) return; if (modelData.a === 0) pl.previous(); else if (modelData.a === 1) pl.togglePlaying(); else pl.next() }
              Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: parent.containsMouse ? 1 : 0; border.color: Theme.edge }
              Icon { anchors.centerIn: parent; name: modelData.a === 1 && lk.player && lk.player.isPlaying ? "pause" : modelData.n; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle2 * lk.k) }
            }
          }
        }
        DotMeter {
          visible: !!lk.player && lk.player.lengthSupported && lk.player.length > 0
          fit: parent.width; dotSize: 3; gap: 3
          value: lk.player && lk.player.length > 0 ? lk.player.position / lk.player.length : 0
        }
      }
    }
  }

  // ---- bottom left: square avatar | name, ONE outlined field: dot track | layout | Caps Lock; the hint / error line under it
  Row {
    id: login
    x: g.colX; y: g.height - height - Math.round(g.height * 0.10)
    spacing: Math.round(20 * g.u)
    transform: Translate { id: sh; x: 0 }
    SequentialAnimation { id: shakeAnim
      NumberAnimation { target: sh; property: "x"; to: -10; duration: 50 }
      NumberAnimation { target: sh; property: "x"; to: 10; duration: 80 }
      NumberAnimation { target: sh; property: "x"; to: 0; duration: 50 } }
    Connections { target: lk; function onShakeChanged() { shakeAnim.restart() } }
    Item {   // avatar: rounded square, the user's .face or the first letter in the dot font
      width: Math.round(104 * g.u); height: width
      Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: 1; border.color: g.err ? Theme.red : Theme.edge }
      UiNum { anchors.centerIn: parent; visible: av.status !== Image.Ready; text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase(); size: Math.round(56 * g.u) }
      Image { id: av; anchors.fill: parent; anchors.margins: Math.round(4 * Theme.geo); visible: false; source: lk.avatar; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(240, 240); smooth: true }
      Rectangle { id: avMask; anchors.fill: av; radius: Math.max(0, Theme.radiusCtl - 3); visible: false; layer.enabled: true }
      MultiEffect { anchors.fill: av; source: av; visible: av.status === Image.Ready; maskEnabled: true; maskSource: avMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Math.round(12 * g.u)
      UiCaption { visible: text !== ""; text: lk.userName; color: Theme.text; font.pixelSize: Math.round(Theme.tTitle3 * lk.k) }
      Rectangle {
        id: field
        width: Math.round(440 * g.u); height: Math.round(48 * g.u); radius: Theme.radiusCtl
        color: "transparent"
        border.width: 1; border.color: g.err ? Theme.red : lk.typed !== "" ? Theme.ring : Theme.edge
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }
        readonly property int pad: Math.round(18 * g.u)
        DotMeter {
          id: track
          onNChanged: lk.track0 = n
          Component.onCompleted: lk.track0 = n
          anchors.verticalCenter: parent.verticalCenter
          x: field.pad
          fit: field.width - field.pad * 2 - ind.width - (ind.width > 0 ? field.pad : 0)
          dotSize: Math.round(6 * g.u); gap: 7
          value: lk.success ? lk.fillV : lk.busy ? Math.min(lk.held, n) / n : Math.min(lk.typed.length, n) / n
          litColor: g.err ? Theme.red : Theme.text
        }
        Row {   // indicators inside the field, at the right end: Caps Lock (red) and the keyboard layout
          id: ind
          anchors { right: parent.right; rightMargin: field.pad; verticalCenter: parent.verticalCenter }
          spacing: Math.round(14 * g.u)
          UiCaption { visible: lk.caps; text: "Caps"; color: Theme.red; font.pixelSize: g.cap }
          UiCaption { visible: lk.showLayout && Keyboard.name !== ""; text: Keyboard.name; color: Theme.text; font.pixelSize: g.cap }
        }
      }
      UiCaption {
        text: g.err ? lk.error : lk.success ? "Unlocked" : lk.busy ? "Checking" : lk.typed !== "" ? "Enter" : Prefs.get("lock_hint", "Password")
        color: g.err ? Theme.red : lk.typed !== "" ? Theme.text : Theme.dim
        font.pixelSize: g.cap
      }
    }
  }

  // ---- power, bottom right: glyph + mono caps; outline on hover, red + "Sure?" when armed (the second click runs it)
  Row {
    visible: lk.showPower
    anchors { right: parent.right; rightMargin: g.colX - Math.round(10 * g.u); bottom: parent.bottom; bottomMargin: g.edgeM }
    spacing: Math.round(6 * g.u)
    Repeater {
      model: [{ id: "sleep", n: "moon", t: "Sleep" }, { id: "reboot", n: "arrow-clockwise", t: "Restart" }, { id: "poweroff", n: "power", t: "Shut down" }]
      MouseArea {
        id: pb
        required property var modelData
        readonly property bool on: lk.armed === modelData.id
        width: Math.max(Math.round(80 * g.u), pcap.implicitWidth + Math.round(20 * g.u)); height: Math.round(60 * g.u)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: lk.powerAct(modelData.id)
        Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: "transparent"; border.width: pb.containsMouse || pb.on ? 1 : 0; border.color: pb.on ? Theme.red : Theme.edge }
        Column {
          anchors.centerIn: parent; spacing: Math.round(6 * g.u)
          Icon { anchors.horizontalCenter: parent.horizontalCenter; name: pb.modelData.n; color: pb.on ? Theme.red : Theme.text; font.pixelSize: Math.round(Theme.tTitle * lk.k) }
          UiCaption { id: pcap; anchors.horizontalCenter: parent.horizontalCenter; text: pb.on ? "Sure?" : pb.modelData.t; color: pb.on ? Theme.red : Theme.dim; font.pixelSize: Math.round(Theme.tCaption * lk.k) }
        }
      }
    }
  }
}

// Control Center (bar: the toggles icon; macOS layout, Nothing skin; user 2026-11-26). Grid of 4 columns:
//   [connectivity 2x2: Wi-Fi / Bluetooth / Flight] [Focus 2x1]
//                                                  [Dark 1x1][Night 1x1]
//   [Display slider 4x1] (backlight only)  [Sound slider 4x1]  [Now playing 4x1] (a player only)
//   [the user's other Quick settings tiles, 1x1 each]
// Click = act, right click = that tile's drop. Keys: arrows pick (panelkeys.js), ← → on a slider = level, Enter acts, Esc closes.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.core
import qs.services
import qs.widgets
import "panelkeys.js" as PK

ColumnLayout {
  id: cc
  spacing: gap
  focus: true
  readonly property bool wantsKeys: true
  readonly property int dropWidth: Math.round(344 * Theme.geo)   // 344 (spec 320 cut the tile labels: WEAT…)
  signal closeMe()
  signal openPanel(string name)
  Keys.onPressed: e => { if (e.key === Qt.Key_Escape) closeMe(); else if (!PK.handle(cc, e)) return; e.accepted = true }

  readonly property int gap: Theme.gapTile
  readonly property real cell: (width - 3 * gap) / 4
  readonly property int cellH: Theme.px(48)   // spec: QS tile 48
  readonly property int lineH: Theme.px(48)
  function has(id) { const t = Tiles.all[id]; return !!t && (!t.need || t.need()) }
  function def(id) { return Tiles.all[id] || null }
  function run(id) { const t = def(id); if (!t) return; if (t.toggleless && t.panel) openPanel(t.panel); else t.act() }
  function details(id) { const t = def(id); if (t && t.panel) openPanel(t.panel) }
  readonly property var fixed: ["wifi", "bt", "flight", "dnd", "dark", "night", "mute", "mixer", "net", "sysmon", "clock", "notif", "tray"]
  readonly property var rest: (conn.length > 1 ? [] : ["dark", "night"].filter(id => has(id))).concat(Tiles.activeIds.filter(id => !fixed.includes(id) && !Tiles.all[id].drill))
  readonly property var conn: ["wifi", "bt", "flight"].filter(id => has(id))
  readonly property var player: MediaPick.player

  // ---- row 1: connectivity (2x2) | Focus (2x1) over Dark + Night (1x1) ----
  RowLayout {
    Layout.fillWidth: true
    spacing: cc.gap
    UiCcModule {
      id: connBox
      visible: cc.conn.length > 0
      Layout.preferredWidth: cc.cell * 2 + cc.gap; Layout.preferredHeight: cc.conn.length > 1 ? cc.cellH * 2 + cc.gap : cc.cellH
      Layout.alignment: Qt.AlignTop
      Column {
        anchors { fill: parent; margins: Theme.sp4 }
        spacing: 0
        Repeater {
          model: cc.conn
          MouseArea {   // one radio: icon square = toggle, the rest of the row = its drop
            id: cr
            required property string modelData
            readonly property var t: cc.def(modelData)
            readonly property bool on: !!t && t.on()
            property bool focused: false
            signal act()
            onAct: t.act()
            width: parent.width; height: (connBox.height - Theme.sp8) / cc.conn.length
            cursorShape: Qt.PointingHandCursor; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => e.button === Qt.RightButton || e.x > Theme.px(40) ? cc.details(modelData) : t.act()
            Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: cr.containsMouse ? Theme.fillHover : "transparent"
                        border.width: cr.focused ? Theme.borderW * 2 : 0; border.color: Theme.ring }
            Row {
              anchors { left: parent.left; leftMargin: Theme.sp8; right: parent.right; verticalCenter: parent.verticalCenter }
              spacing: Theme.sp8
              Item {   // Nothing: plain icon, Fill + red dot when on
                width: Theme.px(22); height: Theme.px(22); anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: cr.t ? cr.t.icon : ""; fill: cr.on; color: cr.on ? Theme.text : Theme.subtext0 }
                Rectangle { visible: cr.on; width: Theme.sp6; height: Theme.sp6; radius: width / 2; color: Theme.mark; anchors { top: parent.top; right: parent.right } }
              }
              Column {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.px(22) - Theme.sp8; spacing: 0
                Text { width: parent.width; elide: Text.ElideRight; text: cr.t ? cr.t.label() : ""; color: Theme.text
                       font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
                Text { width: parent.width; elide: Text.ElideRight; color: Theme.subtext0
                       text: !cr.t ? "" : (cr.t.status && cr.t.status()) || (cr.on ? "On" : "Off")
                       font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCaption }
              }
            }
          }
        }
      }
    }
    ColumnLayout {
      spacing: cc.gap
      Layout.alignment: Qt.AlignTop
      UiCcModule {   // Focus (Mac) = do not disturb
        Layout.preferredWidth: cc.cell * 2 + cc.gap; Layout.preferredHeight: cc.cellH
        wide: true; icon: "moon"; label: "Focus"; status: Notifs.dnd ? "Do not disturb" : "Off"
        on: Notifs.dnd; onAct: Notifs.toggleDnd(); onAlt: cc.openPanel("notif")
      }
      RowLayout {
        visible: cc.conn.length > 1   // one radio (desktop): Dark / Night join the small grid, no hole under the radio
        spacing: cc.gap
        Repeater {
          model: ["dark", "night"].filter(id => cc.has(id))
          UiCcModule {
            required property string modelData
            readonly property var t: cc.def(modelData)
            Layout.preferredWidth: cc.cell; Layout.preferredHeight: cc.cellH
            icon: t.icon; label: t.label(); on: t.on(); info: !!t.toggleless
            onAct: cc.run(modelData); onAlt: cc.details(modelData)
          }
        }
      }
    }
  }

  // ---- sliders: Display (backlight only), Sound ----
  component Level: UiCcModule {
    id: lv
    property string caption
    property string glyph
    property real level: 0
    property string link: ""
    property bool muted: false
    signal setLevel(real v)
    signal toggle()
    signal more()   // inline components cannot see the file's ids: the owner wires the drop link
    function nudge(d) { setLevel(Math.max(0, Math.min(1, level + d))) }
    onAct: toggle()
    Layout.fillWidth: true
    RowLayout {   // one line: caption | icon (mute) | dot track | link to the drop
      anchors { fill: parent; leftMargin: Theme.sp12; rightMargin: Theme.sp8 }
      spacing: Theme.sp8
      UiCaption { Layout.preferredWidth: Theme.px(52); text: lv.caption }
      UiIconButton { size: Theme.hSm; icon: lv.glyph; on: lv.muted; onClicked: lv.toggle() }
      Slider { Layout.fillWidth: true; value: lv.level; onMoved: v => lv.setLevel(v) }
      UiIconButton { visible: lv.link !== ""; size: Theme.hSm; icon: "caret-right"; onClicked: lv.more() }
    }
  }
  Level {
    visible: Brightness.available
    Layout.preferredHeight: cc.lineH
    caption: "Display"; glyph: "sun"; level: Brightness.value
    onSetLevel: v => Brightness.set(v)
  }
  Level {
    Layout.preferredHeight: cc.lineH
    caption: "Sound"; glyph: Audio.icon; level: Math.min(1, Audio.volume); muted: Audio.muted; link: "audio"
    onSetLevel: v => Audio.setVolume(v); onToggle: Audio.toggleMute(); onMore: cc.openPanel("audio")
  }

  // ---- now playing ----
  UiCcModule {
    visible: !!cc.player
    Layout.fillWidth: true; Layout.preferredHeight: cc.cellH
    info: true
    onAlt: cc.openPanel("media")
    acceptedButtons: Qt.RightButton
    Column {
      anchors { left: parent.left; leftMargin: Theme.sp12; right: ctl.left; rightMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
      spacing: 0
      Text { width: parent.width; elide: Text.ElideRight; text: cc.player ? (cc.player.trackTitle || cc.player.identity || "") : ""; color: Theme.text
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
      Text { width: parent.width; elide: Text.ElideRight; text: cc.player ? (cc.player.trackArtist || cc.player.identity || "") : ""; color: Theme.subtext0
             font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCaption }
    }
    Row {
      id: ctl
      anchors { right: parent.right; rightMargin: Theme.sp8; verticalCenter: parent.verticalCenter }
      spacing: Theme.sp2
      UiIconButton { size: Theme.hSm; icon: "skip-back"; enabled: !!cc.player && cc.player.canGoPrevious; onClicked: cc.player.previous() }
      UiIconButton { size: Theme.hSm; icon: cc.player && cc.player.isPlaying ? "pause" : "play"; enabled: !!cc.player && cc.player.canTogglePlaying; onClicked: cc.player.togglePlaying() }
      UiIconButton { size: Theme.hSm; icon: "skip-forward"; enabled: !!cc.player && cc.player.canGoNext; onClicked: cc.player.next() }
    }
  }

  // ---- the user's other tiles (Settings -> Quick settings), 1x1 each, four per row ----
  GridLayout {
    visible: cc.rest.length > 0
    Layout.fillWidth: true
    columns: 4; columnSpacing: cc.gap; rowSpacing: cc.gap
    Repeater {
      model: cc.rest
      UiCcModule {
        required property string modelData
        readonly property var t: cc.def(modelData)
        Layout.preferredWidth: cc.cell; Layout.preferredHeight: cc.cellH
        icon: Tiles.face(modelData).icon; label: t.label(); on: t.on(); info: !!t.toggleless
        onAct: cc.run(modelData); onAlt: cc.details(modelData)
      }
    }
  }
}

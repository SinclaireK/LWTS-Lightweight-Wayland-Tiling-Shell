// Output / Input devices, Windows-style: a default-device picker on top, then one row per device (volume track, mute, USE, OFF, HIDE),
// and a drawer at the bottom for hidden and switched-off devices (SHOW / ON). OFF = the card profile goes "off" (pavucontrol).
// Keys: Up / Down choose a device, Enter = USE, M = mute, O = OFF, H = HIDE, Left / Right = -5 / +5 % (keyboard = mouse).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core
import qs.services
import qs.widgets

Item {
  id: v
  property bool out: true                     // true = outputs, false = inputs
  property bool open: false                   // the "Hidden and off" drawer (MacSettings keeps one Sound drawer open at a time)
  property real room: 1e6                     // Settings: the drawer body never grows past the window (UiDrawer.maxBody)
  readonly property real sc: Theme.scale
  readonly property real maxV: out ? Audio.maxVolume : 1
  readonly property real rowH: Math.round(54 * sc)
  implicitHeight: col.implicitHeight
  activeFocusOnTab: true

  // ---- devices ----
  readonly property var all: Pipewire.nodes.values.filter(n => !n.isStream && n.audio && (out ? n.isSink : !n.isSink)
                                                               && !(n.name || "").startsWith("easyeffects_") && !(n.name || "").includes(".monitor"))   // EasyEffects is a filter, not a device: its settings live in the EasyEffects row
  readonly property var hiddenNames: Prefs.get("audio_hidden", []) || []
  readonly property var shown: all.filter(n => hiddenNames.indexOf(n.name) < 0 && cardOff(n) === null)
  readonly property var hiddenList: all.filter(n => hiddenNames.indexOf(n.name) >= 0)
  readonly property var defaultNode: out ? Audio.sink : Audio.source
  PwObjectTracker { objects: v.all }

  // ---- cards (pactl): a device belongs to a card; an off card has no devices ----
  property var cards: []                      // [{name, desc, active, profiles: [[id, label]]}]
  property var prevProfile: ({})
  Process {
    id: read
    command: ["pactl", "-f", "json", "list", "cards"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          v.cards = JSON.parse(this.text).map(c => ({
            name: c.name, desc: (c.properties && c.properties["device.description"]) || c.name, active: c.active_profile || "",
            profiles: Object.keys(c.profiles || {}).map(p => [p, (c.profiles[p] && c.profiles[p].description) || p])
          }));
        } catch (e) { v.cards = [] }
      }
    }
  }
  Timer { interval: 2500; repeat: true; running: v.visible; triggeredOnStart: true; onTriggered: if (!read.running) read.running = true }
  function cardName(n) { return "alsa_card." + (n.name || "").replace(/^alsa_(output|input)\./, "").replace(/\.[^.]+$/, "") }
  function cardOf(n) { return cards.find(c => c.name === cardName(n)) || null }
  function cardOff(n) { const c = cardOf(n); return c && c.active === "off" ? c : null }
  function setProfile(c, p) { Quickshell.execDetached(["pactl", "set-card-profile", c.name, p]); Qt.callLater(() => read.running = true) }
  function cardOffToggle(c) {   // OFF / ON for a card (ON restores the profile it had)
    if (c.active === "off") {
      const back = v.prevProfile[c.name] || c.profiles.map(p => p[0]).find(p => p !== "off") || "off";
      setProfile(c, back);
    } else {
      const m = Object.assign({}, v.prevProfile); m[c.name] = c.active; v.prevProfile = m;
      setProfile(c, "off");
    }
  }
  function offCards() { return cards.filter(c => c.active === "off") }

  // ---- actions ----
  function use(n) { if (out) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n }
  function hide(n, on) {
    const l = (Prefs.get("audio_hidden", []) || []).filter(x => x !== n.name);
    if (on) l.push(n.name);
    Prefs.set("audio_hidden", l)
  }
  function vol(n) { return n && n.audio ? n.audio.volume : 0 }
  function setVol(n, x) { if (n && n.audio) n.audio.volume = Math.max(0, Math.min(v.maxV, x)) }
  function mute(n) { if (n && n.audio) n.audio.muted = !n.audio.muted }
  function rename(n, text) { Audio.setName(n, text) }
  function label(n) { return Audio.label(n) }

  // ---- keys: the list has a cursor (cur) over the shown devices ----
  // past the devices: shown.length = the "Hidden and off" header (Enter / Space folds), then its rows (Enter / Space = SHOW / ON)
  property int cur: 0
  readonly property var drawerItems: open ? hiddenList.map(n => ({ n })).concat(offCards().map(c => ({ c }))) : []
  readonly property int lastIdx: shown.length - 1 + (drawer.visible ? 1 + drawerItems.length : 0)
  onOpenChanged: if (!open && cur > shown.length) cur = shown.length
  Keys.onUpPressed: e => { if (v.cur > 0) v.cur--; else e.accepted = false }
  Keys.onDownPressed: e => { if (v.cur < v.lastIdx) v.cur++; else e.accepted = false }
  Keys.onPressed: e => {
    const ok = e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space;
    if (v.cur === v.shown.length && drawer.visible) { if (ok) { v.open = !v.open; e.accepted = true } return }
    const d = v.drawerItems[v.cur - v.shown.length - 1];
    if (d) { if (ok) { if (d.n) v.hide(d.n, false); else v.cardOffToggle(d.c); e.accepted = true } return }
    const n = v.shown[v.cur]; if (!n) return;
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { v.use(n); e.accepted = true }
    else if (e.key === Qt.Key_M) { v.mute(n); e.accepted = true }
    else if (e.key === Qt.Key_Left) { v.setVol(n, v.vol(n) - 0.05); e.accepted = true }
    else if (e.key === Qt.Key_Right) { v.setVol(n, v.vol(n) + 0.05); e.accepted = true }
    else if (e.key === Qt.Key_H) { v.hide(n, true); e.accepted = true }
    else if (e.key === Qt.Key_O && cardOf(n)) { v.cardOffToggle(cardOf(n)); e.accepted = true }
  }

  component Cap: Text { color: Theme.dim; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }
  // one control style for MUTE / OFF / HIDE / SHOW / ON: UiButton (MUTE carries a LED: red = muted); fixed widths keep the tracks in one column
  readonly property int muteW: Math.round(84 * sc)
  readonly property int btnW: Math.round(56 * sc)

  Column {
    id: col
    width: parent.width
    spacing: Math.round(6 * v.sc)

    // devices
    Repeater {
      model: v.shown
      Item {
        id: devRow
        required property var modelData
        required property int index
        width: col.width; height: v.rowH
        readonly property bool isDefault: modelData === v.defaultNode
        property bool renaming: false
        UiDotLine { visible: devRow.index > 0; width: parent.width; anchors.top: parent.top; anchors.topMargin: -Math.round(3 * v.sc); strength: 0.4 }   // dotted rule between devices
        HoverHandler { id: rowHov }
        Rectangle {   // key cursor (stronger) / hover (faint)
          anchors { fill: parent; leftMargin: -Math.round(4 * v.sc); rightMargin: -Math.round(4 * v.sc) }
          radius: Theme.radiusInner
          color: v.cur === devRow.index && v.activeFocus ? Theme.fillHover : rowHov.hovered ? Theme.fill : "transparent"
          Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
        Row {
          id: head
          anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: Math.round(6 * v.sc) }
          spacing: Math.round(8 * v.sc)
          Text {
            visible: !devRow.renaming
            width: parent.width - stateT.implicitWidth - Math.round(16 * v.sc)
            text: v.label(devRow.modelData); elide: Text.ElideRight
            color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: devRow.renaming = true }   // click the name = rename (Windows)
          }
          Rectangle {   // rename field: Enter saves (empty = system name), Esc cancels
            visible: devRow.renaming
            width: parent.width - stateT.implicitWidth - Math.round(16 * v.sc); height: Math.round(24 * v.sc); radius: Math.round(4 * v.sc)
            color: "transparent"; border.width: 1; border.color: Theme.accent
            TextInput {
              id: nameIn
              anchors { fill: parent; leftMargin: Math.round(8 * v.sc); rightMargin: Math.round(8 * v.sc) }
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody; selectByMouse: true
              onVisibleChanged: if (visible) { text = v.label(devRow.modelData); selectAll(); forceActiveFocus() }
              Keys.onEscapePressed: devRow.renaming = false
              onAccepted: { v.rename(devRow.modelData, text); devRow.renaming = false }
            }
          }
          Cap { id: stateT; text: devRow.isDefault ? "Default" : ""; font.pixelSize: Theme.tCaption }
        }
        Row {
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Math.round(6 * v.sc) }
          spacing: Math.round(10 * v.sc)
          UiButton {   // MUTE: LED button (red dot = muted)
            id: mt; anchors.verticalCenter: parent.verticalCenter; width: v.muteW
            readonly property bool muted: !!(devRow.modelData.audio && devRow.modelData.audio.muted)
            text: muted ? "Muted" : "Mute"; led: muted ? 1 : 0
            onClicked: v.mute(devRow.modelData)
          }
          Item {   // volume track: dots, click / drag / wheel set the level
            id: trk
            width: parent.width - mt.width - btns.width - Math.round(3 * parent.spacing) - pct.width
            height: Math.round(16 * v.sc); anchors.verticalCenter: parent.verticalCenter
            DotMeter {
              anchors.verticalCenter: parent.verticalCenter
              fit: parent.width; dotSize: Math.round(5 * v.sc); gap: Math.round(3 * v.sc)
              value: v.vol(devRow.modelData) / v.maxV; litColor: Theme.text
              hot: v.maxV > 1 ? 1 / v.maxV + 0.001 : 2; hotColor: Theme.red
              wave: !tma.pressed
            }
            MouseArea {
              id: tma
              anchors.fill: parent; cursorShape: Qt.PointingHandCursor
              onPressed: m => v.setVol(devRow.modelData, Math.max(0, Math.min(1, m.x / width)) * v.maxV)
              onPositionChanged: m => { if (pressed) v.setVol(devRow.modelData, Math.max(0, Math.min(1, m.x / width)) * v.maxV) }
              onWheel: w => v.setVol(devRow.modelData, v.vol(devRow.modelData) + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            }
          }
          Text {
            id: pct; anchors.verticalCenter: parent.verticalCenter
            width: Math.round(44 * v.sc); horizontalAlignment: Text.AlignRight
            text: Audio.pct(v.vol(devRow.modelData)) + "%"; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody
          }
          Row {
            id: btns; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(6 * v.sc)
            UiButton {   // no card = no OFF, the slot stays so every track ends in the same place
              width: v.btnW; text: "Off"
              readonly property bool has: !!v.cardOf(devRow.modelData)
              opacity: has ? 1 : 0; enabled: has
              onClicked: v.cardOffToggle(v.cardOf(devRow.modelData))
            }
            UiButton { width: v.btnW; text: "Hide"; onClicked: v.hide(devRow.modelData, true) }
          }
        }
      }
    }

    Text {
      visible: v.shown.length === 0; text: "No devices"; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody
    }

    // drawer: hidden and off devices (same UiDrawer as "Apps playing sound" and "Sounds by group")
    UiDrawer {
      id: drawer
    maxBody: v.room
      width: parent.width
      readonly property int count: v.hiddenList.length + v.offCards().length
      visible: count > 0   // gone when nothing is hidden or off
      title: "Hidden and off"; value: String(count)
      open: v.open
      focused: v.activeFocus && v.cur === v.shown.length
      onAct: { v.open = !v.open; v.cur = v.shown.length; v.forceActiveFocus() }
      Repeater {
        model: drawer.live ? v.hiddenList : []
        Item {
          required property var modelData
          required property int index
          width: drawer.body.width; height: Math.round(34 * v.sc)
          Rectangle { anchors { fill: parent; leftMargin: -Math.round(6 * v.sc); rightMargin: -Math.round(6 * v.sc) } radius: Theme.radiusInner   // key cursor
                      color: v.activeFocus && v.cur === v.shown.length + 1 + parent.index ? Theme.fillHover : "transparent" }
          Text { anchors { left: parent.left; right: showBtn.left; verticalCenter: parent.verticalCenter; rightMargin: Math.round(8 * v.sc) }
                 elide: Text.ElideRight; text: v.label(modelData); color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody }
          UiButton { id: showBtn; width: v.btnW; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Show"; onClicked: v.hide(modelData, false) }
        }
      }
      Repeater {
        model: drawer.live ? v.offCards() : []
        Item {
          required property var modelData
          required property int index
          width: drawer.body.width; height: Math.round(34 * v.sc)
          Rectangle { anchors { fill: parent; leftMargin: -Math.round(6 * v.sc); rightMargin: -Math.round(6 * v.sc) } radius: Theme.radiusInner   // key cursor
                      color: v.activeFocus && v.cur === v.shown.length + 1 + v.hiddenList.length + parent.index ? Theme.fillHover : "transparent" }
          Text { anchors { left: parent.left; right: offCap.left; verticalCenter: parent.verticalCenter; rightMargin: Math.round(8 * v.sc) }
                 elide: Text.ElideRight; text: modelData.desc; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody }
          Cap { id: offCap; anchors { right: onBtn.left; verticalCenter: parent.verticalCenter; rightMargin: Math.round(10 * v.sc) }
                text: "Card off"; font.pixelSize: Theme.tCaption }
          UiButton { id: onBtn; width: v.btnW; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "On"; onClicked: v.cardOffToggle(modelData) }
        }
      }
    }
  }
}

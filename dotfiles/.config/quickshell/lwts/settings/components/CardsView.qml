// Sound cards (pavucontrol "Configuration"): every ALSA card with its profile. OFF switches the card off (its sinks and sources vanish,
// like pavucontrol), ON brings back the profile it had before. Click or Right = next profile, right click or Left = previous.
// Keys: Up / Down = choose a card, Enter = next profile, O = off / on. Reads `pactl -f json list cards` every 2.5 s while visible.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.widgets

Item {
  id: v
  readonly property real sc: Theme.scale
  implicitHeight: Math.max(1, cards.length) * Math.round(44 * sc) + Math.round(12 * sc)
  activeFocusOnTab: true

  property var cards: []      // [{name, desc, active, profiles: [[id, label]]}]
  property int cur: 0
  property var prevProfile: ({})   // card name -> profile to restore after OFF

  component Cap: Text { color: Theme.dim; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }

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

  function setProfile(card, p) {
    Quickshell.execDetached(["pactl", "set-card-profile", card.name, p]);
    Qt.callLater(() => read.running = true);
  }
  function step(card, d) {   // next / previous profile, "off" included
    const ids = card.profiles.map(p => p[0]); if (!ids.length) return;
    const i = Math.max(0, ids.indexOf(card.active));
    setProfile(card, ids[(i + d + ids.length) % ids.length]);
  }
  function toggleOff(card) {
    if (card.active === "off") {
      const back = v.prevProfile[card.name] || card.profiles.map(p => p[0]).find(p => p !== "off") || "off";
      setProfile(card, back);
    } else {
      const m = Object.assign({}, v.prevProfile); m[card.name] = card.active; v.prevProfile = m;
      setProfile(card, "off");
    }
  }
  function label(card) {
    const p = card.profiles.find(x => x[0] === card.active);
    return card.active === "off" ? "Off" : (p ? p[1] : card.active)
  }

  Keys.onUpPressed: v.cur = Math.max(0, v.cur - 1)
  Keys.onDownPressed: v.cur = Math.min(v.cards.length - 1, v.cur + 1)
  Keys.onReturnPressed: if (v.cards[v.cur]) step(v.cards[v.cur], 1)
  Keys.onPressed: e => { if (e.key === Qt.Key_O && v.cards[v.cur]) { toggleOff(v.cards[v.cur]); e.accepted = true } }

  Column {
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Math.round(8 * v.sc) }
    spacing: 0
    Repeater {
      model: v.cards
      Item {
        id: cardRow
        required property var modelData
        required property int index
        width: parent ? parent.width : 0; height: Math.round(44 * v.sc)
        readonly property bool off: modelData.active === "off"
        Rectangle { anchors.fill: parent; color: v.cur === cardRow.index && v.activeFocus ? Theme.fill : "transparent"; radius: Math.round(6 * v.sc) }
        Row {
          anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(10 * v.sc)
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(8 * v.sc); height: width; radius: width / 2
            color: cardRow.off ? Theme.dim : Theme.text; opacity: cardRow.off ? 0.16 : 1
          }
          Column {
            Text { text: modelData.desc; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody; elide: Text.ElideRight; width: Math.round(420 * v.sc) }
            Cap { text: label(modelData); font.pixelSize: Theme.tCaption }
          }
        }
        Row {
          anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(8 * v.sc)
          Rectangle {   // OFF / ON
            width: Math.round(64 * v.sc); height: Math.round(26 * v.sc); radius: Math.round(4 * v.sc)
            color: "transparent"; border.width: 1; border.color: cardRow.off ? Theme.accent : Theme.line
            Cap { anchors.centerIn: parent; text: cardRow.off ? "On" : "Off"; font.pixelSize: Theme.tCaption; color: Theme.text }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: v.toggleOff(modelData) }
          }
        }
        MouseArea {   // the row body: click = next profile, right click = previous
          anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
          anchors.rightMargin: Math.round(80 * v.sc); z: -1
          acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
          onClicked: m => { v.cur = cardRow.index; if (m.button === Qt.RightButton) v.step(modelData, -1); else v.step(modelData, 1) }
        }
      }
    }
    Text { visible: v.cards.length === 0; text: "No sound cards"; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody }
  }
}

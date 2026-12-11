// Keyboard page, the live picture (same language as MouseView / GamepadView: outlines, mono caps, Doto numerals).
// A test field under the board takes the keys (focused on page open; click the picture to return): held keys fill with the accent
// (evdev code = nativeScanCode - 8, map = keys below). Bottom strip: the last chord, KEYS = most keys
// held at once in it (rollover test), REPEAT = delay and rate apps really get while a key is held (Wayland repeat_info from niri).
// (Current layout = own row in Layouts, user.)
// Full 104-key board (main block, navigation cluster with arrows, numpad), own map below (SettingsNew kbKeys is the old 60 % one).
// While the picture has the focus Esc and Backspace light here instead of "back" (user wants every key testable); Tab leaves it,
// then Esc / Backspace go back as usual.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: v
  readonly property real boardW: 22.5         // key units: main 15 + 0.25 + nav 3 + 0.25 + numpad 4
  // [evdev code, legend, width, x (optional: jump), height (optional)] per row; row 0 = Esc / F keys / PrtSc ScrLk Pause
  readonly property var keys: {
    const rows = [
      [[1, "Esc", 1], [59, "F1", 1, 2], [60, "F2", 1], [61, "F3", 1], [62, "F4", 1], [63, "F5", 1, 6.5], [64, "F6", 1], [65, "F7", 1], [66, "F8", 1],
       [67, "F9", 1, 11], [68, "F10", 1], [87, "F11", 1], [88, "F12", 1], [99, "PrtSc", 1, 15.25], [70, "ScrLk", 1], [119, "Pause", 1]],
      [[41, "`", 1], [2, "1", 1], [3, "2", 1], [4, "3", 1], [5, "4", 1], [6, "5", 1], [7, "6", 1], [8, "7", 1], [9, "8", 1], [10, "9", 1], [11, "0", 1], [12, "-", 1], [13, "=", 1], [14, "Bksp", 2],
       [110, "Ins", 1, 15.25], [102, "Home", 1], [104, "PgUp", 1], [69, "Num", 1, 18.5], [98, "/", 1], [55, "*", 1], [74, "-", 1]],
      [[15, "Tab", 1.5], [16, "Q", 1], [17, "W", 1], [18, "E", 1], [19, "R", 1], [20, "T", 1], [21, "Y", 1], [22, "U", 1], [23, "I", 1], [24, "O", 1], [25, "P", 1], [26, "[", 1], [27, "]", 1], [43, "\\", 1.5],
       [111, "Del", 1, 15.25], [107, "End", 1], [109, "PgDn", 1], [71, "7", 1, 18.5], [72, "8", 1], [73, "9", 1], [78, "+", 1, undefined, 2]],
      [[58, "Caps", 1.75], [30, "A", 1], [31, "S", 1], [32, "D", 1], [33, "F", 1], [34, "G", 1], [35, "H", 1], [36, "J", 1], [37, "K", 1], [38, "L", 1], [39, ";", 1], [40, "'", 1], [28, "Enter", 2.25],
       [75, "4", 1, 18.5], [76, "5", 1], [77, "6", 1]],
      [[42, "Shift", 2.25], [44, "Z", 1], [45, "X", 1], [46, "C", 1], [47, "V", 1], [48, "B", 1], [49, "N", 1], [50, "M", 1], [51, ",", 1], [52, ".", 1], [53, "/", 1], [54, "Shift", 2.75],
       [103, "↑", 1, 16.25], [79, "1", 1, 18.5], [80, "2", 1], [81, "3", 1], [96, "Ent", 1, undefined, 2]],
      [[29, "Ctrl", 1.25], [125, "Super", 1.25], [56, "Alt", 1.25], [57, "", 6.25], [100, "AltGr", 1.25], [126, "Super", 1.25], [127, "Menu", 1.25], [97, "Ctrl", 1.25],
       [105, "←", 1, 15.25], [108, "↓", 1], [106, "→", 1], [82, "0", 2, 18.5], [83, ".", 1]]];
    const out = [];
    rows.forEach((row, y) => { let x = 0; for (const k of row) { if (k[3] !== undefined) x = k[3]; out.push({ code: k[0], label: k[1], x, y, w: k[2], h: k[4] || 1 }); x += k[2] } });
    return out;
  }
  readonly property real sc: Theme.scale
  readonly property real u: Math.min(Math.floor((width - 16) / (boardW + 0.2)), Math.round(34 * sc))
  implicitHeight: Math.round(u * 6.4 + 100 * sc)

  // ---- live state ----
  property var held: ({})                    // code -> true
  property var order: []                     // codes in press order (the chord)
  property string chord: ""
  property int most: 0                       // most keys held at once in the current chord
  property real t0: 0
  property real t1: 0
  property int reps: 0
  property int delay: 0
  property real rate: 0
  function label(code) { const k = v.keys.find(x => x.code === code); return k ? (k.label || "Space") : "#" + code }
  function chordText() { return v.order.map(c => v.label(c)).join(" + ") }

  // keys go to the test field under the board (focused when the page opens, or by a click anywhere on the picture):
  // it types as usual and every key also lights the board; the field never eats Tab (leaves) and takes Esc (lights, no "back")
  Component.onCompleted: Qt.callLater(() => fld.forceActiveFocus())
  function press(e) {
    const c = e.nativeScanCode - 8, now = Date.now();
    if (e.isAutoRepeat) {
      if (!v.t1) { v.t1 = now; v.delay = now - v.t0; v.rate = 0; v.reps = 0 }
      else { v.reps++; v.rate = v.reps * 1000 / (now - v.t1) }
      return;
    }
    v.t0 = now; v.t1 = 0;
    if (Object.keys(v.held).length === 0) { v.order = []; v.most = 0 }
    const h = Object.assign({}, v.held); h[c] = true; v.held = h;
    if (v.order.indexOf(c) < 0) v.order = v.order.concat([c]);
    v.most = Math.max(v.most, Object.keys(h).length);
    v.chord = v.chordText();
  }
  function release(e) {
    if (e.isAutoRepeat) return;
    const h = Object.assign({}, v.held); delete h[e.nativeScanCode - 8]; v.held = h;
  }
  MouseArea { anchors.fill: parent; onClicked: fld.forceActiveFocus() }

  component Val: Text { color: Theme.text; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }

  Item {   // the board
    id: board
    width: v.boardW * v.u; height: 6.4 * v.u
    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(6 * v.sc) }
    Repeater {
      model: v.keys
      Rectangle {
        required property var modelData
        readonly property bool lit: !!v.held[modelData.code]
        x: modelData.x * v.u; y: modelData.y * v.u + (modelData.y > 0 ? v.u * 0.4 : 0)
        width: modelData.w * v.u - Math.round(4 * Theme.geo); height: modelData.h * v.u - Math.round(4 * Theme.geo); radius: Math.round(4 * v.sc)
        color: lit ? Theme.accent : "transparent"
        border.width: 1; border.color: lit ? Theme.accent : Theme.edge
        Text {
          anchors.centerIn: parent; text: parent.modelData.label
          width: parent.width - 2; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.Fit; minimumPixelSize: 6   // long caps (PRTSC, ALTGR) shrink to the key
          color: parent.lit ? Theme.accentInk : Theme.dim
          font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption
        }
      }
    }
  }

  Rectangle {   // the test field: type in the current layout
    id: fldBox
    width: board.width; height: Math.round(28 * v.sc); radius: Theme.radiusInner; color: "transparent"
    anchors { horizontalCenter: parent.horizontalCenter; top: board.bottom; topMargin: Math.round(8 * v.sc) }
    border.width: 1; border.color: fld.activeFocus ? Theme.accent : Theme.line
    Behavior on border.color { ColorAnimation { duration: Motion.fast } }
    TextInput {
      id: fld
      anchors { fill: parent; leftMargin: Math.round(10 * Theme.geo); rightMargin: Math.round(10 * Theme.geo) }
      verticalAlignment: TextInput.AlignVCenter; clip: true
      color: Theme.text; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: Theme.tBody
      Keys.onShortcutOverride: e => { e.accepted = e.key === Qt.Key_Backspace || e.key === Qt.Key_Escape }
      Keys.onPressed: e => { if (e.key !== Qt.Key_Tab && e.key !== Qt.Key_Backtab) v.press(e); if (!e.isAutoRepeat && length > 200) clear(); e.accepted = e.key === Qt.Key_Escape }
      Keys.onReleased: e => { v.release(e); e.accepted = false }
      onActiveFocusChanged: if (!activeFocus) { v.held = ({}); v.order = [] }
      Text { visible: !fld.text; anchors.verticalCenter: parent.verticalCenter; text: "Type here to test the layout and the keys…"; color: Theme.dim; font: fld.font }
    }
  }

  UiDotLine {   // dotted rule: the board + field block above, the readouts below
    anchors { left: fldBox.left; right: fldBox.right; bottom: strip.top; bottomMargin: Math.round(18 * v.sc) }
    strength: 0.4
  }
  Row {   // bottom strip: last chord · keys at once · repeat
    id: strip
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
    spacing: Math.round(28 * v.sc)
    Row { spacing: Math.round(8 * Theme.geo)
          UiCaption { text: "Last"; anchors.verticalCenter: parent.verticalCenter }
          Val { width: Math.round(150 * v.sc); elide: Text.ElideRight; text: v.chord || (fld.activeFocus ? "Press any key" : "Click to test")
                color: v.chord ? Theme.text : Theme.dim; anchors.verticalCenter: parent.verticalCenter } }
    Row { spacing: Math.round(8 * Theme.geo)
          UiCaption { text: "Keys"; anchors.verticalCenter: parent.verticalCenter }
          Item { width: Math.round(22 * v.sc); height: kn.height; anchors.verticalCenter: parent.verticalCenter
                 UiRollNum { id: kn; text: String(v.most); size: Theme.tBody; anchors.right: parent.right } } }
    Row { spacing: Math.round(8 * Theme.geo)
          UiCaption { text: "Repeat"; anchors.verticalCenter: parent.verticalCenter }
          Val { width: Math.round(110 * v.sc); text: v.delay ? v.delay + " ms · " + (v.rate ? Math.round(v.rate) : "…") + "/s" : "hold a key"
                color: v.delay ? Theme.text : Theme.dim; anchors.verticalCenter: parent.verticalCenter } }
  }
}

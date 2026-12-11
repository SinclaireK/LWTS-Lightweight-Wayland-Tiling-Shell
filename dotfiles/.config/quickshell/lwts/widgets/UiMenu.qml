// Context menu (Nothing look): glass plates with 1 px outline, mono caps rows, hairline separators, LED dot = on / current, caret = submenu.
// Fills its parent (the surface it lives on): a click outside, Esc or a finished action emits done(). Keys: up / down, right (open submenu),
// left (back, at the root = close), Enter, Esc. Items (array of plain objects):
// Rows 26 px (thin, user 2026-12-08: "not fat"), 12 px caps; tiles 64, icon strip 36: rare actions go into a "More" submenu, the common ones into one icon strip (Win11 style):
//   { strip: [{ icon, off?, act?, keep?, ask? }, ...] }   // one row of icon buttons (Cut Copy Rename Trash)
//   { label, icon?, hint?, on? (true/false = LED), off? (dimmed, not clickable), info? (plain text row, not selectable), sub?: [items], act?: function, keep?: true (stay open), sep?: true,
//     ask?: { title, text?, accept: function(text) } }   // ask = the plate turns into a one-line text field, Enter accepts
//   { strip: [...], tiles: true }   // the same buttons drawn as big tiles: { icon, label, image? (a picture instead of the icon), act, confirm? (first click arms, second runs) }
// `title` = caption over the first plate (mono caps + dotted leader). `ax` `ay` = where the menu opens (the cursor); submenus open to the right, or to the left when there is no room.
import QtQuick
import QtQuick.Effects
import qs.core

FocusScope {
  id: m
  property var items: []
  property real ax: 0
  property real ay: 0
  property int cw: Math.round(210 * Theme.geo)
  property string title: ""   // eyebrow of the first plate
  property bool shown: false   // set after creation: the plates settle in from the click point
  property string armed: ""    // key of a tile waiting for its confirming second click
  readonly property int headH: title !== "" ? 24 : 0
  signal done()
  function close(why) { done() }   // why: only for reading the code

  property var sels: [-1]      // selected row per open level
  property int stripSel: 0     // selected button while the selected row is an icon strip
  property var asking: null    // the ask object while a text field is shown
  readonly property var levels: {   // item arrays of the open levels
    const out = [items];
    for (let k = 0; k < sels.length - 1; k++) { const it = out[k][sels[k]]; if (it && it.sub) out.push(it.sub); else break }
    return out;
  }
  readonly property int deep: levels.length - 1
  function sel() { return sels[deep] }
  function rowH(it) { return it.sep ? Math.round(7 * Theme.geo) : it.tiles ? Math.round(64 * Theme.geo) : it.strip ? Math.round(32 * Theme.geo) : Math.max(22, Math.round(26 * Theme.geo)) }
  function hdr(k) { return k === 0 ? headH : 0 }   // only the first plate carries the title
  function plateH(arr, k) { let h = 8 + hdr(k); for (const it of arr) h += rowH(it); return h }
  function rowY(arr, i, k) { let y = 4 + hdr(k); for (let j = 0; j < i; j++) y += rowH(arr[j]); return y }
  function plateX(k) {   // levels go right, flip left when the screen edge is near
    let x = ax; const w = cw + 2;
    for (let i = 1; i <= k; i++) x = (x + w + cw > width && x - w >= 0) ? x - w : x + w;
    return Math.max(0, Math.min(x, width - cw));
  }
  function plateY(k) {
    let y = ay;
    for (let i = 1; i <= k; i++) y += rowY(levels[i - 1], sels[i - 1], i - 1) - 4;
    return Math.max(0, Math.min(y, height - plateH(levels[k], k)));
  }
  // plate rectangles for the host's blur region (a level that is not open = an empty rectangle)
  function bx(k) { return k < levels.length ? plateX(k) : 0 }
  function by(k) { return k < levels.length ? plateY(k) : 0 }
  function bw(k) { return k < levels.length ? cw : 0 }
  function bh(k) { return k < levels.length ? plateH(levels[k], k) : 0 }
  function setSel(k, i) {   // hover / keys: select row i on level k, cut deeper levels, open a submenu when the row has one
    const it = (levels[k] || [])[i]; if (!it || it.sep || it.info) return;   // a level that just closed can still get a hover event
    if (sels[k] !== i) { stripSel = 0; armed = "" }
    const s = sels.slice(0, k + 1); s[k] = i;
    if (it.sub && !it.off) s.push(-1);
    sels = s;
  }
  function activateStrip(k, i, j) {
    const it = (levels[k] || [])[i], b = it && it.strip ? it.strip[j] : null; if (!b || b.off) return;
    if (b.confirm) { const key = k + ":" + i + ":" + j; if (armed !== key) { armed = key; return } armed = "" }   // risky tile: the first click arms, the second runs
    if (b.ask) { asking = b.ask; return }
    if (b.act) b.act();
    if (!b.keep) close("action");
  }
  onStripSelChanged: armed = ""
  function activate(k, i) {
    const it = (levels[k] || [])[i]; if (!it || it.sep || it.off || it.info) return;
    if (it.sub) { const s = sels.slice(0, k + 1); s[k] = i; s.push(0); sels = s; return }
    if (it.ask) { asking = it.ask; return }
    if (it.act) it.act();
    if (!it.keep) close("action");
  }
  function step(d) {
    const arr = levels[deep]; let i = sel();
    for (let n = 0; n < arr.length; n++) { i = (i + d + arr.length) % arr.length; if (!arr[i].sep && !arr[i].off && !arr[i].info) break }
    if (i === sel() && (arr[i].off || arr[i].info)) return;
    setSel(deep, i);
  }
  Keys.onPressed: e => {
    if (asking) { if (e.key === Qt.Key_Escape) { asking = null; e.accepted = true } return }
    const cur = levels[deep][sel()], strip = cur && cur.strip ? cur.strip : null;
    if (strip && e.key === Qt.Key_Left && stripSel > 0) { stripSel--; e.accepted = true; return }
    if (strip && e.key === Qt.Key_Right && stripSel < strip.length - 1) { stripSel++; e.accepted = true; return }
    if (strip && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)) { activateStrip(deep, sel(), stripSel); e.accepted = true; return }
    if (e.key === Qt.Key_Escape) close("esc");
    else if (e.key === Qt.Key_Down) step(1);
    else if (e.key === Qt.Key_Up) step(-1);
    else if (e.key === Qt.Key_Right) { const it = levels[deep][sel()]; if (it && it.sub) activate(deep, sel()) }
    else if (e.key === Qt.Key_Left) { if (deep > 0) sels = sels.slice(0, deep); else close("left-at-root") }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (sel() >= 0) activate(deep, sel()) }
    else return;
    e.accepted = true;
  }

  // The host puts the menu on its own full-output surface (Overlay, exclusive keyboard): a click anywhere else lands on the closer below,
  // so no focus bookkeeping is needed (closing on focus changes of a Bottom layer surface killed the menu under the click).
  Component.onCompleted: { forceActiveFocus(); shown = true }

  MouseArea {   // outside: any click closes
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onPressed: m.close("click-out")
  }

  Repeater {
    id: plates
    model: m.levels.length
    Item {
      id: plate
      required property int index
      readonly property var arr: m.levels[index]
      readonly property bool last: index === m.deep
      x: m.plateX(index); y: m.plateY(index)
      width: m.cw; height: askHere ? Math.round(70 * Theme.geo) : m.plateH(arr, index)
      readonly property bool askHere: !!m.asking && last
      opacity: m.shown ? 1 : 0   // settle in: fade + a small scale about the click point (submenus: about their own edge)
      Behavior on opacity { NumberAnimation { duration: Motion.duration } }
      transform: Scale {
        origin.x: plate.index === 0 ? Math.max(0, Math.min(plate.width, m.ax - plate.x)) : 0
        origin.y: plate.index === 0 ? Math.max(0, Math.min(plate.height, m.ay - plate.y)) : 0
        xScale: m.shown ? 1 : 0.94; yScale: m.shown ? 1 : 0.94
        Behavior on xScale { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
        Behavior on yScale { NumberAnimation { duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
      }
      MultiEffect {   // soft drop shadow; the face is its source (invisible itself), so the translucent plate is drawn once
        source: face; anchors.fill: face
        shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.55); shadowBlur: 1.0; shadowVerticalOffset: 12   // the numbers of Ryoku's menu shadow
        blurMax: 48; autoPaddingEnabled: true
      }
      Rectangle {
        id: face
        anchors.fill: parent; visible: false
        radius: Theme.radius   // a plate like the bar and the drops
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Prefs.blurOn ? Math.max(Prefs.opacityL0, 0.6) : Math.max(Prefs.opacityL0, 0.96))   // follows the transparency preset, so the niri blur shows through
        border.color: Theme.glassLine; border.width: 1   // the same faint frame as the drops
      }
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }   // clicks on a plate never reach the closer below

      Item {   // eyebrow: the title in mono caps, a dotted leader running to the edge
        visible: plate.index === 0 && m.headH > 0 && !plate.askHere
        x: 10; y: 4; width: parent.width - Math.round(20 * Theme.geo); height: m.headH
        UiCaption { id: eyebrow; anchors.verticalCenter: parent.verticalCenter; text: m.title }
        UiDotLine { anchors.verticalCenter: parent.verticalCenter; x: eyebrow.width + 8; width: Math.max(0, parent.width - eyebrow.width - Math.round(8 * Theme.geo)) }
      }

      Column {
        visible: !plate.askHere
        x: 4; y: 4 + m.hdr(plate.index); width: parent.width - Math.round(8 * Theme.geo)
        Repeater {
          model: plate.arr
          Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool picked: m.sels[plate.index] === index
            width: parent.width; height: m.rowH(modelData)
            UiDotLine { visible: !!row.modelData.sep; anchors.verticalCenter: parent.verticalCenter; width: parent.width }
            Rectangle {
              visible: !row.modelData.sep && !row.modelData.strip && row.picked && !row.modelData.off
              anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1; radius: Theme.radiusCtl; color: Theme.fillHover   // the bar's hover plate: fill only
            }
            Row {   // icon strip: equal buttons in one row
              visible: !!row.modelData.strip
              anchors.fill: parent
              Repeater {
                model: row.modelData.strip || []
                Item {
                  id: sb
                  required property var modelData
                  required property int index
                  width: row.width / (row.modelData.strip ? row.modelData.strip.length : 1); height: row.height
                  readonly property bool hot: row.picked && m.stripSel === index && !modelData.off
                  readonly property bool tile: !!row.modelData.tiles
                  readonly property bool arm: m.armed === plate.index + ":" + row.index + ":" + index
                  readonly property bool pic: tile && !!modelData.image
                  Rectangle {
                    anchors.fill: parent; anchors.margins: sb.tile ? 2 : 1; radius: Theme.radiusInner
                    color: sb.hot || sb.arm ? Theme.fillHover : "transparent"
                    border.width: sb.tile ? 1 : 0; border.color: sb.arm ? Theme.accent : Theme.edge
                  }
                  Image {   // a picture tile (the current wallpaper): cropped, small decode
                    visible: sb.pic; x: 6; y: 6; width: parent.width - Math.round(12 * Theme.geo); height: Math.round(28 * Theme.geo)
                    source: sb.pic ? sb.modelData.image : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true
                    sourceSize.width: 160; sourceSize.height: 80
                  }
                  Icon {
                    visible: !sb.pic
                    x: (parent.width - width) / 2; y: sb.tile ? 8 : (parent.height - height) / 2
                    name: sb.modelData.icon || ""; font.pixelSize: sb.tile ? 20 : 16; color: sb.arm ? Theme.accent : Theme.text; opacity: sb.modelData.off ? 0.35 : 1
                  }
                  Text {
                    visible: sb.tile
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(6 * Theme.geo)
                    text: sb.arm ? "SURE?" : (sb.modelData.label || ""); color: sb.arm ? Theme.accent : Theme.dim
                    font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tCaption
                  }
                  MouseArea {
                    anchors.fill: parent; hoverEnabled: true; enabled: !!sb.modelData && !sb.modelData.off
                    onEntered: { if (!sb.modelData || !row.modelData) return; m.setSel(plate.index, row.index); m.stripSel = sb.index }   // a level that just closed has no data any more
                    onClicked: if (sb.modelData && row.modelData) m.activateStrip(plate.index, row.index, sb.index)
                  }
                }
              }
            }
            Item {
              visible: !row.modelData.sep && !row.modelData.strip
              anchors.fill: parent; opacity: row.modelData.off ? 0.4 : 1
              Rectangle {   // LED: lit = on, ring = off (only rows that carry a state)
                visible: row.modelData.on !== undefined
                x: 12; anchors.verticalCenter: parent.verticalCenter; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo)
                color: row.modelData.on ? Theme.accent : "transparent"
                border.color: row.modelData.on ? Theme.accent : Theme.edge; border.width: 1
              }
              Icon {
                visible: row.modelData.on === undefined && !!row.modelData.icon
                x: 10; anchors.verticalCenter: parent.verticalCenter
                name: row.modelData.icon || ""; font.pixelSize: Theme.tTitle3; color: Theme.dim
              }
              Text {
                x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - Math.round(32 * Theme.geo) - Math.round(26 * Theme.geo)
                text: row.modelData.label || ""; elide: Text.ElideRight
                color: Theme.text; font.family: Theme.label; font.capitalization: Font.AllUppercase
                font.pixelSize: Theme.tCallout
              }
              UiCaption {
                visible: !!row.modelData.hint && !row.modelData.sub
                anchors.right: parent.right; anchors.rightMargin: Math.round(6 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.hint || ""
              }
              Icon {
                visible: !!row.modelData.sub
                anchors.right: parent.right; anchors.rightMargin: Math.round(10 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                name: "caret-right"; font.pixelSize: Theme.tCallout; color: Theme.dim
              }
            }
            scale: rma.pressed && !row.modelData.strip ? 0.97 : 1   // a small press, like Ryoku's rows
            Behavior on scale { NumberAnimation { duration: Motion.duration / 2; easing.type: Easing.OutCubic } }
            MouseArea {
              id: rma
              anchors.fill: parent; enabled: !row.modelData.sep && !row.modelData.info && !row.modelData.strip   // a strip / tile row: its own buttons take the clicks (this area lay on top and only closed the menu)
              hoverEnabled: true
              onEntered: if (!row.modelData.off) m.setSel(plate.index, row.index)
              onClicked: m.activate(plate.index, row.index)
            }
          }
        }
      }

      Item {   // ask: one-line field
        visible: plate.askHere
        anchors.fill: parent; anchors.margins: Math.round(10 * Theme.geo)
        UiCaption { id: askCap; text: m.asking ? m.asking.title : "" }
        Rectangle {
          anchors.top: askCap.bottom; anchors.topMargin: Math.round(6 * Theme.geo); width: parent.width; height: Math.round(24 * Theme.geo)
          radius: Theme.radiusInner; color: "transparent"; border.color: Theme.edge; border.width: 1
          TextInput {
            id: field
            anchors.fill: parent; anchors.leftMargin: Math.round(8 * Theme.geo); anchors.rightMargin: Math.round(8 * Theme.geo); verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
            font.family: Theme.label; font.pixelSize: Theme.tSecond; clip: true
            text: m.asking ? (m.asking.text || "") : ""
            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
            Keys.onReturnPressed: { const a = m.asking; if (a && text.trim() !== "") { a.accept(text.trim()); m.close("ask-accept") } }
            Keys.onEnterPressed: { const a = m.asking; if (a && text.trim() !== "") { a.accept(text.trim()); m.close("ask-accept") } }
            Keys.onEscapePressed: m.asking = null
          }
        }
        UiCaption { anchors.bottom: parent.bottom; text: "ENTER OK · ESC BACK" }
      }
    }
  }
}

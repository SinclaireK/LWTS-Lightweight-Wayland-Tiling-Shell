// Spotlight notes (launcher browse "notes", the notes icon / Ctrl+2; user 2026-11-26: the same structure as the clipboard view).
// The list on the left (the Spotlight field filters it; "New note" on top), the picked note's editor on the right. No own filter field, no boxes.
// Data = the notes module's `Notes` (loaded behind a Loader: the base never imports a module directly). Typing in the editor saves as you type;
// a note left empty is removed, a changed one goes to the top and is named from its first line (same rules as popups/NotesPane.qml).
// Keys (forwarded by Launcher.qml while the field has focus): ↑ ↓ pick, Enter = edit (or create on "New note"), Ctrl+N new, Delete twice removes,
// PgUp / PgDn pages. In the editor: Esc = back to the list, Ctrl+Space = tick / make a box, Ctrl+V = paste (a picture becomes an image line),
// F1 = key hints, F2 = the note's images; right click = Paste / Copy / Cut / Select all; drop image files onto it. Pages of 8, never scrolls.
// Functions are the old NotesPane's (popups/NotesPane.qml, parked): Mac structure, LWTS look, our features (user 2026-11-26).
import QtQuick
import QtQuick.Layouts
import "../modules/notes"
import "../popups"   // NotesAside (images / key hints over the editor)
import qs.core
import qs.services
import qs.widgets

RowLayout {
  id: n
  spacing: Math.round(12 * Theme.geo)
  property string q: ""
  property int sel: 0            // 0 = "New note", 1.. = notes of this page
  property int page: 0
  property bool armed: false
  property var editing: 0        // id shown in the editor
  property string loaded: ""
  property bool loading: false
  signal back()                  // the editor gives the keys back to the Spotlight field
  property string aside: ""      // "" | "images" | "hints" (NotesAside over the editor)
  function toggleAside(m) { aside = aside === m ? "" : m }
  function imgUrl(x) { return Notes.imgUrl(editing, x) }
  readonly property var curImages: { const x = Notes.get(editing); return x ? Notes.imagesIn(x.text) : [] }
  property string hint: ""
  function say(t) { hint = t; hintTimer.restart() }
  Timer { id: hintTimer; interval: 2500; onTriggered: n.hint = "" }
  function tickLine() {   // Ctrl+Space: flip "[ ]" <-> "[x]" on the cursor's line, or make the line a box
    const pos = ed.cursorPosition, ls = ed.text.split("\n"), li = ed.text.substring(0, pos).split("\n").length - 1;
    const m = ls[li].match(/^(\s*)\[( |x|X)\](.*)$/);
    ls[li] = m ? m[1] + "[" + (m[2] === " " ? "x" : " ") + "]" + m[3] : "[ ] " + ls[li];
    ed.text = ls.join("\n"); ed.cursorPosition = Math.min(pos + (m ? 0 : 4), ed.length);
    Sounds.play(m ? "task-check" : "task-add")
  }
  function pasteHere() { Notes.pasteImage(editing) }   // a picture becomes an image line; no picture -> the text is pasted (onPasteDone)
  function dropImage(name) { ed.text = ed.text.split("\n").filter(l => l.indexOf("(images/" + name + ")") < 0).join("\n") }
  Connections {
    target: Notes
    function onImageReady(id, name) {
      if (id !== n.editing) return;
      const pos = ed.cursorPosition, lead = pos === 0 || ed.text.charAt(pos - 1) === "\n" ? "" : "\n";
      ed.insert(pos, lead + "![](images/" + name + ")\n"); n.say("Image added")
    }
    function onPasteDone(id, code) { if (id === n.editing && code !== 0) ed.paste() }
  }
  readonly property int per: 8
  readonly property var all: Notes.items.filter(x => q === "" || (x.text || "").toLowerCase().indexOf(q.toLowerCase()) >= 0)
  readonly property int pages: Math.max(1, Math.ceil(all.length / per))
  readonly property var shown: all.slice(page * per, (page + 1) * per)
  readonly property var cur: sel > 0 ? shown[sel - 1] || null : null
  function titleOf(t) { const l = (t || "").split("\n").filter(s => s.trim() !== "" && !/^\s*!\[/.test(s)); return l.length ? l[0].replace(/^[#>*\-\s]*(\[[ xX]\]\s*)?/, "") : "" }
  function subOf(t) { const l = (t || "").split("\n").filter(s => s.trim() !== "" && !/^\s*!\[/.test(s)); return l.length > 1 ? l[1].replace(/^[#>*\-\s]*(\[[ xX]\]\s*)?/, "") : "" }
  onQChanged: { page = 0; sel = all.length ? 1 : 0; Qt.callLater(follow) }
  onCurChanged: Qt.callLater(follow)   // later: follow() may park (bump / remove) a note, which changes `all` -> `cur` (binding loop when run inline)
  Component.onCompleted: { Notes.reload(); sel = all.length ? 1 : 0; follow() }
  Component.onDestruction: park()
  Connections { target: Notes; function onReadyChanged() { if (Notes.ready && !n.editing) { n.sel = n.all.length ? 1 : 0; n.follow() } } }
  Timer { id: disarm; interval: 2500; onTriggered: n.armed = false }

  function load(id) { const x = Notes.get(id); editing = 0; loading = true; ed.text = x ? x.text : ""; loading = false; loaded = ed.text; editing = x ? id : 0; aside = "" }
  function park() {
    if (!editing) return;
    const id = editing, x = Notes.get(id); editing = 0;
    if (!x) return;
    if (x.text.trim() === "") { Notes.remove(id); return }
    if (x.text !== loaded) { Notes.touch(id); Notes.renameFromTitle(id) }
  }
  function follow() { const id = cur ? cur.id : 0; if (id === editing) return; park(); load(id) }
  function create() { park(); const id = Notes.add(); page = 0; sel = 1; load(id); Qt.callLater(() => ed.forceActiveFocus()) }
  function openId(id) { const i = all.findIndex(x => x.id === id); if (i < 0) return; page = Math.floor(i / per); sel = i % per + 1; follow(); Qt.callLater(() => { ed.forceActiveFocus(); ed.cursorPosition = ed.length }) }
  function go(d) { page = Math.max(0, Math.min(pages - 1, page + d)); sel = shown.length ? 1 : 0 }
  function move(d) {
    const i = sel + d;
    if (i < 0) { if (page > 0) { page--; sel = shown.length } return }
    if (i > shown.length) { if (page < pages - 1) { page++; sel = 1 } return }
    sel = i;
  }
  function handleKey(e) {
    if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_N) create();
    else if (e.key === Qt.Key_Down) move(1); else if (e.key === Qt.Key_Up) move(-1);
    else if (e.key === Qt.Key_PageDown) go(1); else if (e.key === Qt.Key_PageUp) go(-1);
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (sel === 0) create(); else { ed.forceActiveFocus(); ed.cursorPosition = ed.length } }
    else if (e.key === Qt.Key_Delete && cur) {
      if (!armed) { armed = true; disarm.restart() } else { armed = false; const id = cur.id; editing = 0; Notes.remove(id); sel = Math.max(0, Math.min(sel, shown.length - 1)) }
    }
    else return false;
    return true;
  }

  Item {   // the list
    Layout.preferredWidth: Math.round(n.width * 0.42); Layout.alignment: Qt.AlignTop
    implicitHeight: col.implicitHeight + (n.pages > 1 ? Math.round(14 * Theme.geo) : 0)
    WheelHandler { onWheel: e => n.go(e.angleDelta.y > 0 ? -1 : 1) }
    Column {
      id: col
      width: parent.width
      MouseArea {   // "New note" (Mac: the compose button), always the first row
        width: col.width; height: Math.round(30 * Theme.geo)
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onEntered: n.sel = 0
        onClicked: n.create()
        Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: "transparent"; border.width: 1; border.color: n.sel === 0 ? Theme.text : "transparent" }
        Row {
          anchors { left: parent.left; leftMargin: Math.round(9 * Theme.geo); verticalCenter: parent.verticalCenter }
          spacing: Math.round(9 * Theme.geo)
          Icon { anchors.verticalCenter: parent.verticalCenter; name: "note-pencil"; color: n.sel === 0 ? Theme.text : Theme.dim }
          Text { anchors.verticalCenter: parent.verticalCenter; text: "New note"; color: n.sel === 0 ? Theme.text : Theme.dim
                 font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }
        }
      }
      Repeater {
        model: n.shown
        MouseArea {
          id: row
          required property var modelData
          required property int index
          readonly property bool picked: n.sel === index + 1
          width: col.width; height: Math.round(40 * Theme.geo)
          hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onEntered: n.sel = index + 1
          onWheel: w => n.go(w.angleDelta.y > 0 ? -1 : 1)
          onClicked: { n.sel = index + 1; ed.forceActiveFocus() }
          Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: "transparent"; border.width: 1
                      border.color: row.picked ? (n.armed ? Theme.red : Theme.text) : "transparent" }
          Rectangle { visible: !row.picked; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Math.round(9 * Theme.geo); rightMargin: Math.round(9 * Theme.geo) } height: 1; color: Theme.line }
          Column {
            anchors { left: parent.left; right: parent.right; leftMargin: Math.round(9 * Theme.geo); rightMargin: Math.round(9 * Theme.geo); verticalCenter: parent.verticalCenter }
            spacing: 2
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                   text: n.titleOf(row.modelData.text) || "Empty note"; color: row.picked ? Theme.text : Theme.dim
                   font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tBody }
            RowLayout {
              visible: n.subOf(row.modelData.text) !== "" || boxes > 0 || imgs > 0   // a one-line note: the title alone, centred
              width: parent.width; spacing: Math.round(6 * Theme.geo)
              readonly property int boxes: (row.modelData.text.match(/^\s*\[( |x|X)\]/gm) || []).length
              readonly property int ticked: (row.modelData.text.match(/^\s*\[(x|X)\]/gm) || []).length
              readonly property int imgs: Notes.imagesIn(row.modelData.text).length
              Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText
                     text: n.subOf(row.modelData.text); color: Theme.dim; opacity: 0.8
                     font.family: Theme.font; font.pixelSize: Theme.tBody }
              UiCaption { visible: parent.boxes > 0; text: parent.ticked + "/" + parent.boxes }   // tasks ticked / all
              UiCaption { visible: parent.imgs > 0; text: "IMG " + parent.imgs }
            }
          }
        }
      }
    }
    Row {
      visible: n.pages > 1
      anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
      spacing: Math.round(5 * Theme.geo)
      Repeater { model: n.pages; Rectangle { required property int index; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.text; opacity: index === n.page ? 1 : 0.2
                                             MouseArea { anchors { fill: parent; margins: -5 } onClicked: n.go(parent.index - n.page) } } }
    }
  }
  Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.line }   // hairline
  ColumnLayout {   // the editor of the picked note (Mac: the right pane): toolbar on top, the text below; saves as you type
    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: Math.round(300 * Theme.geo)
    spacing: Math.round(6 * Theme.geo)
    RowLayout {   // toolbar (Mac Notes: the editor's toolbar; ours: status, hints, images, + image, folder)
      Layout.fillWidth: true; spacing: Math.round(4 * Theme.geo)
      UiCaption { visible: n.editing !== 0; text: n.hint !== "" ? n.hint : (Notes.dirty ? "Saving…" : "Saved"); color: n.hint !== "" || !Notes.dirty ? Theme.text : Theme.dim }
      Item { Layout.fillWidth: true }
      UiButton { text: "?"; flat: true; on: n.aside === "hints"; onClicked: n.toggleAside("hints") }
      UiButton { visible: n.curImages.length > 0; text: "Images " + n.curImages.length; flat: true; on: n.aside === "images"; onClicked: n.toggleAside("images") }
      UiButton { visible: n.editing !== 0; text: "+ Image"; flat: true; onClicked: Notes.pickImage(n.editing) }
      UiButton { text: "Folder"; flat: true; onClicked: Notes.openFolder() }
    }
    UiDotLine { Layout.fillWidth: true }
    Item {
      id: box
      Layout.fillWidth: true; Layout.fillHeight: true
      MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; enabled: n.editing !== 0; onClicked: { ed.forceActiveFocus(); menu.opened = false } }
      TapHandler { acceptedButtons: Qt.RightButton; enabled: n.editing !== 0
                   onTapped: pt => { ed.forceActiveFocus(); menu.x = Math.min(pt.position.x, box.width - menu.width - 4); menu.y = Math.min(pt.position.y, box.height - menu.height - 4); menu.opened = true } }
      Flickable {   // a long note scrolls inside the editor only
        id: fl
        anchors { fill: parent; margins: Math.round(4 * Theme.geo) }
        contentHeight: Math.max(ed.implicitHeight, height); clip: true; boundsBehavior: Flickable.StopAtBounds
        TextEdit {
          id: ed
          width: fl.width; height: Math.max(implicitHeight, fl.height)
          enabled: !!n.editing
          wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
          color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
          font.family: Theme.font; font.pixelSize: Theme.tBody
          onTextChanged: if (!n.loading && n.editing) Notes.setText(n.editing, text)
          onCursorRectangleChanged: { const r = cursorRectangle; if (r.y < fl.contentY) fl.contentY = r.y; else if (r.y + r.height > fl.contentY + fl.height) fl.contentY = r.y + r.height - fl.height }
          Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { if (menu.opened) menu.opened = false; else if (n.aside !== "") n.aside = ""; else n.back() }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Space) n.tickLine()
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_V) n.pasteHere()
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_N) n.create()
            else if (e.key === Qt.Key_F1) n.toggleAside("hints")
            else if (e.key === Qt.Key_F2 && n.curImages.length > 0) n.toggleAside("images")
            else return
            e.accepted = true
          }
          Text { visible: ed.text === "" && n.editing !== 0; text: "Write here…\n[ ] a task"; color: Theme.dim; font.family: ed.font.family; font.pixelSize: ed.font.pixelSize }
        }
      }
      Text { visible: !n.editing; anchors.centerIn: parent; text: n.all.length ? "" : "No notes"; color: Theme.dim
             font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }
      Rectangle {   // images / key hints over the editor
        anchors.fill: parent; visible: n.aside !== ""; z: 15; radius: Theme.radiusInner; color: Theme.surface
        border.width: 1; border.color: Theme.edge
        NotesAside { anchors { fill: parent; margins: Math.round(10 * Theme.geo) } pane: n }
      }
      Rectangle {   // right-click menu (Nothing: outlined, mono caps)
        id: menu
        property bool opened: false
        visible: opened; z: 10; width: Math.round(150 * Theme.geo); height: menuCol.implicitHeight + Math.round(8 * Theme.geo)
        radius: Theme.radiusInner; color: Theme.surface; border.width: 1; border.color: Theme.edge
        Column {
          id: menuCol
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: Math.round(4 * Theme.geo) }
          Repeater {
            model: [["Paste", "paste"], ["Copy", "copy"], ["Cut", "cut"], ["Select all", "all"]]
            Rectangle {
              id: mi
              required property var modelData
              width: menuCol.width; height: Math.round(26 * Theme.geo); radius: Theme.radiusCtl
              color: miMa.containsMouse ? Theme.fillHover : "transparent"
              UiCaption { anchors { left: parent.left; leftMargin: Math.round(8 * Theme.geo); verticalCenter: parent.verticalCenter } text: mi.modelData[0]; color: Theme.text }
              MouseArea {
                id: miMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { menu.opened = false; ed.forceActiveFocus(); const a = mi.modelData[1]
                             if (a === "paste") n.pasteHere(); else if (a === "copy") ed.copy(); else if (a === "cut") ed.cut(); else ed.selectAll() }
              }
            }
          }
        }
      }
      DropArea {   // drop image files onto the editor
        anchors.fill: parent; enabled: !!n.editing
        onDropped: drop => { for (const u of drop.urls) Notes.importImage(n.editing, decodeURIComponent(String(u).replace(/^file:\/\//, ""))) }
      }
    }
  }
}

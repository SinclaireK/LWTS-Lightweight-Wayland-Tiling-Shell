// Spotlight clipboard history (launcher browse "clip", the clipboard icon / Ctrl+3; Mac structure, user 2026-11-26): the list on the left, a preview of the picked item on the right.
// Data = the clipboard module's `Clip` (loaded only while the module is on: the base never imports a module directly, Launcher uses a Loader).
// The launcher's search field filters (`q`). Starred items first, no filter chips (Mac has none). Pages of 8, never scrolls (PgUp / PgDn, wheel, dots).
// Keys (forwarded by Launcher.qml): ↑ ↓ pick, Enter copies it back and closes, Delete removes, Ctrl+D star. Nothing look: the pick = an outline.
import QtQuick
import QtQuick.Layouts
import "../modules/clipboard"
import qs.core
import qs.widgets

RowLayout {
  id: c
  spacing: Math.round(12 * Theme.geo)
  property string q: ""
  property string kind: "all"
  property int sel: 0
  property int page: 0
  signal done()
  readonly property int per: 8
  readonly property var all: {
    const s = q.toLowerCase(), out = [];
    for (let i = 0; i < Clip.items.length; i++) {
      const x = Clip.items[i];
      if (s === "" || (x.t === "text" && x.s.toLowerCase().indexOf(s) >= 0) || (x.t === "image" && "image".indexOf(s) >= 0)) out.push({ i, x });
    }
    return out.filter(o => o.x.fav).concat(out.filter(o => !o.x.fav));   // starred first
  }
  readonly property var cur: shown[sel] || null
  readonly property int pages: Math.max(1, Math.ceil(all.length / per))
  readonly property var shown: all.slice(page * per, (page + 1) * per)
  onQChanged: { sel = 0; page = 0 }
  onKindChanged: { sel = 0; page = 0 }
  function go(d) { page = Math.max(0, Math.min(pages - 1, page + d)); sel = 0 }
  function move(d) {
    const i = sel + d;
    if (i < 0) { if (page > 0) { page--; sel = per - 1 } return }
    if (i >= shown.length) { if (page < pages - 1) { page++; sel = 0 } return }
    sel = i;
  }
  function pick(k) { const it = shown[k]; if (it) { Clip.copy(it.i); done() } }
  function handleKey(e) {
    if (e.key === Qt.Key_Down) move(1); else if (e.key === Qt.Key_Up) move(-1);
    else if (e.key === Qt.Key_PageDown) go(1); else if (e.key === Qt.Key_PageUp) go(-1);
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) pick(sel);
    else if (e.key === Qt.Key_Delete) { const it = shown[sel]; if (it) Clip.remove(it.i) }
    else if (e.key === Qt.Key_D && (e.modifiers & Qt.ControlModifier)) { const it = shown[sel]; if (it) Clip.toggleFav(it.i) }
    else return false;
    return true;
  }

  Item {   // the list
    Layout.preferredWidth: Math.round(c.width * 0.48); Layout.alignment: Qt.AlignTop
    implicitHeight: col.implicitHeight + (c.pages > 1 ? Math.round(14 * Theme.geo) : 0)
    WheelHandler { onWheel: e => c.go(e.angleDelta.y > 0 ? -1 : 1) }
    Column {
      id: col
      width: parent.width
      spacing: 2
      Repeater {
        model: c.shown
        MouseArea {
          id: row
          required property var modelData
          required property int index
          readonly property bool picked: c.sel === index
          width: col.width; height: Math.round(30 * Theme.geo)
          hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onEntered: c.sel = index
          onWheel: w => c.go(w.angleDelta.y > 0 ? -1 : 1)   // a MouseArea eats the wheel
          onClicked: c.pick(index)
          Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: "transparent"; border.width: 1; border.color: row.picked ? Theme.text : "transparent" }
          Row {
            anchors { left: parent.left; leftMargin: Math.round(9 * Theme.geo); right: star.left; rightMargin: Math.round(8 * Theme.geo); verticalCenter: parent.verticalCenter }
            spacing: Math.round(9 * Theme.geo)
            Rectangle { visible: row.modelData.x.t === "text"; anchors.verticalCenter: parent.verticalCenter; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2
                        color: row.picked ? Theme.accent : Theme.dim; opacity: row.picked ? 1 : 0.35 }
            Image { visible: row.modelData.x.t === "image"; width: visible ? Math.round(26 * Theme.geo) : 0; height: Math.round(22 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                    source: visible ? "file://" + row.modelData.x.f : ""; sourceSize: Qt.size(52, 44); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Text {
              anchors.verticalCenter: parent.verticalCenter; width: parent.width - Math.round(20 * Theme.geo)
              elide: Text.ElideRight; maximumLineCount: 1
              text: row.modelData.x.t === "text" ? row.modelData.x.s.replace(/\s+/g, " ").trim() : "Image"
              color: row.picked ? Theme.text : Theme.dim
              font.family: Theme.font; font.pixelSize: Theme.tBody
            }
          }
          Icon { id: star; anchors { right: parent.right; rightMargin: Math.round(9 * Theme.geo); verticalCenter: parent.verticalCenter }
                 visible: !!row.modelData.x.fav || row.picked; name: "star"; fill: !!row.modelData.x.fav; color: row.modelData.x.fav ? Theme.text : Theme.dim
                 MouseArea { anchors { fill: parent; margins: -4 } onClicked: Clip.toggleFav(row.modelData.i) } }
        }
      }
      UiCaption { visible: c.all.length === 0; text: Clip.ready ? "Nothing here yet" : "…"; leftPadding: Math.round(9 * Theme.geo) }
    }
    Row {
      visible: c.pages > 1
      anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
      spacing: Math.round(5 * Theme.geo)
      Repeater { model: c.pages; Rectangle { required property int index; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2; color: Theme.text; opacity: index === c.page ? 1 : 0.2
                                             MouseArea { anchors { fill: parent; margins: -5 } onClicked: { c.page = parent.index; c.sel = 0 } } } }
    }
  }
  Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.line; visible: !!c.cur }   // hairline
  Item {   // preview of the picked item (Mac: the right pane)
    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: Math.round(120 * Theme.geo)
    visible: !!c.cur
    Text {
      visible: !!c.cur && c.cur.x.t === "text"
      anchors { fill: parent; margins: Math.round(4 * Theme.geo) }
      text: c.cur && c.cur.x.t === "text" ? c.cur.x.s : ""
      wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 14
      color: Theme.text; font.family: Theme.mono; font.pixelSize: Theme.tBody
    }
    Image {
      visible: !!c.cur && c.cur.x.t === "image"
      anchors { fill: parent; margins: Math.round(4 * Theme.geo) }
      source: visible ? "file://" + c.cur.x.f : ""; fillMode: Image.PreserveAspectFit; asynchronous: true
      sourceSize: Qt.size(560, 400)
    }
  }
}

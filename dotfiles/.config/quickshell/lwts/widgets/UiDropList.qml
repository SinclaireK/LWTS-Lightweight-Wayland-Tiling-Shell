// Drop-down list that GROWS OUT OF its pop-up button (the old bar-Settings look, user 2026-12-01): same width as the button,
// rows as tall as the button, mono caps text exactly where the button's text was, a check where its ⇅ was, the current row
// sits on the button; the list unfolds (Motion.unfold / unfoldCurve) and folds back into the button on close.
// Fills its parent (the window surface). open(button, row) with row = { opts: [[id, "Label"], ..], get(), set(id) }.
// The owner hides its button while `src === button` (it IS the list now). Keys: up / down, Enter / Space, Esc; letters jump.
import QtQuick
import qs.core

MouseArea {
  id: dl
  anchors.fill: parent
  readonly property int rowH: Math.round(24 * Theme.geo)
  readonly property bool isOpen: row !== null
  property var row: null              // the open pop-up row; null = closed
  property Item src: null             // the button the list grew out of (kept until the fold-back ends)
  property var opts: []               // kept after closing, so the fold-back still shows text
  property int idx: 0
  property bool unf: false            // false = at the button's rect, true = full list
  property bool keep: false           // drawn
  property bool jump: false
  property rect b: Qt.rect(0, 0, 0, 0)
  property real lx: 0
  property real ly: 0
  property real lw: 0
  property Item prevFocus: null
  readonly property real fullH: Math.min(opts.length * rowH, 10 * rowH)
  visible: keep
  enabled: isOpen
  z: 50
  onClicked: close()

  function open(item, r) {
    if (!item || !r || !r.opts || !r.opts.length) return;
    const o = r.opts, cur = Math.max(0, o.findIndex(x => String(x[0]) === String(r.get())));
    const pt = item.mapToItem(dl, 0, 0), h = Math.min(o.length * rowH, 10 * rowH);
    jump = true; unf = false; b = Qt.rect(pt.x, pt.y, item.width, item.height); jump = false;
    lw = item.width; lx = pt.x;
    ly = Math.max(4, Math.min(dl.height - h - 4, pt.y + (item.height - rowH) / 2 - Math.min(cur, Math.floor(h / rowH) - 1) * rowH));
    offT.stop(); if (src && src !== item) src.opacity = 1;
    opts = o; idx = cur; src = item; row = r; keep = true;
    item.opacity = 0;   // the button IS the list now; it comes back when the list has folded into it
    prevFocus = (Window.window && Window.window.activeFocusItem) || null;
    keys.forceActiveFocus();
    goT.restart();   // one frame at the button first, then unfold
  }
  function close() { if (!row) return; goT.stop(); row = null; unf = false; offT.restart(); if (prevFocus) prevFocus.forceActiveFocus() }
  function apply() { const r = row; if (r) r.set(opts[idx][0]); close() }
  Timer { id: goT; interval: 30; onTriggered: if (dl.row) dl.unf = true }
  Timer { id: offT; interval: Motion.dropClose + 20; onTriggered: if (!dl.row) { dl.keep = false; if (dl.src) dl.src.opacity = 1; dl.src = null } }

  Item {
    id: keys
    property string typed: ""
    Timer { id: typeT; interval: 900; onTriggered: keys.typed = "" }
    Keys.onPressed: e => {
      if (!dl.row) return;
      const n = dl.opts.length;
      if (e.key === Qt.Key_Escape) dl.close();
      else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) dl.idx = Math.min(n - 1, dl.idx + 1);
      else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) dl.idx = Math.max(0, dl.idx - 1);
      else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) dl.apply();
      else if (e.text && e.text.trim()) {
        keys.typed += e.text.toLowerCase(); typeT.restart();
        const j = dl.opts.findIndex(o => String(o[1]).toLowerCase().startsWith(keys.typed));
        if (j >= 0) dl.idx = j;
      } else return;
      e.accepted = true;
    }
  }

  Item {   // the button itself unfolds into the list and folds back into it
    id: card
    x: dl.unf ? dl.lx : dl.b.x
    y: dl.unf ? dl.ly : dl.b.y
    width: dl.unf ? dl.lw : dl.b.width
    height: dl.unf ? dl.fullH : dl.b.height
    opacity: dl.keep ? 1 : 0
    readonly property int dur: dl.unf ? Motion.unfold : Motion.dropClose
    readonly property var crv: dl.unf ? Motion.unfoldCurve : Motion.curve
    Behavior on x { enabled: dl.visible && !dl.jump; NumberAnimation { duration: card.dur; easing.type: Motion.type; easing.bezierCurve: card.crv } }
    Behavior on y { enabled: dl.visible && !dl.jump; NumberAnimation { duration: card.dur; easing.type: Motion.type; easing.bezierCurve: card.crv } }
    Behavior on width { enabled: dl.visible && !dl.jump; NumberAnimation { duration: card.dur; easing.type: Motion.type; easing.bezierCurve: card.crv } }
    Behavior on height { enabled: dl.visible && !dl.jump; NumberAnimation { duration: card.dur; easing.type: Motion.type; easing.bezierCurve: card.crv } }

    Repeater {   // soft shadow rims, only once unfolded (the button has none)
      model: 3
      Rectangle {
        required property int index
        opacity: dl.unf ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.dropOpen } }
        anchors { fill: parent; margins: -(index + 1) * 2; topMargin: -(index + 1) * 2 + Math.round(3 * Theme.geo) }
        radius: Theme.radiusCtl + (index + 1) * 2
        color: "transparent"; border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.10 - index * 0.03)
      }
    }
    // solid plate (user 2026-12-01: glass without real blur looked wrong; a Qt-side blur was tried and dropped)
    Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: Theme.surface
                opacity: dl.unf ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: card.dur; easing.type: Easing.InOutQuad } } }
    Rectangle { anchors.fill: parent; radius: Theme.radiusCtl; color: Theme.fill; border.width: 1; border.color: Theme.edge }

    Item {   // the full list, cut by the growing card (no reflow while it grows)
      anchors.fill: parent; clip: true
      ListView {
        id: lv
        x: dl.lx - card.x; y: dl.ly - card.y; width: dl.lw; height: dl.fullH
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: dl.opts
        currentIndex: dl.idx
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        onModelChanged: Qt.callLater(() => positionViewAtIndex(dl.idx, ListView.Center))
        highlightFollowsCurrentItem: false
        Rectangle {   // the hover / keys wash glides from row to row
          z: -1; width: lv.width; height: dl.rowH; radius: Theme.radiusCtl; color: Theme.fillHover
          y: lv.currentItem ? lv.currentItem.y - lv.contentY : 0
          visible: dl.isOpen && !!lv.currentItem
          Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
        }
        delegate: MouseArea {
          id: it
          required property var modelData
          required property int index
          readonly property bool chosen: !!dl.row && String(dl.row.get()) === String(modelData[0])
          width: lv.width; height: dl.rowH; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onEntered: if (dl.isOpen) dl.idx = index
          onClicked: { dl.idx = index; dl.apply() }
          Text { anchors { left: parent.left; leftMargin: Math.round(8 * Theme.geo); right: chk.left; rightMargin: Math.round(4 * Theme.geo); verticalCenter: parent.verticalCenter }   // = the button's text
                 elide: Text.ElideRight; text: String(it.modelData[1]).toUpperCase()
                 color: it.chosen ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody
                 Behavior on color { ColorAnimation { duration: Motion.fast } } }
          Icon { id: chk; name: "check"; color: Theme.accent; opacity: it.chosen ? 1 : 0; font.pixelSize: Theme.tCallout   // where the ⇅ was
                 anchors { right: parent.right; rightMargin: Math.round(6 * Theme.geo); verticalCenter: parent.verticalCenter } }
        }
      }
    }
  }
}

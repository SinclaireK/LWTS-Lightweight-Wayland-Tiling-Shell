// The grid view of the picker (Reel | Grid = Grid; Mac Wallpaper pane structure x Nothing look), drawer and Settings: wallpapers in groups
// (the theme family's own, yours in ~/Pictures/Wallpapers, live = video files) or the theme families (PaletteCard, dark | light).
// Cells are the reel's card size (~200 wide, 0.56 high), as many columns as fit, spread evenly; scrolls past `maxH`.
// Current (applied) = white outline + red dot; the cursor (keys / hover) = 2 px ring. State lives in the picker (`pk`):
// pk.gridGroups [{id, title, files}] (files = paths or family items), pk.idx0 (flat cursor), pk.isApplied(item),
// pk.gridHover(i) (cursor + live preview), pk.gridClick(i) (apply).
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: g
  property var pk: null
  property real maxH: Math.round(420 * Theme.geo)
  readonly property int cols: Math.max(3, Math.floor((width - 16 + gap) / (200 + gap)))   // at least 3: in a narrow Settings window 2 columns were huge
  readonly property real gap: Math.round(12 * Theme.geo)
  readonly property real capH: Math.round(26 * Theme.geo)
  readonly property real pad: Math.round(5 * Theme.geo)   // room for the 2 px cursor ring (3 px out) inside the clipped scroll area, all round (it was cut at the edges)
  readonly property real cellW: Math.floor((width - 2 * pad - 6 - gap * (cols - 1)) / cols)   // + 6 px on the right: the scroll thumb
  readonly property real cellH: Math.round(cellW * 0.56)
  // layout of the groups: [{y, start, n}] (start = index of the first file in pk.wallList)
  readonly property var lay: {
    const out = []; let y = 0, start = 0;
    for (const gr of (pk ? pk.gridGroups : [])) {
      const rows = Math.ceil(gr.files.length / cols);
      out.push({ y: y, start: start, n: gr.files.length, title: gr.title, files: gr.files });
      y += capH + rows * (cellH + gap) + 4; start += gr.files.length;
    }
    return out;
  }
  readonly property real fullH: lay.length ? lay[lay.length - 1].y + capH + Math.ceil(lay[lay.length - 1].n / cols) * (cellH + gap) - gap + 2 * pad : 0
  implicitHeight: lay.length ? Math.min(maxH, fullH) : Math.round(40 * Theme.geo)
  focus: true
  Keys.onPressed: e => { if (pk && pk.handleKey(e)) e.accepted = true }

  function where(i) { for (let k = lay.length - 1; k >= 0; k--) if (i >= lay[k].start) return { k: k, j: i - lay[k].start }; return { k: 0, j: 0 } }
  function cellY(i) { const w = where(i); return lay.length ? pad + lay[w.k].y + capH + Math.floor(w.j / cols) * (cellH + gap) : 0 }
  // Up / Down: same column in the row above / below, across groups; -1 = off the top (the owner moves to the tools / options)
  function vstep(i, d) {
    const w = where(i), col = w.j % cols, row = Math.floor(w.j / cols), rows = Math.ceil(lay[w.k].n / cols);
    if (d < 0) {
      if (row > 0) return i - cols;
      if (w.k === 0) return -1;
      const p = lay[w.k - 1], pr = Math.ceil(p.n / cols) - 1;
      return p.start + Math.min(p.n - 1, pr * cols + col);
    }
    if (row < rows - 1) return Math.min(lay[w.k].start + lay[w.k].n - 1, i + cols);
    if (w.k === lay.length - 1) return i;
    const nx = lay[w.k + 1];
    return nx.start + Math.min(nx.n - 1, col);
  }
  function reveal(i) {   // keep the cursor row (with its group caption for the first row) in view
    const y = cellY(i), top = Math.floor(where(i).j / cols) === 0 ? y - capH : y;
    if (top < fl.contentY) fl.contentY = Math.max(0, top);
    else if (y + cellH > fl.contentY + fl.height) fl.contentY = y + cellH - fl.height;
  }
  // opening: the drop is still growing (width -> cell size -> layout), so `home` is repeated on every size change for a moment
  property bool homing: false
  Timer { id: homingOff; interval: 900; onTriggered: g.homing = false }
  function startHome() { homing = true; homingOff.restart(); home(pk.idx0) }
  onWidthChanged: if (homing && pk && !pk.touched) home(pk.idx0)
  onFullHChanged: if (homing && pk && !pk.touched) home(pk.idx0)
  onHeightChanged: if (homing && pk && !pk.touched) home(pk.idx0)
  function home(i) {   // the current row with its group caption near the top (the top when it fits), no animation
    if (fl.height <= 0 || cellW <= 0) return;
    anim.enabled = false;
    fl.contentY = Math.max(0, Math.min(fullH - fl.height, cellY(i) - (Math.floor(where(i).j / cols) === 0 ? capH : cellH * 0.4)));
    anim.enabled = true;
  }
  Connections { target: g.pk; function onIdx0Changed() { if (g.pk.showGrid && fl.height > 0 && g.pk.touched) g.reveal(g.pk.idx0) } }

  UiCaption { visible: !g.lay.length; anchors.centerIn: parent; text: "No pictures in ~/Pictures/Wallpapers" }
  Flickable {
    id: fl
    anchors.fill: parent
    contentWidth: width; contentHeight: g.fullH
    clip: true; boundsBehavior: Flickable.StopAtBounds
    Behavior on contentY { id: anim; enabled: !fl.dragging && !fl.flicking; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
    Repeater {
      model: g.lay
      Item {
        id: grp
        required property var modelData
        x: g.pad; y: g.pad + modelData.y; width: fl.width - 2 * g.pad - Math.round(6 * Theme.geo); height: g.capH + Math.ceil(modelData.n / g.cols) * (g.cellH + g.gap)
        UiCaption { y: 4; text: grp.modelData.title }
        UiCaption { anchors.right: parent.right; y: 4; text: String(grp.modelData.n) }
        Grid {
          y: g.capH; columns: g.cols; spacing: g.gap
          Repeater {
            model: grp.modelData.files
            Item {
              id: th
              required property var modelData
              required property int index
              readonly property int flat: grp.modelData.start + index
              readonly property bool isWall: typeof modelData === "string"
              readonly property bool video: isWall && /\.(mp4|webm|mkv|mov)$/i.test(modelData)
              readonly property bool on: g.pk.isApplied(modelData)
              readonly property bool cursor: g.pk.idx0 === flat && !g.pk.onSwitch && !g.pk.onTools
              width: g.cellW; height: g.cellH
              PaletteCard { visible: !th.isWall; anchors.fill: parent; item: th.isWall ? null : th.modelData; current: false }
              Rectangle {   // the picture
                visible: th.isWall
                anchors.fill: parent; radius: Theme.radiusInner; clip: true
                color: Theme.fill
                Image {
                  anchors.fill: parent
                  visible: !th.video; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
                  sourceSize: Qt.size(Math.round(g.cellW * 1.5), Math.round(g.cellH * 1.5))
                  source: th.video || !th.isWall ? "" : "file://" + th.modelData
                  opacity: status === Image.Ready ? (ma.pressed ? 0.7 : 1) : 0
                  Behavior on opacity { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                }
                Column {
                  visible: th.video; anchors.centerIn: parent; spacing: Math.round(6 * Theme.geo)
                  Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "film-strip"; color: Theme.dim }
                  UiCaption { anchors.horizontalCenter: parent.horizontalCenter; text: th.isWall ? String(th.modelData).split("/").pop().replace(/\.[^.]+$/, "") : "" }
                }
              }
              Rectangle {   // the outline ON TOP of the picture (a border under it let the square picture corners cover the rounded edge)
                visible: th.isWall; anchors.fill: parent; radius: Theme.radiusInner; color: "transparent"
                border.width: th.on ? 2 : 1; border.color: th.on ? Theme.text : Theme.edge
                Behavior on border.color { ColorAnimation { duration: Motion.fast } }
              }
              Rectangle { visible: th.on && !th.isWall; anchors.fill: parent; radius: Theme.radius; color: "transparent"; border.width: 2; border.color: Theme.text }   // a theme card: applied frame
              Rectangle { visible: th.on; width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.red; anchors { right: parent.right; top: parent.top; margins: Math.round(8 * Theme.geo) } }
              Rectangle {   // the cursor
                anchors { fill: parent; margins: -3 } radius: Theme.radiusInner + Math.round(3 * Theme.geo); color: "transparent"
                border.width: 2; border.color: Theme.ring; opacity: th.cursor ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
              }
              Rectangle {   // applied just now: a short pulse
                id: pulseR
                anchors { fill: parent; margins: -3 } radius: Theme.radiusInner + Math.round(3 * Theme.geo); color: "transparent"; border.width: 2; border.color: Theme.text; opacity: 0
                Connections { target: g.pk; function onApplyFlashChanged() { if (th.on || th.cursor) pulse.restart() } }
                SequentialAnimation { id: pulse
                  NumberAnimation { target: pulseR; property: "opacity"; from: 1; to: 0; duration: Motion.dropOpen; easing.type: Easing.OutCubic } }
              }
              MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                          onEntered: g.pk.gridHover(th.flat); onClicked: g.pk.gridClick(th.flat) }
            }
          }
        }
      }
    }
  }
  Rectangle {   // scroll thumb (2 px), only when the groups are taller than the box
    visible: g.fullH > fl.height + 1
    x: g.width - 3; width: 2; radius: 1; color: Theme.dim
    height: Math.max(Math.round(20 * Theme.geo), fl.height * fl.height / g.fullH); y: (fl.height - height) * fl.contentY / Math.max(1, g.fullH - fl.height)
  }
}

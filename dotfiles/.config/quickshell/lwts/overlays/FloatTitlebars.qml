// Frame and titlebar for floating windows (Nothing look). One layer surface per floating window: a 1-px-style
// frame of FloatMode.border px around the window, with the titlebar strip (FloatMode.titleH) inside the frame on top.
// Apps with their own bar (ownBar below) get the frame only. The surface is clickable only over the strip; the rest
// is a mask hole, so the window under it gets every click. Minimize works only on a niri that can minimize (Compositor.canMinimize).
// Every surface lies over every window, so the parts of a frame that windows above it cover are left out (no shader:
// the ring and the strip are drawn as rectangles minus the covering ones). Above = niri's floating order, kept here.
// Dragging the title is a stub: niri has no interactive-move action (needs the niri fork); Mod + drag is niri's own.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Scope {
  id: root

  property var idsByOutput: ({})
  property string idsKey: ""

  function outputOf(w) {
    const ws = Compositor.workspaces.find(x => x.id === w.workspace_id)
    return ws && ws.active ? ws.output : ""
  }

  // a new object only when the set of framed windows changes, else the instantiators reset on every event
  function rebuild() {
    const byOut = {}
    Compositor.windowList.forEach(w => {
      if (FloatMode.compBars || !w.is_floating || w.is_fullscreen) return   // compositor bars: nothing to draw
      const out = outputOf(w)
      if (!out) return
      if (!byOut[out]) byOut[out] = []
      byOut[out].push(w.id)
    })
    const key = JSON.stringify(byOut)
    if (key !== idsKey) { idsKey = key; idsByOutput = byOut }
    // the floating order, bottom -> top, as niri keeps it: a new floating window opens on top, a focused one is raised
    // (niri src/layout/floating.rs activate_window -> raise_window). Unknown after a shell reload: id order, focused last.
    const now = Compositor.windowList.filter(w => w.is_floating).map(w => w.id)
    let st = stack.filter(id => now.includes(id))
    now.filter(id => !st.includes(id)).sort((a, b) => a - b).forEach(id => st.push(id))
    raise(st, Compositor.focusedWindowId)
  }
  function raise(st, id) {
    if (st.includes(id)) st = st.filter(x => x !== id).concat([id])
    if (JSON.stringify(st) !== JSON.stringify(stack)) stack = st
  }
  property var stack: []
  readonly property int focusedNow: Compositor.focusedWindowId
  onFocusedNowChanged: raise(stack.slice(), focusedNow)

  // outer rect (frame + strip) of a floating window in output px
  function outer(w) {
    const l = w.layout || ({}), p = l.tile_pos_in_workspace_view, z = l.tile_size, b = FloatMode.border
    if (!p || !z) return null
    const t = FloatMode.hasStrip(w.app_id) ? FloatMode.titleH : 0
    return [p[0] - b, p[1] - t - b, z[0] + 2 * b, z[1] + t + 2 * b]
  }
  // rect r minus rect c: up to 4 rects ([x, y, w, h])
  function minus(r, c) {
    const x1 = Math.max(r[0], c[0]), y1 = Math.max(r[1], c[1])
    const x2 = Math.min(r[0] + r[2], c[0] + c[2]), y2 = Math.min(r[1] + r[3], c[1] + c[3])
    if (x1 >= x2 || y1 >= y2) return [r]
    const out = []
    if (y1 > r[1]) out.push([r[0], r[1], r[2], y1 - r[1]])                              // above the cut
    if (y2 < r[1] + r[3]) out.push([r[0], y2, r[2], r[1] + r[3] - y2])                // below
    if (x1 > r[0]) out.push([r[0], y1, x1 - r[0], y2 - y1])                           // left of it
    if (x2 < r[0] + r[2]) out.push([x2, y1, r[0] + r[2] - x2, y2 - y1])               // right of it
    return out
  }
  function cut(rects, covers) {   // plain loops: QML sequence types have no flatMap
    let cur = []
    for (let i = 0; i < rects.length; i++) cur.push(rects[i])
    for (let k = 0; k < covers.length; k++) {
      const next = []
      for (let i = 0; i < cur.length; i++) { const parts = minus(cur[i], covers[k]); for (let j = 0; j < parts.length; j++) next.push(parts[j]) }
      cur = next
    }
    return cur
  }
  function hits(r, covers) { return covers.some(c => r[0] < c[0] + c[2] && c[0] < r[0] + r[2] && r[1] < c[1] + c[3] && c[1] < r[1] + r[3]) }

  readonly property var windowsNow: Compositor.windowList
  readonly property var workspacesNow: Compositor.workspaces
  onWindowsNowChanged: rebuild()
  onWorkspacesNowChanged: rebuild()
  Component.onCompleted: rebuild()

  Variants {
    model: Quickshell.screens
    Scope {
      id: perScreen
      required property var modelData

      Instantiator {   // not Repeater: a Scope has no Item parent to host its delegates
        // ScriptModel diffs the list: a frame lives as long as its window floats (a plain array rebuilt every
        // frame whenever the set changed)
        model: ScriptModel { values: root.idsByOutput[perScreen.modelData.name] || [] }

        PanelWindow {
          id: frame
          required property var modelData
          readonly property int wid: modelData
          readonly property var win: Compositor.windows[wid] || ({})
          readonly property var lay: win.layout || ({})
          readonly property bool strip: FloatMode.hasStrip(win.app_id)
          readonly property int bw: FloatMode.border
          readonly property int top: strip ? FloatMode.titleH : 0
          readonly property color ink: Compositor.focusedWindowId === wid ? NiriConf.borderActive : NiriConf.borderInactive   // = niri border of tiled windows

          // windows above this one on this output, as rects in this surface's px (clipped to it)
          readonly property var covers: {
            const me = root.outer(win), ids = root.idsByOutput[perScreen.modelData.name] || []
            if (!me) return []
            const above = root.stack.slice(root.stack.indexOf(wid) + 1).filter(id => ids.includes(id))
            const out = []
            above.forEach(id => {
              const o = root.outer(Compositor.windows[id] || ({}))
              if (!o) return
              const r = [o[0] - me[0], o[1] - me[1], o[2], o[3]]
              if (r[0] < me[2] && r[1] < me[3] && r[0] + r[2] > 0 && r[1] + r[3] > 0) out.push(r)
            })
            return out
          }
          readonly property var ringRects: root.cut([[0, 0, width, bw], [0, height - bw, width, bw],
                                                     [0, bw, bw, height - 2 * bw], [width - bw, bw, bw, height - 2 * bw]], covers)
          readonly property var stripRects: strip ? root.cut([[bw, bw, width - 2 * bw, top]], covers) : []
          // the title ends where the first window above cuts into the strip from the right
          readonly property real titleEnd: covers.filter(c => c[1] < bw + top && c[1] + c[3] > bw && c[0] + c[2] > bw)
                                                 .reduce((m, c) => Math.min(m, c[0]), width - bw)

          screen: perScreen.modelData
          visible: !!win.id && !!lay.tile_pos_in_workspace_view
          color: "transparent"
          // Ignore (-1), not 0: a 0-zone surface is placed inside the bar's exclusive zone (22 px too low), while
          // tile_pos_in_workspace_view is relative to the whole output ("workspace view")
          exclusionMode: ExclusionMode.Ignore
          implicitWidth: lay.tile_size ? lay.tile_size[0] + 2 * bw : 0
          implicitHeight: lay.tile_size ? lay.tile_size[1] + top + 2 * bw : 0
          anchors { top: true; left: true }
          margins {
            left: lay.tile_pos_in_workspace_view ? lay.tile_pos_in_workspace_view[0] - bw : 0
            top: lay.tile_pos_in_workspace_view ? lay.tile_pos_in_workspace_view[1] - top - bw : 0
          }
          WlrLayershell.namespace: "lwts-titlebar-" + frame.wid   // the niri fork (later) reads the id from here
          WlrLayershell.layer: WlrLayer.Top

          // clicks: only the visible strip takes them; the rest and covered parts fall through to the windows
          mask: Region {
            item: strip ? bar : null
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[0] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[1] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[2] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[3] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[4] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
            Region { intersection: Intersection.Subtract; readonly property var c: frame.covers[5] || [0, 0, 0, 0]; x: c[0]; y: c[1]; width: c[2]; height: c[3] }
          }

          // niri reports the window's final place at once and animates there (window-movement ~320 ms); a layer surface
          // cannot follow that flight, so the frame hides while the window moves or resizes and fades in when it rests
          readonly property string geo: JSON.stringify([lay.tile_pos_in_workspace_view, lay.tile_size])
          onGeoChanged: { fadeIn.stop(); body.opacity = 0; settle.restart() }   // out at once, in after a rest
          Timer { id: settle; interval: Motion.off ? 0 : 340; running: true; onTriggered: fadeIn.restart() }

          Item {
            id: body
            anchors.fill: parent
            opacity: 0
            NumberAnimation on opacity { id: fadeIn; running: false; to: 1; duration: Motion.duration; easing.type: Motion.type; easing.bezierCurve: Motion.curve }

            // the strip plate and the ring, as the parts no window above covers
            Repeater {
              model: frame.stripRects
              Rectangle { required property var modelData; x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]; color: Theme.surface }
            }
            Repeater {
              model: frame.ringRects
              Rectangle { required property var modelData; x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]; color: frame.ink }
            }

            Item {
              id: bar
              visible: frame.strip
              x: frame.bw; y: frame.bw
              width: frame.width - 2 * frame.bw
              height: FloatMode.titleH

              // Nothing look: mono caps, dim, no plate; the window's name is a label, not a headline
              Text {
                x: 10
                width: Math.max(0, Math.min(buttons.visible ? buttons.x - Math.round(6 * Theme.geo) : parent.width, frame.titleEnd - frame.bw - Math.round(6 * Theme.geo)) - x)
                anchors.verticalCenter: parent.verticalCenter
                visible: width > 20
                text: frame.win.title || ""
                color: Theme.dim
                elide: Text.ElideRight
                font.family: Theme.mono
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1.2
                font.pixelSize: Math.round(10 * Theme.scale)
              }

              // STUB: drag by the title is not built yet (needs the niri fork); Mod + LMB on the window still moves it
              Row {
                id: buttons
                anchors { right: parent.right; rightMargin: Math.round(3 * Theme.geo); verticalCenter: parent.verticalCenter }
                spacing: 2
                // hidden as a whole when a window above covers any part of them
                visible: !root.hits([frame.bw + x, frame.bw + y, width, height], frame.covers)
                UiIconButton {   // minimize: only a niri with minimize-window (angel-niri / the LWTS fork); dead on vanilla niri
                  icon: "minus"; size: 22; enabled: Compositor.canMinimize
                  onClicked: Compositor.minimizeWindow(frame.wid)
                }
                UiIconButton {
                  icon: "arrows-out-simple"; size: 22
                  onClicked: FloatMode.toggleMax(frame.win)
                }
                UiIconButton {
                  icon: "x"; size: 22
                  onClicked: Compositor.closeWindow(frame.wid)
                }
              }
            }
          }
        }
      }
    }
  }
}

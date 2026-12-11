// Float mode for the whole desktop (COSMIC-like toggle, key Mod+Y, bar button). Off = niri's scrolling strip (the "лента").
// On = every tiled window floats, on every workspace; new windows float too. Off = the windows this mode floated go back to the strip.
// Only per-window floating is used: niri has no global float setting and no dwindle here.
// Windows already floating on their own (rules, dialogs, Steam toasts) are never touched.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
  id: root

  property bool on: false
  // window id -> true for windows this mode floated; only these are tiled again on exit
  property var claimed: ({})
  // window id -> tiled column width before the mode (resizing a floating window changes it too)
  property var tileWidths: ({})
  // window id -> [workspace id, column index] in the strip before the mode: exit puts the columns back in order
  property var slots: ({})
  // as Omarchy: a floated window takes 64 % x 68 % of the screen, centred, and each next one steps down-right by 36 px (4 steps)
  property int cascade: 0

  readonly property bool current: on

  // survives a shell reload: which windows the mode floated, their widths, and whether it is on (~/.local/state)
  function save() { stateFile.setText(JSON.stringify({ on: on, claimed: claimed, tileWidths: tileWidths, slots: slots })) }
  FileView {
    id: stateFile
    path: Quickshell.env("HOME") + "/.local/state/lwts-floatmode.json"
    printErrors: false
    onLoaded: { try { const d = JSON.parse(text()); root.on = d.on === true; root.claimed = d.claimed || ({}); root.tileWidths = d.tileWidths || ({}); root.slots = d.slots || ({}) } catch (e) {} root.loaded = true; root.applyButtons(); root.syncOpenMode() }
    onLoadFailed: root.loaded = true   // no file yet: defaults
  }
  // after a shell reload the state file and niri's window list arrive a moment later; a toggle before that
  // would act on an empty list and then be overwritten by the file, so it waits (an even count cancels out)
  property bool loaded: false
  readonly property bool ready: loaded && Compositor.synced
  property int pending: 0
  onReadyChanged: if (ready && pending > 0) { const n = pending; pending = 0; if (n % 2) setMode(!on) }
  // titlebar strip height (overlays/FloatTitlebars.qml); floated windows move down by it
  readonly property int titleH: Math.round(28 * Theme.geo)
  // window border from settings (niri border, 1-4 px): the titlebar stays clear of it
  readonly property int border: Math.max(1, Number(Prefs.get("border_width", 2)))
  // apps that draw their own bar (client-side decorations): frame only, no LWTS strip (overlays/FloatTitlebars.qml)
  readonly property var ownBar: /^(steam|discord|org\.telegram\.desktop|helium|chromium|google-chrome|brave-browser|firefox)$/
  function hasStrip(appId) { return !ownBar.test(appId || "") }
  // who draws the titlebar and the frame of floating windows: "shell" = overlays/FloatTitlebars.qml (any niri), "compositor" =
  // the niri fork (layout { titlebar }, niri's own border: rounded, right z-order, follows animations); the overlay then draws nothing
  readonly property bool compBars: String(Prefs.get("float_bars", "shell")) === "compositor"
  // how far a floated window moves down to make room above it: strip + ring, or only the ring. With the compositor's
  // bar the tile already holds the bar and the ring, so the tile goes where the frame goes
  function topRoom(appId) { return compBars ? 0 : (hasStrip(appId) ? titleH : 0) + border }

  // GTK4 / libadwaita apps keep their own header bar (client-side decorations) and get no bar from the compositor, and the
  // tiling setup hides their window buttons (gtk-decoration-layout ":"). In float mode they get the buttons back, like on KDE;
  // the setting is read live (gsettings). Their minimize goes to niri (xdg set_minimized), maximize snaps the floating window.
  function applyButtons() {
    if (!compBars) return
    Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.wm.preferences", "button-layout", on ? ":minimize,maximize,close" : ":"])
  }

  function toggle() { if (!ready) { pending++; return } setMode(!on) }

  // focus: the strip keeps focus-follows-mouse; floating windows overlap, so there a hover must not focus (and raise)
  // a window: click to focus, as on any desktop. ~/.config/niri/focus.kdl is included by config.kdl; niri reloads it live.
  FileView { id: focusFile; path: Quickshell.env("HOME") + "/.config/niri/focus.kdl"; printErrors: false; blockLoading: true }
  function writeFocus() {
    focusFile.setText("// Written by LWTS (services/FloatMode.qml): focus follows the mouse in the scrolling layout; float mode replaces this with click-to-focus.\n"
                      + (on ? "// float mode is on: click to focus\n" : "input {\n    focus-follows-mouse max-scroll-amount=\"10%\"\n}\n"))
  }

  // the output of a window and niri's working area on it (the output minus the bar's exclusive zone; the Dock reserves
  // nothing unless dock_hide = never, not counted). Absolute floating positions in niri are relative to this area.
  function area(w) {
    const ws = Compositor.workspaces.find(x => x.id === w.workspace_id)
    const out = ws ? (Compositor.outputs[ws.output] || ({})).logical : null
    if (!out || !out.width) return null
    // the bar's zone = its height + its edge margin (bar/Bar.qml `edge`: a layer margin adds to the exclusive zone)
    const bar = Session.barHidden ? 0 : Prefs.barHeight + (Theme.flush ? 0 : Math.max(2, Math.round(Theme.gap / 3)))
    return { w: out.width, h: out.height - bar, top: Prefs.barPosition === "bottom" ? 0 : bar }
  }

  // maximize from the titlebar: the window stays floating and fills the working area with its frame and strip
  // (niri's maximize-window-to-edges tiles it and puts it under the bar). id -> [x, y, w, h] to go back to.
  property var maxed: ({})
  function toggleMax(w) {
    // the compositor's own snap: the window stays floating and fills the working area, a second call gives it back
    if (compBars) { Compositor.actSeq([["snap-window", "--id", String(w.id), "maximized"]]); return }
    const a = area(w), lay = w.layout || ({})
    if (!a || !lay.tile_pos_in_workspace_view) return
    const id = String(w.id), m = Object.assign({}, maxed)
    let r
    if (m[w.id]) { r = m[w.id]; delete m[w.id] }
    else {
      m[w.id] = [lay.tile_pos_in_workspace_view[0], lay.tile_pos_in_workspace_view[1] - a.top, lay.window_size[0], lay.window_size[1]]
      const g = Number(NiriConf.pref("gaps", 12)), top = hasStrip(w.app_id) ? titleH : 0
      r = [g + border, g + top + border, a.w - 2 * g - 2 * border, a.h - 2 * g - top - 2 * border]
    }
    maxed = m
    Compositor.actSeq([["move-floating-window", "--id", id, "-x", String(Math.round(r[0])), "-y", String(Math.round(r[1]))],
                       ["set-window-width", "--id", id, String(Math.round(r[2]))],
                       ["set-window-height", "--id", id, String(Math.round(r[3]))]])
  }

  // pace of the switch: windows leave / return one after another, not in one jump (niri animates each move)
  readonly property real stagger: 0.06

  // the fork's niri opens new windows floating itself while this is on (set-float-mode); on a niri without it the call
  // fails and onWindowOpened below claims the window instead, as before
  function syncOpenMode() { if (loaded) Compositor.act(["set-float-mode", on ? "true" : "false"]) }

  function setMode(floating) {
    on = floating
    syncOpenMode()
    writeFocus()
    applyButtons()
    const list = Compositor.windowList.filter(w => !w.is_fullscreen)
    if (floating) {
      // the focused window first, so the one being looked at moves at once
      list.filter(w => !w.is_floating).sort((a, b) => (b.id === Compositor.focusedWindowId ? 1 : 0) - (a.id === Compositor.focusedWindowId ? 1 : 0))
          .forEach((w, i) => claim(w, i * stagger))
    } else {
      releaseAll(list.filter(w => claimed[w.id] && w.is_floating))
    }
    save()
  }

  // the column width as a percent of the working area (niri: tile = (area - gaps) * p - gaps), snapped to the
  // usual presets; restoring a percent does not depend on the border, a pixel width did (lost 4 px per cycle)
  function widthPercent(w) {
    if (!w.layout || !w.layout.tile_size) return ""
    const ws = Compositor.workspaces.find(x => x.id === w.workspace_id)
    const out = ws ? (Compositor.outputs[ws.output] || ({})).logical : null
    if (!out || !out.width) return ""
    const g = Number(NiriConf.pref("gaps", 12))   // what niri got (Prefs.gapsPx), not the raw key
    let p = (w.layout.tile_size[0] + g) / (out.width - g)
    for (const f of [1 / 4, 1 / 3, 1 / 2, 2 / 3, 3 / 4, 1]) if (Math.abs(p - f) < 0.01) p = f
    return (Math.round(p * 100000) / 1000) + "%"
  }

  function claim(w, delay) {
    const c = Object.assign({}, claimed); c[w.id] = true; claimed = c
    const id = String(w.id)
    const pos = w.layout && w.layout.pos_in_scrolling_layout
    if (pos) { const sl = Object.assign({}, slots); sl[w.id] = [w.workspace_id, pos[0]]; slots = sl }
    const pct = widthPercent(w)
    if (pct) { const t = Object.assign({}, tileWidths); t[w.id] = pct; tileWidths = t }
    const step = 36 * cascade
    cascade = (cascade + 1) % 4
    const a = area(w)
    // one absolute move to the final place (centre + cascade step + room for the strip): each extra niri step
    // restarts the window's animation, and center-then-move made it jerk twice
    const ww = a ? Math.round(a.w * 0.64) : 0, wh = a ? Math.round(a.h * 0.68) : 0
    Compositor.actSeq([   // in this order: separate processes raced (toggle landed after the resize, or got lost)
      delay || 0,
      ["toggle-window-floating", "--id", id]
    ].concat(a ? [
      ["set-window-width", "--id", id, String(ww)],
      ["set-window-height", "--id", id, String(wh)],
      ["move-floating-window", "--id", id, "-x", String(Math.round((a.w - ww) / 2 + step)),
                                           "-y", String(Math.round((a.h - wh) / 2 + step + topRoom(w.app_id)))]
    ] : [
      ["set-window-width", "--id", id, "64%"],
      ["set-window-height", "--id", id, "68%"],
      ["center-window", "--id", id]
    ]))
    save()
  }

  // all windows back to the strip in one ordered run: by workspace, then by their old column, each put at its old
  // index (niri inserts a tiled-again window next to the focused column). Only on the workspaces in view: putting a
  // column in place needs focus, and focusing a window elsewhere would jump to that workspace.
  function releaseAll(ws) {
    const visible = id => { const x = Compositor.workspaces.find(k => k.id === id); return !!x && x.active }
    const slotOf = w => slots[w.id] && slots[w.id][0] === w.workspace_id && visible(w.workspace_id) ? slots[w.id][1] : 0
    ws.sort((a, b) => a.workspace_id - b.workspace_id || slotOf(a) - slotOf(b))
    const focused = Compositor.windows[Compositor.focusedWindowId]   // windows[].is_focused goes stale (WindowFocusChanged only moves the id)
    const seq = []
    const c = Object.assign({}, claimed), t = Object.assign({}, tileWidths), sl = Object.assign({}, slots)
    ws.forEach(w => {
      const id = String(w.id)
      seq.push(["toggle-window-floating", "--id", id])
      const col = slotOf(w)
      if (col > 0) seq.push(["focus-window", "--id", id], ["move-column-to-index", String(col)])
      const tw = tileWidths[w.id]   // "66.667%" now; a bare number is a window width in px from an older state file
      if (tw) seq.push(["set-window-width", "--id", id, typeof tw === "string" ? tw : String(Math.round(tw))])
      seq.push(stagger)
      delete c[w.id]; delete t[w.id]; delete sl[w.id]
    })
    maxed = ({})
    if (focused) seq.push(["focus-window", "--id", String(focused.id)])
    claimed = c; tileWidths = t; slots = sl
    if (ws.length) Compositor.actSeq(seq)
  }

  // a window opened while the mode is on floats from its first frame (or right after it maps)
  Connections {
    target: Compositor
    function onWindowOpened(w) {
      if (!root.on || w.is_fullscreen) return
      if (w.float_opened) {   // the compositor opened it floating: only remember it, so leaving the mode tiles it again
        if (!root.claimed[w.id]) { const c = Object.assign({}, root.claimed); c[w.id] = true; root.claimed = c; root.save() }
      } else if (!w.is_floating) root.claim(w)
    }
    function onWindowClosed(id) {
      if (!root.claimed[id]) return
      const c = Object.assign({}, root.claimed); delete c[id]; root.claimed = c
      const sl = Object.assign({}, root.slots); delete sl[id]; root.slots = sl
      if (root.maxed[id]) { const m = Object.assign({}, root.maxed); delete m[id]; root.maxed = m }
      root.save()
    }
  }
}

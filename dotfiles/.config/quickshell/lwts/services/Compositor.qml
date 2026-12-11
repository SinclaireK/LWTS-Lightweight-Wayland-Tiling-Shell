// Niri state for the whole shell (replaces Quickshell.Hyprland + every `hyprctl ... -j` poll).
// One long-lived `niri msg --json event-stream`: niri sends the full state first, then updates, so nothing is polled.
// Everything the shell needs from the compositor goes through here: workspaces, windows, focus, layout, outputs, actions.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  // ---- state (arrays/objects are replaced as a whole so bindings re-evaluate) ----
  property var workspaces: []       // [{id, idx, name, output, urgent, active, focused, activeWindowId}]
  property var windows: ({})        // id -> {id, title, app_id, pid, workspace_id, is_focused, is_floating, ...}
  property int focusedWindowId: -1
  property var layoutNames: []      // keyboard layouts, e.g. ["English (US)", "Ukrainian"]
  property int layoutIndex: 0
  property bool overviewOpen: false
  property var outputs: ({})        // name -> {name, make, model, modes, current_mode, vrr_*, logical:{x,y,width,height,scale,transform}}
  property bool connected: false
  property var snapPreview: null    // fork niri: while a floating window is dragged to an edge {output, zone, rect:[x,y,w,h]}, else null
  property var dragWindow: null     // fork niri: the window being dragged {id, output, rect:[x,y,w,h] of its tile on the output}, else null
  property var snapDrawer: null     // fork niri: layouts drawer while a window is dragged to the top edge {output, rect, cells:[{zone, group, rect}], hovered}, else null
  property var casts: ({})          // stream_id -> {stream_id, session_id, target: "Nothing" | {Output:{name}} | {Window:{id}}, is_dynamic_target, is_active, pid, pw_node_id}

  // ---- derived ----
  readonly property var focusedWorkspace: workspaces.find(w => w.focused) || null
  readonly property int focusedWorkspaceId: focusedWorkspace ? focusedWorkspace.id : -1   // changes only on a real switch (not on every event)
  readonly property string focusedOutput: focusedWorkspace ? focusedWorkspace.output : ""
  readonly property var focusedWindow: windows[focusedWindowId] || null
  readonly property string layoutName: layoutNames[layoutIndex] || ""
  readonly property var windowList: Object.values(windows)
  readonly property var castList: Object.values(casts)
  readonly property int castCount: castList.length
  function castTarget(c) {   // what a cast shows, for labels: "SCREEN DP-2" / the window title / "NOTHING"
    const t = c ? c.target : null;
    if (t && t.Output) return t.Output.name;
    if (t && t.Window) return (windows[t.Window.id] || {}).title || "WINDOW";
    return "NOTHING";
  }

  function workspacesOn(output) { return workspaces.filter(w => w.output === output).sort((a, b) => a.idx - b.idx) }
  function windowsOn(workspaceId) { return windowList.filter(w => w.workspace_id === workspaceId) }
  function outputFor(screen) { return screen ? (outputs[screen.name] || null) : null }

  // ---- notifications (the Hyprland rawEvent / onFocusedWorkspaceChanged replacements) ----
  signal windowOpened(var window)
  signal windowClosed(int id)
  signal windowResized(int id)     // the focused window changed its tile size (user resize / column width key); never for neighbours of an open or close
  signal outputFocused(string output)
  onFocusedOutputChanged: if (focusedOutput !== "") outputFocused(focusedOutput)

  // the empty workspace niri always keeps at the end of an output (idx of the last one)
  function lastIdx(output) { const l = workspacesOn(output); return l.length ? l[l.length - 1].idx : 1 }

  // ---- actions ----
  function act(args) { Quickshell.execDetached(["niri", "msg", "action"].concat(args)) }
  // several actions in this order: one shell runs them one by one (each `niri msg` waits for niri's answer);
  // separate act() calls are separate processes and can reach niri in any order; a number in the list = a pause in s
  function actSeq(list) {
    const sq = s => "'" + String(s).replace(/'/g, "'\\''") + "'"
    Quickshell.execDetached(["sh", "-c", list.map(a => typeof a === "number" ? "sleep " + Math.max(0, a).toFixed(3)
                                                                          : "niri msg action " + a.map(sq).join(" ")).join("; ")])
  }
  // true once the event stream gave the full window list (right after a shell reload windowList is still empty)
  property bool synced: false
  function focusWorkspace(idx) { act(["focus-workspace", String(idx)]) }                 // idx on the focused output
  function focusWindow(id) { act(["focus-window", "--id", String(id)]) }
  // angel-niri only: its windows carry is_minimized (vanilla niri has no minimize at all)
  readonly property bool canMinimize: windowList.some(w => w.is_minimized !== undefined)
  function minimizeWindow(id) { act(id === undefined ? ["minimize-window"] : ["minimize-window", "--id", String(id)]) }
  function closeWindow(id) { act(id === undefined ? ["close-window"] : ["close-window", "--id", String(id)]) }
  function switchLayout() { act(["switch-layout", "next"]) }
  function powerOffMonitors() { act(["power-off-monitors"]) }
  function powerOnMonitors() { act(["power-on-monitors"]) }
  function logout() { act(["quit", "--skip-confirmation"]) }
  function toggleOverview() { act(["toggle-overview"]) }
  function stopCasts() {   // one stop-cast per session (it stops every stream of it)
    const seen = {};
    castList.forEach(c => { if (!seen[c.session_id]) { seen[c.session_id] = true; act(["stop-cast", "--session-id", String(c.session_id)]) } });
  }
  function spawn(argv) { act(["spawn", "--"].concat(argv)) }

  // ---- event stream ----
  function _setWorkspaces(list) {
    root.workspaces = list.map(w => ({ id: w.id, idx: w.idx, name: w.name, output: w.output, urgent: w.is_urgent,
                                       active: w.is_active, focused: w.is_focused, activeWindowId: w.active_window_id }))
  }
  function _handle(ev) {
    const k = Object.keys(ev)[0], v = ev[k];
    switch (k) {
    case "WorkspacesChanged": _setWorkspaces(v.workspaces); break;
    case "WorkspaceActivated": {   // active: one per output; focused: the one that owns keyboard focus (only when v.focused)
      const out = (root.workspaces.find(w => w.id === v.id) || {}).output;
      root.workspaces = root.workspaces.map(w => Object.assign({}, w, {
        active: w.output === out ? w.id === v.id : w.active,
        focused: v.focused ? w.id === v.id : w.focused }));
      break;
    }
    case "WorkspaceActiveWindowChanged":
      root.workspaces = root.workspaces.map(w => w.id === v.workspace_id ? Object.assign({}, w, { activeWindowId: v.active_window_id }) : w); break;
    case "WorkspaceUrgencyChanged":
      root.workspaces = root.workspaces.map(w => w.id === v.id ? Object.assign({}, w, { urgent: v.urgent }) : w); break;
    case "WindowsChanged": {
      const m = {}; let f = -1;
      for (const w of v.windows) { m[w.id] = w; if (w.is_focused) f = w.id }
      root.windows = m; root.focusedWindowId = f; root.synced = true; break;
    }
    case "WindowOpenedOrChanged": {
      const isNew = !(v.window.id in root.windows);
      const m = Object.assign({}, root.windows); m[v.window.id] = v.window; root.windows = m;
      if (isNew) root.windowOpened(v.window);
      if (v.window.is_focused) root.focusedWindowId = v.window.id;
      break;
    }
    case "WindowClosed": {
      const m = Object.assign({}, root.windows); delete m[v.id]; root.windows = m;
      root.windowClosed(v.id);
      if (root.focusedWindowId === v.id) root.focusedWindowId = -1;
      break;
    }
    case "WindowLayoutsChanged": {   // sizes / positions change without WindowOpenedOrChanged (fullscreen detection in OsdState needs them)
      const m = Object.assign({}, root.windows); let resized = false;
      for (const c of v.changes) {
        const old = m[c[0]];
        if (!old) continue;
        const a = old.layout && old.layout.tile_size, b = c[1] && c[1].tile_size;
        if (c[0] === root.focusedWindowId && a && b && (a[0] !== b[0] || a[1] !== b[1])) resized = true;
        m[c[0]] = Object.assign({}, old, { layout: c[1] });
      }
      root.windows = m;
      if (resized) root.windowResized(root.focusedWindowId);
      break;
    }
    case "WindowDragChanged": root.dragWindow = v.drag; break;
    case "SnapDrawerChanged": root.snapDrawer = v.drawer; break;
    case "SnapPreviewChanged": root.snapPreview = v.preview; break;
    case "WindowFocusChanged": root.focusedWindowId = v.id === null ? -1 : v.id; break;
    case "KeyboardLayoutsChanged": root.layoutNames = v.keyboard_layouts.names; root.layoutIndex = v.keyboard_layouts.current_idx; break;
    case "KeyboardLayoutSwitched": root.layoutIndex = v.idx; break;
    case "CastsChanged": { const m = {}; for (const c of v.casts) m[c.stream_id] = c; root.casts = m; break }
    case "CastStartedOrChanged": { const m = Object.assign({}, root.casts); m[v.cast.stream_id] = v.cast; root.casts = m; break }
    case "CastStopped": { const m = Object.assign({}, root.casts); delete m[v.stream_id]; root.casts = m; break }
    case "OverviewOpenedOrClosed": root.overviewOpen = v.is_open; break;
    // angel-niri hands a minimize to the shell and waits 600 ms for a dock animation; we have none, take it at once
    case "WindowMinimizeRequested": act(["minimize-window", "--id", String(v.id), "--now"]); break;
    case "ConfigLoaded": refreshOutputs(); break;   // outputs have no event of their own; a reload is the usual reason they change
    }
  }

  // Direct connection to $NIRI_SOCKET (no `niri msg` process): ask for the stream, read one JSON object per line.
  Socket {
    id: stream
    path: Quickshell.env("NIRI_SOCKET")
    connected: path !== ""
    onConnectedChanged: {
      root.connected = connected;
      if (connected) { write('"EventStream"\n'); flush() }
      else if (path !== "") restart.start()   // niri restarted / not up yet: keep trying, no busy loop
    }
    parser: SplitParser {
      onRead: line => {
        let ev = null;
        try { ev = JSON.parse(line) } catch (e) { return }
        root._handle(ev);
      }
    }
  }
  Timer { id: restart; interval: 1000; onTriggered: stream.connected = true }

  // ---- outputs (one-shot query; call again after changing monitors) ----
  function refreshOutputs() { outProc.running = true }
  Process {
    id: outProc
    command: ["niri", "msg", "--json", "outputs"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.outputs = JSON.parse(this.text) } catch (e) {} }
    }
  }
  Component.onCompleted: refreshOutputs()
}

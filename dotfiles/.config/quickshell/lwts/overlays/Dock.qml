// Floating macOS-style Dock (Nothing look): pinned apps | unpinned running apps | Apps + Trash.
// Supports bottom/left/right edge position, Never/Smart/Always auto-hide, configurable size & magnification.
// Tailored natively to LWTS (Compositor, Apps, Desk, Prefs, Theme, Motion, AppIcon, UiMenu); after MacShell (MIT, https://github.com/0-ss/MacShell).
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.widgets

Item {
  id: root
  property var launcher: null
  property var macSettings: null
  property bool manualHidden: false
  property bool ipcPeek: false

  function toggle() { manualHidden = !manualHidden }
  function peek() { ipcPeek = true; ipcPeekTimer.restart() }
  Timer { id: ipcPeekTimer; interval: 2200; onTriggered: root.ipcPeek = false }

  readonly property bool dockEnabled: Prefs.get("dock_enabled", true) !== false
  readonly property string dockPos: {
    const p = String(Prefs.get("dock_position", "bottom") || "bottom");
    return (p === "left" || p === "right") ? p : "bottom";
  }
  readonly property string hideMode: {
    const h = String(Prefs.get("dock_hide", "never") || "never");
    return (h === "smart" || h === "always") ? h : "never";
  }
  readonly property int hideDelay: {
    const d = Prefs.get("dock_hide_delay", 450);
    const n = Number(d);
    return isNaN(n) ? 450 : Math.max(0, Math.min(2000, Math.round(n)));
  }
  readonly property string targetMon: String(Prefs.get("dock_monitor", "") || "")
  function screenWanted(n) {   // same rule as win.screenMatch, at the Variants level
    if (targetMon === "") return true;
    if (targetMon !== "primary") return n === targetMon || !Quickshell.screens.some(s => s.name === targetMon);   // unplugged target: keep all, screenMatch hides
    const pm = String(Prefs.get("primary_monitor", "") || "");
    if (pm !== "" && Quickshell.screens.some(s => s.name === pm)) return n === pm;
    const d2 = Quickshell.screens.find(s => s.name === "DP-2" || s.name === "eDP-1");
    return n === (d2 ? d2.name : (Quickshell.screens.length ? Quickshell.screens[0].name : ""));
  }
  readonly property int iconSize: {
    const n = Number(Prefs.get("dock_size", 38));
    return Math.max(24, Math.round((isNaN(n) ? 38 : Math.max(28, Math.min(72, n))) * Theme.geo));   // the pref is the 1440p size; follows the screen preset (FullHD x0.75)
  }
  readonly property bool monoIcons: Prefs.get("dock_icon_style", "color") === "mono"   // Mac look = the apps' own colours; "mono" = the Nothing ink engine
  readonly property bool magEnabled: Prefs.get("dock_mag", true) !== false
  readonly property real magTarget: {
    const n = Number(Prefs.get("dock_mag_scale", 1.38));
    return isNaN(n) ? 1.38 : Math.max(1.05, Math.min(2.0, n));
  }
  readonly property real effMag: magEnabled ? magTarget : 1.0
  readonly property bool showLabels: Prefs.get("dock_labels", true) !== false
  readonly property bool showIndicators: Prefs.get("dock_indicators", true) !== false
  readonly property bool showTrash: Prefs.get("dock_trash", true) !== false
  readonly property bool showApps: Prefs.get("dock_apps", true) !== false

  readonly property int spacing: Math.max(3, Math.round(7 * Theme.geo))
  readonly property int hPad: Math.round(12 * Theme.geo)
  readonly property int topPad: Math.round(8 * Theme.geo)
  readonly property int bottomPad: Math.round(10 * Theme.geo)
  readonly property int sepWidth: Math.round(9 * Theme.geo)
  readonly property int margin: Theme.gap
  readonly property int bgHeight: iconSize + topPad + bottomPad
  readonly property real magRadius: (iconSize + spacing) * 2.5
  readonly property int labelRoom: 52
  readonly property int windowThickness: Math.ceil(margin + bgHeight + iconSize * (effMag - 1) + labelRoom)

  readonly property var fallbackPinOrder: ["org.gnome.Nautilus", "helium", "Alacritty", "obsidian", "org.telegram.desktop", "steam"]

  property var items: []
  property var itemMap: ({})
  property int appCount: 0
  property int sepCount: 0
  readonly property real totalW0: Math.max(0, appCount * (iconSize + spacing) + sepCount * (sepWidth + spacing) - spacing)

  property var knownKeys: ({})
  property var leaving: ({})
  readonly property int leaveMs: Motion.dropClose > 0 ? Motion.dropClose : 180
  property string lastSig: ""
  property bool trashFull: false

  ListModel { id: dockModel }

  FolderListModel {
    id: trashWatch
    folder: "file://" + Quickshell.env("HOME") + "/.local/share/Trash/files"
    showDirs: true; showDotAndDotDot: false; showHidden: true
    onCountChanged: { root.trashFull = count > 0; rebuildTimer.restart() }
    Component.onCompleted: root.trashFull = count > 0
  }

  function keyOf(id) {
    return String(id || "").replace(/\.desktop$/i, "").toLowerCase();
  }

  function lookupEntry(id) {
    const raw = String(id || "");
    if (!raw) return null;
    const stripped = raw.replace(/\.desktop$/i, "");
    let ent = null;
    try { ent = DesktopEntries.byId(raw) || DesktopEntries.byId(stripped); } catch (e) { ent = null; }
    if (ent) return ent;
    try { ent = DesktopEntries.heuristicLookup(raw) || DesktopEntries.heuristicLookup(stripped); } catch (e2) { ent = null; }
    if (ent) return ent;
    const lk = keyOf(raw);
    const all = DesktopEntries.applications.values;
    for (let i = 0; i < all.length; i++) {
      const a = all[i];
      if (!a) continue;
      if (keyOf(a.id) === lk) return a;
      if (a.startupClass && String(a.startupClass).toLowerCase() === lk) return a;
      const cmd = a.command && a.command.length ? String(a.command[0]).split("/").pop().toLowerCase() : "";
      if (cmd && cmd === lk) return a;
    }
    return null;
  }

  function canonicalKey(appId) {
    const ent = lookupEntry(appId);
    return ent ? keyOf(ent.id) : keyOf(appId);
  }

  function savedPinned() {
    const raw = Prefs.get("dock_pinned", null);
    if (Array.isArray(raw)) return raw;
    const out = [];
    for (let i = 0; i < fallbackPinOrder.length; i++) {
      const e = lookupEntry(fallbackPinOrder[i]);
      if (e) out.push(e.id);
    }
    return out;
  }

  function windowsFor(key) {
    const wins = Compositor.windowList || [];
    const out = [];
    for (let i = 0; i < wins.length; i++) {
      const w = wins[i];
      if (w && w.app_id && canonicalKey(w.app_id) === key) out.push(w);
    }
    out.sort((a, b) => {
      const ta = a.focus_timestamp ? a.focus_timestamp.secs * 1e9 + a.focus_timestamp.nanos : 0;
      const tb = b.focus_timestamp ? b.focus_timestamp.secs * 1e9 + b.focus_timestamp.nanos : 0;
      return tb - ta;
    });
    return out;
  }

  function syncModel(list) {
    const m = dockModel;
    for (let i = 0; i < list.length; i++) {
      const k = list[i].key;
      if (i < m.count && m.get(i).key === k) continue;
      let j = -1;
      for (let x = i + 1; x < m.count; x++) if (m.get(x).key === k) { j = x; break }
      if (j >= 0) m.move(j, i, 1); else m.insert(i, { key: k });
    }
    while (m.count > list.length) m.remove(m.count - 1);
  }

  function rebuild() {
    if (!Prefs.ready) return;
    const wins = Compositor.windowList || [];
    const fw = Compositor.focusedWindow;
    const focusKey = fw && fw.app_id ? canonicalKey(fw.app_id) : "";

    const running = {};
    const shown = {};   // app key -> has a window that is not minimized (angel-niri)
    const runOrder = [];
    for (let i = 0; i < wins.length; i++) {
      const w = wins[i];
      if (!w || !w.app_id) continue;
      const ck = canonicalKey(w.app_id);
      if (!w.is_minimized) shown[ck] = true;
      if (!running[ck]) {
        running[ck] = true;
        runOrder.push({ key: ck, appId: w.app_id });
      }
    }

    const pins = savedPinned();
    const list = [];
    const seen = {};

    for (let p = 0; p < pins.length; p++) {
      const e = lookupEntry(pins[p]);
      if (!e) continue;
      const ek = keyOf(e.id);
      if (seen[ek]) continue;
      seen[ek] = true;
      list.push({
        kind: "app", key: ek, appId: e.id, name: e.name, icon: e.icon, entry: e,
        running: !!running[ek], hidden: !!running[ek] && !shown[ek], focused: focusKey === ek, pinned: true, special: ""
      });
    }

    const extras = [];
    for (let r = 0; r < runOrder.length; r++) {
      if (!seen[runOrder[r].key]) extras.push(runOrder[r]);
    }
    if (extras.length > 0 && list.length > 0) {
      list.push({ kind: "sep", key: "sep:run" });
    }
    for (let x = 0; x < extras.length; x++) {
      const e2 = lookupEntry(extras[x].appId);
      const ek2 = extras[x].key;
      list.push({
        kind: "app", key: ek2, appId: e2 ? e2.id : extras[x].appId,
        name: e2 ? e2.name : extras[x].appId,
        icon: e2 ? e2.icon : String(extras[x].appId).toLowerCase(),
        entry: e2, running: true, hidden: !shown[ek2], focused: focusKey === ek2, pinned: false, special: ""
      });
    }

    if ((showApps || showTrash) && list.length > 0) {
      list.push({ kind: "sep", key: "sep:util" });
    }
    if (showApps) {
      list.push({
        kind: "app", key: "__apps", appId: "__apps", name: "Apps",
        icon: Quickshell.iconPath("view-app-grid", true) !== "" ? "view-app-grid" : "applications-other",
        entry: null, running: false, focused: false, pinned: false, special: "apps"
      });
    }
    if (showTrash) {
      list.push({
        kind: "app", key: "__trash", appId: "__trash", name: "Trash",
        icon: trashFull ? "user-trash-full" : "user-trash",
        entry: null, running: false, focused: false, pinned: false, special: "trash"
      });
    }

    const now = Date.now();
    const firstBuild = lastSig === "";
    const liveKeys = {};
    for (let q = 0; q < list.length; q++) if (list[q].key) liveKeys[list[q].key] = true;
    const lv = {};
    for (const lk in leaving) if (!liveKeys[lk] && now - leaving[lk] < leaveMs) lv[lk] = leaving[lk];
    if (!firstBuild) {
      const prev = items || [];
      for (let pv = 0; pv < prev.length; pv++) {
        const po = prev[pv];
        if (!po.key || liveKeys[po.key]) continue;
        if (lv[po.key] === undefined) { if (po.leaving) continue; lv[po.key] = now }
        let at = 0;
        for (let pb = pv - 1; pb >= 0; pb--) {
          const ix = list.findIndex(it => it.key === prev[pb].key);
          if (ix >= 0) { at = ix + 1; break }
        }
        const cp = Object.assign({}, po, { leaving: true, fresh: false });
        list.splice(at, 0, cp);
      }
    }
    leaving = lv;
    let anyLeaving = false;
    for (const _k in lv) { anyLeaving = true; break }
    if (anyLeaving) leaveTimer.restart();

    let nA = 0, nS = 0;
    const nowKeys = {};
    const map = {};
    const sig = [];
    for (let n = 0; n < list.length; n++) {
      const it = list[n];
      it.nA = nA;
      it.nS = nS;
      if (it.kind === "sep") nS++; else nA++;
      if (it.key && !it.leaving) {
        it.fresh = !firstBuild && !knownKeys[it.key];
        nowKeys[it.key] = true;
      }
      map[it.key] = it;
      sig.push(it.key + ":" + (it.running ? (it.hidden ? "h" : "1") : "0") + ":" + (it.focused ? "1" : "0") + ":" + (it.leaving ? "L" : "") + ":" + (it.icon || ""));
    }

    knownKeys = nowKeys;
    appCount = nA;
    sepCount = nS;
    items = list;
    itemMap = map;
    const newSig = sig.join("|");
    if (newSig !== lastSig) {
      lastSig = newSig;
      syncModel(list);
    }
  }

  function iconSourceFor(item) {
    if (!item || item.kind === "sep") return "";
    return Quickshell.iconPath(item.icon || item.appId || "", "application-x-executable");
  }

  function launchEntry(item) {
    const ent = lookupEntry(item.appId || item.key) || item.entry;
    if (ent && typeof ent.execute === "function") {
      Apps.launch(ent);
      return;
    }
    const id = String(item.appId || item.key || "").replace(/\.desktop$/i, "");
    if (id) Quickshell.execDetached(["sh", "-c", 'gtk-launch "$1" 2>/dev/null || gtk-launch "$1.desktop" 2>/dev/null || exec "$1"', "sh", id]);
  }

  function activate(item, forceNew) {
    if (!item || item.kind === "sep") return;
    if (item.special === "apps") {
      if (launcher) { launcher.open(); if (launcher.setBrowse) launcher.setBrowse("apps") }
      else Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "launcher", "browse", "apps"]);
      return;
    }
    if (item.special === "trash") {
      Quickshell.execDetached(["sh", "-c",
        "for fm in nautilus dolphin thunar nemo pcmanfm-qt; do if command -v $fm >/dev/null 2>&1; then exec $fm trash:///; fi; done; exec xdg-open trash:///"]);
      return;
    }
    const wins = windowsFor(item.key);
    if (wins.length > 0 && !forceNew && Compositor.canMinimize && item.focused) {
      for (let i = 0; i < wins.length; i++) if (!wins[i].is_minimized) Compositor.minimizeWindow(wins[i].id);
      return;
    }
    if (wins.length > 0 && !forceNew) {
      if (Compositor.canMinimize) { Compositor.focusWindow(wins[0].id); return }   // focus also restores a minimized one
      const target = (wins.length > 1 && wins[0].id === Compositor.focusedWindowId) ? wins[1] : wins[0];
      Compositor.focusWindow(target.id);
      return;
    }
    launchEntry(item);
  }

  function togglePin(item) {
    if (!item || item.special || !item.entry) return;
    const cur = savedPinned();
    let found = false;
    const out = [];
    for (let i = 0; i < cur.length; i++) {
      if (keyOf(cur[i]) === item.key) { found = true; continue }
      out.push(cur[i]);
    }
    if (!found) out.push(item.entry.id);
    Prefs.set("dock_pinned", out);
    rebuild();
  }

  function reorderPinned(from, to) {
    const vis = [];
    for (let i = 0; i < items.length; i++) {
      const it = items[i];
      if (it.kind === "app" && it.pinned && !it.special) vis.push(it);
      else break;
    }
    if (from < 0 || from >= vis.length) return;
    const clampedTo = Math.max(0, Math.min(to, vis.length - 1));
    if (from === clampedTo) return;
    const moved = vis.splice(from, 1)[0];
    vis.splice(clampedTo, 0, moved);

    const out = [];
    const have = {};
    for (let v = 0; v < vis.length; v++) {
      out.push(vis[v].entry ? vis[v].entry.id : vis[v].appId);
      have[vis[v].key] = true;
    }
    const cur = savedPinned();
    for (let p = 0; p < cur.length; p++) {
      if (!have[keyOf(cur[p])]) out.push(cur[p]);
    }
    Prefs.set("dock_pinned", out);
    rebuild();
  }

  function closeAllWindows(key) {
    const ws = windowsFor(key);
    for (let i = 0; i < ws.length; i++) Compositor.closeWindow(ws[i].id);
  }

  function menuItemsFor(item) {
    const m = [];
    if (!item || item.kind === "sep") return m;
    if (item.special === "apps") {
      m.push({ label: "Open Apps", icon: "view-app-grid", act: () => activate(item, false) });
      if (macSettings) {
        m.push({ sep: true });
        m.push({ label: "Desktop & Dock...", icon: "settings", act: () => macSettings.open("desktop") });
      }
      return m;
    }
    if (item.special === "trash") {
      m.push({ label: "Open Trash", icon: "folder-open", act: () => activate(item, false) });
      m.push({ label: "Empty Trash", icon: "trash", off: !trashFull, sub: [{ label: "Delete forever", act: () => Desk.emptyTrash() }] });
      if (macSettings) {
        m.push({ sep: true });
        m.push({ label: "Desktop & Dock...", icon: "settings", act: () => macSettings.open("desktop") });
      }
      return m;
    }
    const wins = windowsFor(item.key);
    if (wins.length > 0) {
      const cap = Math.min(wins.length, 6);
      for (let i = 0; i < cap; i++) {
        const w = wins[i];
        m.push({
          label: w.title && w.title.length > 0 ? w.title : item.name,
          on: !!w.is_focused,
          hint: w.is_minimized ? "Minimized" : undefined,
          act: () => Compositor.focusWindow(w.id)
        });
      }
      m.push({ sep: true });
    }
    if (item.entry) {
      m.push({ label: item.pinned ? "Remove from Dock" : "Keep in Dock", icon: "pin", act: () => togglePin(item) });
      m.push({ label: wins.length > 0 ? "New Window" : "Open", icon: "open-external", act: () => activate(item, true) });
    }
    if (wins.length > 0) {
      m.push({ sep: true });
      m.push({ label: wins.length > 1 ? "Close All Windows" : "Close Window", icon: "close", act: () => closeAllWindows(item.key) });
    }
    if (macSettings) {
      m.push({ sep: true });
      m.push({ label: "Desktop & Dock...", icon: "settings", act: () => macSettings.open("desktop") });
    }
    return m;
  }

  Timer { id: rebuildTimer; interval: 16; onTriggered: root.rebuild() }
  Timer { id: leaveTimer; interval: root.leaveMs + 30; onTriggered: root.rebuild() }

  Connections { target: Compositor; function onWindowListChanged() { rebuildTimer.restart() } }
  Connections { target: Compositor; function onFocusedWindowIdChanged() { rebuildTimer.restart() } }
  Connections { target: DesktopEntries.applications; function onValuesChanged() { rebuildTimer.restart() } }
  Connections { target: Prefs; function onReadyChanged() { if (Prefs.ready) root.rebuild() } }
  Connections { target: Prefs; function onVChanged() { root.rebuild() } }
  Component.onCompleted: if (Prefs.ready) rebuild()

  Variants {
    // Recreating PanelWindow on position change guarantees clean Wayland layer-shell edge re-anchoring on Niri
    // RAM diet: only the screens the Dock may show on get a window (dock_monitor = primary / a name): no idle surface on the others
    model: root.dockEnabled && Prefs.ready ? Quickshell.screens.filter(s => root.screenWanted(s.name)).map(s => ({ screen: s, pos: root.dockPos })) : []

    PanelWindow {
      id: win
      required property var modelData
      readonly property string pos: modelData.pos
      readonly property bool isVert: pos === "left" || pos === "right"
      screen: modelData.screen

      readonly property string monName: modelData.screen ? modelData.screen.name : ""
      readonly property string primaryName: {
        const pm = String(Prefs.get("primary_monitor", "") || "");
        if (pm !== "" && Quickshell.screens.some(s => s.name === pm)) return pm;   // saved main unplugged (laptop): fall back below
        const d2 = Quickshell.screens.find(s => s.name === "DP-2" || s.name === "eDP-1");
        return d2 ? d2.name : (Quickshell.screens.length ? Quickshell.screens[0].name : "");
      }
      readonly property bool screenMatch: root.targetMon === ""
                                          || (root.targetMon === "primary" ? monName === primaryName : monName === root.targetMon)
      readonly property bool fsHere: OsdState.fullscreenFocused && Compositor.focusedOutput === monName
      readonly property var activeWs: Compositor.workspaces.find(w => w.output === monName && w.active) || null
      // smart hide: a tiled window on the workspace, or a floating window over the dock's place (it slides away like with the strip
      // and comes back when the window is moved off; hover at the edge still brings it out)
      readonly property var outLogical: (Compositor.outputs[monName] || ({})).logical || null
      readonly property bool floatOver: {
        if (Compositor.overviewOpen || !activeWs || !outLogical) return false;
        const W = outLogical.width, H = outLogical.height, band = root.bgHeight + root.margin + 6;
        const len = isVert ? dockPlate.height : dockPlate.width;
        const r = pos === "left" ? [0, (H - len) / 2, band, len] : pos === "right" ? [W - band, (H - len) / 2, band, len]
                                                                   : [(W - len) / 2, H - band, len, band];
        const hit = (p, z) => p[0] < r[0] + r[2] && p[0] + z[0] > r[0] && p[1] < r[1] + r[3] && p[1] + z[1] > r[1];
        // the window being dragged (its place is not in the window list until it is let go)
        const d = Compositor.dragWindow;
        if (d && d.output === monName && hit([d.rect[0], d.rect[1]], [d.rect[2], d.rect[3]])) return true;
        return Compositor.windowsOn(activeWs.id).some(w => {
          const l = w.layout, p = l && l.tile_pos_in_workspace_view, z = l && l.tile_size;
          return w.is_floating && !w.is_minimized && !!p && !!z && hit(p, z);
        });
      }
      readonly property bool busyHere: !Compositor.overviewOpen && !!activeWs && (Compositor.windowsOn(activeWs.id).some(w => !w.is_floating) || floatOver)
      readonly property bool wantsHide: root.hideMode === "always" || (root.hideMode === "smart" && busyHere)
      readonly property bool dockVisible: root.dockEnabled && !root.manualHidden && !Lock.locked && !fsHere   // Lite keeps the Dock; a fullscreen game hides it via fsHere
                                          && screenMatch && root.items.length > 0

      visible: true
      color: "transparent"
      anchors {
        left: pos === "bottom" || pos === "left"
        right: pos === "bottom" || pos === "right"
        top: isVert
        bottom: pos === "bottom" || isVert
      }
      implicitWidth: isVert ? root.windowThickness : 0
      implicitHeight: isVert ? 0 : root.windowThickness
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: (!dockVisible || root.hideMode !== "never") ? -1 : (root.bgHeight + root.margin)
      WlrLayershell.namespace: "lwts-dock"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      mask: Region { item: !win.dockVisible ? null : (ui.tucked ? hotStrip : hitBox) }
      BackgroundEffect.blurRegion: Prefs.blurOn && !Theme.game ? blurRgn : null
      Region {
        id: blurRgn
        item: win.dockVisible && !ui.tucked && ui.revealP > 0.15 ? dockPlate : null
        radius: Theme.radius
        width: item ? 0 : 1
        height: width
      }

      property var menuSpec: null
      property bool menuHold: false
      onMenuSpecChanged: {
        if (menuSpec === null) { menuHold = true; menuHoldTimer.restart() }
        else { menuHoldTimer.stop(); menuHold = false }
      }
      Timer { id: menuHoldTimer; interval: 150; onTriggered: win.menuHold = false }

      function openMenu(cellItem, itemData) {
        const p = cellItem.mapToItem(ui, cellItem.width / 2, cellItem.height / 2);
        const rows = root.menuItemsFor(itemData);
        if (!rows.length) return;
        let estH = 32;
        for (let i = 0; i < rows.length; i++) estH += rows[i].sep ? 9 : 32;
        const scrW = win.modelData.screen ? win.modelData.screen.width : 1920;
        const scrH = win.modelData.screen ? win.modelData.screen.height : 1080;
        const winLeftX = pos === "right" ? scrW - win.width : 0;
        const winTopY = pos === "bottom" ? scrH - win.height : 0;
        let ax, ay;
        if (pos === "bottom") {
          ax = Math.max(8, Math.min(scrW - 244, Math.round(p.x - 118)));
          ay = Math.max(8, Math.round(winTopY + dockPlate.y - estH - 10));
        } else if (pos === "left") {
          ax = Math.round(dockPlate.x + dockPlate.width + 10);
          ay = Math.max(8, Math.min(scrH - estH - 8, Math.round(p.y - estH / 2)));
        } else {
          ax = Math.max(8, Math.round(winLeftX + dockPlate.x - 246));
          ay = Math.max(8, Math.min(scrH - estH - 8, Math.round(p.y - estH / 2)));
        }
        menuSpec = { ax: ax, ay: ay, title: itemData.name || "", rows: rows };
      }

      LazyLoader {
        active: win.menuSpec !== null || win.menuHold
        PanelWindow {
          screen: win.modelData.screen
          WlrLayershell.layer: WlrLayer.Overlay
          WlrLayershell.namespace: "lwts-dock-menu"
          WlrLayershell.keyboardFocus: win.menuSpec !== null ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
          exclusionMode: ExclusionMode.Ignore
          anchors { top: true; bottom: true; left: true; right: true }
          color: "transparent"
          mask: win.menuSpec !== null ? null : noInput
          Region { id: noInput }
          BackgroundEffect.blurRegion: Prefs.blurOn && !Theme.game ? menuBlurRgn : null
          Region {
            id: menuBlurRgn
            width: win.menuSpec !== null ? 0 : 1; height: width
            Region { x: menuView.bx(0); y: menuView.by(0); width: menuView.bw(0); height: menuView.bh(0); radius: Theme.radiusCard }
            Region { x: menuView.bx(1); y: menuView.by(1); width: menuView.bw(1); height: menuView.bh(1); radius: Theme.radiusCard }
          }
          UiMenu {
            id: menuView
            anchors.fill: parent
            title: win.menuSpec ? win.menuSpec.title : ""
            ax: win.menuSpec ? win.menuSpec.ax : 0
            ay: win.menuSpec ? win.menuSpec.ay : 0
            items: win.menuSpec ? win.menuSpec.rows : []
            onDone: win.menuSpec = null
          }
        }
      }

      Item {
        id: ui
        anchors.fill: parent

        property bool revealed: false
        readonly property bool tucked: win.wantsHide && !revealed && !root.ipcPeek && win.menuSpec === null && !dragging
        property real revealP: tucked ? 0 : 1
        Behavior on revealP { NumberAnimation { duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
        onTuckedChanged: if (tucked) hideTimer.stop()
        Connections {
          target: win
          function onWantsHideChanged() {
            if (win.wantsHide && !hh.hovered) hideTimer.restart();
            else if (!win.wantsHide) { hideTimer.stop(); ui.revealed = false }
          }
        }
        Timer {
          id: hideTimer
          interval: root.hideDelay
          onTriggered: if (!hh.hovered && !ui.dragging && win.menuSpec === null) ui.revealed = false
        }

        property real mPos: 0
        property real rawMPos: 0
        FrameAnimation {
          running: hh.hovered && !ui.dragging && win.dockVisible && !ui.tucked
          onTriggered: if (ui.mPos !== ui.rawMPos) ui.mPos = ui.rawMPos
        }

        readonly property real refStart: win.isVert ? (height - root.totalW0) / 2 : (width - root.totalW0) / 2
        readonly property bool magActive: dragging || (hh.hovered && win.dockVisible && !tucked)
        property real strength: magActive ? 1 : 0
        Behavior on strength { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }

        property bool dragging: false
        property int dragIndex: -1
        property int dragTarget: -1
        property string dragKey: ""
        property real dragPressPos: 0
        property real dragDelta: 0
        property real dragShiftW: 0
        property bool justDragged: false

        function pinnedCount() {
          let n = 0;
          for (let i = 0; i < root.items.length; i++) {
            const it = root.items[i];
            if (it.kind === "app" && it.pinned && !it.special) n++;
            else break;
          }
          return n;
        }
        function naturalCenter(i) {
          const c = rep.itemAt(i);
          if (!c) return 0;
          const p = row.mapToItem(ui, c.x + c.width / 2, c.y + c.height / 2);
          return win.isVert ? p.y : p.x;
        }
        function beginDrag(index, key, pressPos, shiftW) {
          win.menuSpec = null;
          dragIndex = index;
          dragTarget = index;
          dragKey = key;
          dragPressPos = pressPos;
          dragDelta = 0;
          dragShiftW = shiftW;
          dragging = true;
        }
        function dragUpdate(absPos) {
          dragDelta = absPos - dragPressPos;
          const center = naturalCenter(dragIndex) + dragDelta;
          const p = pinnedCount();
          let t = 0;
          for (let j = 0; j < p; j++) {
            if (j === dragIndex) continue;
            if (naturalCenter(j) < center) t++;
          }
          dragTarget = t;
        }
        function shiftFor(i) {
          if (dragIndex < i && i <= dragTarget) return -dragShiftW;
          if (dragTarget <= i && i < dragIndex) return dragShiftW;
          return 0;
        }
        function endDrag() {
          const from = dragIndex, to = dragTarget;
          dragging = false;
          dragKey = "";
          dragIndex = -1;
          dragTarget = -1;
          dragDelta = 0;
          justDragged = true;
          Qt.callLater(() => { ui.justDragged = false });
          if (to !== from) root.reorderPinned(from, to);
        }

        // Thin wake strip along the chosen edge while auto-hidden
        Item {
          id: hotStrip
          readonly property int spanPad: 48
          x: win.pos === "right" ? ui.width - 8 : (win.pos === "left" ? 0 : Math.max(0, dockPlate.x - spanPad))
          y: win.pos === "bottom" ? ui.height - 8 : (win.pos === "left" || win.pos === "right" ? Math.max(0, dockPlate.y - spanPad) : 0)
          width: win.isVert ? 8 : Math.min(ui.width, dockPlate.width + spanPad * 2)
          height: win.isVert ? Math.min(ui.height, dockPlate.height + spanPad * 2) : 8
        }

        // Active input region covering the revealed Dock plate and edge gap
        Item {
          id: hitBox
          x: win.pos === "left" ? 0 : (win.pos === "right" ? dockPlate.x - 6 : dockPlate.x)
          y: win.pos === "bottom" ? dockPlate.y - 6 : (win.pos === "left" || win.pos === "right" ? dockPlate.y : 0)
          width: win.isVert ? dockPlate.width + 6 + root.margin : dockPlate.width
          height: win.isVert ? dockPlate.height : dockPlate.height + 6 + root.margin
        }

        HoverHandler {
          id: hh
          enabled: win.dockVisible
          onHoveredChanged: {
            if (hovered) { hideTimer.stop(); ui.revealed = true }
            else if (win.wantsHide) hideTimer.restart();
          }
          onPointChanged: {
            if (!hovered || ui.dragging) return;
            ui.rawMPos = win.isVert ? point.position.y : point.position.x;
            if (ui.strength < 0.02) ui.mPos = ui.rawMPos;
          }
        }

        Rectangle {
          id: dockPlate
          readonly property real hideDist: (root.bgHeight + root.margin + 8) * (1.0 - ui.revealP * Curtain.dockK)
          readonly property int edgeMargin: Math.round(root.margin - hideDist)
          readonly property int mainLen: win.isVert ? Math.round(row.implicitHeight) + root.hPad * 2
                                                    : Math.round(row.implicitWidth) + root.hPad * 2
          readonly property int maxMain: win.isVert ? ui.height - root.margin * 2 : ui.width - root.margin * 2

          width: win.isVert ? root.bgHeight : Math.max(root.bgHeight, Math.min(maxMain, mainLen))
          height: win.isVert ? Math.max(root.bgHeight, Math.min(maxMain, mainLen)) : root.bgHeight
          opacity: win.dockVisible ? ui.revealP * Curtain.dockK : 0

          anchors.horizontalCenter: win.isVert ? undefined : parent.horizontalCenter
          anchors.verticalCenter: win.isVert ? parent.verticalCenter : undefined
          anchors.bottom: win.pos === "bottom" ? parent.bottom : undefined
          anchors.bottomMargin: win.pos === "bottom" ? edgeMargin : 0
          anchors.left: win.pos === "left" ? parent.left : undefined
          anchors.leftMargin: win.pos === "left" ? edgeMargin : 0
          anchors.right: win.pos === "right" ? parent.right : undefined
          anchors.rightMargin: win.pos === "right" ? edgeMargin : 0

          radius: Theme.radius   // the bar's plate: same radius, same layer fill, 1 px Theme.line frame
          color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opDock)
          border.width: 1
          border.color: Theme.line

          Grid {
            id: row
            columns: win.isVert ? 1 : 200
            spacing: root.spacing
            width: win.isVert ? root.iconSize : undefined
            height: win.isVert ? undefined : root.iconSize

            anchors.horizontalCenter: win.isVert ? undefined : parent.horizontalCenter
            anchors.verticalCenter: win.isVert ? parent.verticalCenter : undefined
            anchors.bottom: win.pos === "bottom" ? parent.bottom : undefined
            anchors.bottomMargin: win.pos === "bottom" ? root.bottomPad : 0
            anchors.left: win.pos === "left" ? parent.left : undefined
            anchors.leftMargin: win.pos === "left" ? root.bottomPad : 0
            anchors.right: win.pos === "right" ? parent.right : undefined
            anchors.rightMargin: win.pos === "right" ? root.bottomPad : 0

            Repeater {
              id: rep
              model: dockModel

              delegate: Item {
                id: cell
                required property string key
                required property int index
                readonly property var modelData: root.itemMap[key] || ({ kind: "sep", key: key, nA: 0, nS: 0 })
                readonly property bool isSep: modelData.kind === "sep"
                readonly property bool canDrag: !isSep && modelData.pinned === true && !modelData.special
                readonly property bool isDragged: ui.dragging && modelData.key === ui.dragKey
                readonly property bool leavingCell: modelData.leaving === true

                property real appear: modelData.fresh ? 0 : 1
                Behavior on appear { NumberAnimation { duration: cell.leavingCell ? root.leaveMs : Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
                Component.onCompleted: Qt.callLater(() => { cell.appear = cell.leavingCell ? 0 : 1 })
                onLeavingCellChanged: appear = leavingCell ? 0 : 1
                enabled: !leavingCell
                opacity: (isDragged ? 0.9 : 1.0) * (leavingCell ? appear : 1.0)

                property real dx: {
                  if (!ui.dragging || isSep) return 0;
                  if (isDragged) return ui.dragDelta;
                  return ui.shiftFor(index);
                }
                Behavior on dx {
                  enabled: !cell.isDragged
                  NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.curve }
                }
                transform: Translate { x: win.isVert ? 0 : cell.dx; y: win.isVert ? cell.dx : 0 }
                z: isDragged ? 100 : 0

                readonly property real c0: modelData.nA * (root.iconSize + root.spacing)
                                           + modelData.nS * (root.sepWidth + root.spacing)
                                           + (isSep ? root.sepWidth : root.iconSize) / 2
                readonly property real s: {
                  if (isSep) return 1.0;
                  const dist = Math.abs(ui.mPos - ui.refStart - cell.c0);
                  const r = root.magRadius;
                  const f = dist < r ? 0.5 * (1 + Math.cos(Math.PI * dist / r)) : 0;
                  return 1.0 + (root.effMag - 1.0) * f * ui.strength;
                }

                readonly property int mainPx: isSep ? Math.round(root.sepWidth * appear) : Math.max(1, Math.round(root.iconSize * s * appear))
                width: win.isVert ? root.iconSize : mainPx
                height: win.isVert ? mainPx : root.iconSize

                // Group hairline (same 1 px Theme.line as the bar's group separators)
                Rectangle {
                  visible: cell.isSep
                  width: win.isVert ? Math.round(root.iconSize * 0.56) : Theme.borderW
                  height: win.isVert ? Theme.borderW : Math.round(root.iconSize * 0.56)
                  anchors.centerIn: parent
                  color: Theme.line
                }

                // The bar's hover plate (UiBarHover): fillHover on hover, tint when pressed / the app is the focused window
                Item {
                  visible: !cell.isSep
                  anchors.fill: iconBox
                  anchors.margins: -Theme.sp4
                  UiBarHover { area: ma; open: cell.modelData.focused === true; inset: 0 }
                }

                Item {
                  id: iconBox
                  visible: !cell.isSep
                  readonly property int px: Math.max(16, Math.round(root.iconSize * 0.88 * cell.s * cell.appear))
                  width: px
                  height: px
                  x: win.pos === "left" ? (ma.pressed ? 0 : 1)
                     : win.pos === "right" ? parent.width - width - (ma.pressed ? 0 : 1)
                     : Math.round((parent.width - width) / 2)
                  y: win.isVert ? Math.round((parent.height - height) / 2)
                     : parent.height - height - (ma.pressed ? 0 : 1)

                  // Clean monochrome app glyph with faint=0 (no noisy dotted square backdrop per icon)
                  AppIcon {
                    visible: cell.modelData.special === ""
                    anchors.fill: parent
                    size: Math.round(root.iconSize * 0.88 * root.effMag)
                    tint: root.monoIcons
                    faint: 0
                    ink: (ma.containsMouse || cell.modelData.focused === true || (cell.modelData.running === true && cell.modelData.hidden !== true))
                         ? Theme.text
                         : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.78)
                    source: root.iconSourceFor(cell.modelData)
                  }

                  // Phosphor Light glyphs for Apps launcher and Trash
                  Icon {
                    visible: cell.modelData.special === "apps" || cell.modelData.special === "trash"
                    anchors.centerIn: parent
                    name: cell.modelData.special === "apps" ? "squares-four" : "trash"
                    fill: cell.modelData.special === "trash" && root.trashFull
                    font.pixelSize: Math.max(14, Math.round(iconBox.width * 0.62))
                    color: ma.containsMouse || (cell.modelData.special === "trash" && root.trashFull) ? Theme.text : Theme.dim
                  }

                  // Red LED signal dot when Trash holds items
                  Rectangle {
                    visible: cell.modelData.special === "trash" && root.trashFull
                    width: Theme.sp4; height: Theme.sp4; radius: width / 2
                    color: Theme.mark
                    anchors { top: parent.top; right: parent.right; topMargin: 2; rightMargin: 2 }
                  }
                }

                // Running: a short line like the bar's workspace lines (wide + bright = the focused window, short + dim = in the background)
                Rectangle {
                  visible: !cell.isSep && cell.modelData.running === true && root.showIndicators
                  readonly property int along: cell.modelData.focused ? Theme.sp12 : Theme.sp4
                  width: win.isVert ? Theme.sp2 : along
                  height: win.isVert ? along : Theme.sp2
                  radius: 1
                  color: cell.modelData.focused ? Theme.text : Theme.subtext0
                  opacity: cell.modelData.hidden === true ? 0.4 : 1
                  anchors.horizontalCenter: win.isVert ? undefined : parent.horizontalCenter
                  anchors.verticalCenter: win.isVert ? parent.verticalCenter : undefined
                  x: win.pos === "left" ? -7 : (win.pos === "right" ? cell.width + 5 : 0)
                  y: win.pos === "bottom" ? cell.height + 4 : 0
                }

                // Hover tooltip pill (mono caps Nothing label + running LED)
                property bool hoverSettled: false
                Timer { id: tipDwell; interval: 80; running: ma.containsMouse && !cell.isSep; onTriggered: cell.hoverSettled = true }
                Connections { target: ma; function onContainsMouseChanged() { if (!ma.containsMouse) cell.hoverSettled = false } }
                readonly property bool tipOn: root.showLabels && !cell.isSep && cell.hoverSettled && ma.containsMouse && !ma.pressed && win.menuSpec === null && !ui.dragging && !ui.tucked

                Loader {
                  id: tip
                  z: 20
                  active: cell.tipOn || opacity > 0
                  opacity: cell.tipOn ? 1 : 0
                  Behavior on opacity { NumberAnimation { duration: Motion.fast > 0 ? Math.min(110, Motion.fast) : 0 } }
                  anchors.horizontalCenter: win.isVert ? undefined : parent.horizontalCenter
                  anchors.verticalCenter: win.isVert ? parent.verticalCenter : undefined
                  x: win.pos === "left" ? iconBox.width + 10
                     : win.pos === "right" ? cell.width - iconBox.width - width - 10 : 0
                  y: win.pos === "bottom" ? cell.height - iconBox.height - height - 10 : 0
                  sourceComponent: Rectangle {
                    implicitWidth: tipRow.implicitWidth + 14
                    implicitHeight: tipRow.implicitHeight + 8
                    radius: Theme.radiusCtl
                    color: Theme.game ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.94)
                    border.width: 1
                    border.color: Theme.line
                    Row {
                      id: tipRow
                      anchors.centerIn: parent
                      spacing: 6
                      Text {
                        id: tipText
                        text: cell.isSep ? "" : (cell.modelData.name || "")
                        width: Math.min(implicitWidth, 240)
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.fontDot; font.weight: Theme.wRegular; font.variableAxes: Theme.ax(Theme.wRegular)
                        font.capitalization: Font.AllUppercase
                        font.pixelSize: Math.max(18, Theme.tTitle3)
                        renderType: Text.NativeRendering
                        font.hintingPreference: Font.PreferNoHinting
                        anchors.verticalCenter: parent.verticalCenter
                      }
                    }
                  }
                }

                MouseArea {
                  id: ma
                  visible: !cell.isSep
                  x: win.pos === "left" ? -root.bottomPad : 0
                  y: 0
                  width: win.isVert ? iconBox.width + root.bottomPad : cell.width
                  height: win.isVert ? cell.height : iconBox.height + root.bottomPad
                  anchors.bottom: win.isVert ? undefined : parent.bottom
                  anchors.bottomMargin: win.isVert ? 0 : -root.bottomPad
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                  property real pressPos: 0
                  onPressed: m => {
                    if (m.button === Qt.LeftButton) {
                      const ap = ma.mapToItem(ui, m.x, m.y);
                      pressPos = win.isVert ? ap.y : ap.x;
                    }
                  }
                  onPositionChanged: m => {
                    if (!(pressedButtons & Qt.LeftButton) || !cell.canDrag) return;
                    const ap = ma.mapToItem(ui, m.x, m.y);
                    const ax = win.isVert ? ap.y : ap.x;
                    if (!ui.dragging) {
                      if (Math.abs(ax - pressPos) < 8) return;
                      ui.beginDrag(cell.index, cell.modelData.key, pressPos, (win.isVert ? cell.height : cell.width) + root.spacing);
                    }
                    if (cell.isDragged) ui.dragUpdate(ax);
                  }
                  onReleased: m => {
                    if (ui.dragging && cell.isDragged) ui.endDrag();
                  }
                  onClicked: m => {
                    if (ui.justDragged) return;
                    if (m.button === Qt.RightButton) {
                      win.openMenu(cell, cell.modelData);
                    } else {
                      root.activate(cell.modelData, m.button === Qt.MiddleButton || (m.modifiers & Qt.ShiftModifier));
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

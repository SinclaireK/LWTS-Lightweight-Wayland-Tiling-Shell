// Settings as the macOS System Settings window - Mac structure x Nothing look (user 2026-11-26; law:
// ~/Projects/LWTS/ai/settings-mac-structure.md). WIRED pages (`build`) draw REAL rows: settings/SettingsNew.qml is built
// hidden as the engine (`eng`) and its sec_* rows (get / set / actions, + module rows via Modules.extend) are only
// re-drawn here Mac-style (toMac); no logic is copied. Pages without `build` are still the mock (local state only).
// Open: `qs -c lwts ipc call macsettings toggle` / `open <page id>`; a sub-page id is "<page>/<name>" (e.g. network/Details).
// Structure: sidebar (search, grouped sections split by dotted rules) | page (‹ › + title,
// hero card, grouped outlined cards with Mac rows: toggle, pop-up value, dot slider, drill-in ›, segmented, lists).
// niri floats it by title (rules.kdl "LWTS Settings").
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import qs.core
import qs.services
import qs.widgets
import "../settings"
import "../settings/components"

Scope {
  id: root
  property bool shown: false
  property bool live: false   // the window (and its engine) outlives `shown` by one tick: it parks the engine first (BT scan off, mic loopback off)
  onShownChanged: if (shown) { live = true; System.refresh() } else Qt.callLater(() => { if (!root.shown) root.live = false })
  property string page: "general"
  property string fit: ""   // "<page> <content h>/<view h>": no-scroll probe (ipc macsettings fit)
  readonly property var aliases: ({ gaming: "games", apps: "desktop", dock: "desktop", system: "general", devices: "keyboard", preferences: "desktop", personalization: "appearance" })
  signal navigate(string id)
  signal testKey(int k)   // ipc macsettings key <up|down|left|right|enter|tab>: drives the key cursor without synthetic keys
  property string kInfo: ""   // ipc macsettings kinfo: "<page> row <kRow>/<stops> <row label>"
  function open(id) { const k = aliases[id] || id; if (k) { root.page = k; navigate(k) } shown = true }   // navigate: also when page already equals id
  function toggle() { shown = !shown }

  LazyLoader {
    active: root.live
    FloatingWindow {
      id: win
      visible: root.shown
      title: "LWTS Settings"
      implicitWidth: Theme.wSettings; implicitHeight: Math.round(Theme.uiH * 0.85)   // spec 3: window 1120 wide, at most 85 % of the screen height
      color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opWindow)
      onVisibleChanged: if (!visible) root.shown = false

      readonly property int fs: Theme.tBody
      // ---- navigation: page id + a back / forward history (Mac toolbar ‹ ›)
      property var hist: [root.page]
      property int at: 0
      readonly property string cur: hist[at]
      // page transition direction: 1 = deeper (sub-page / forward, slides in from the right), -1 = back (from the left), 0 = sideways (sidebar: fade + rise)
      property int navDir: 0
      function go(id) { id = root.aliases[id] || id; if (id === cur) return; const p = pageOf(id); navDir = (p && String(p.parent || "") === cur) || id.startsWith(cur + "/") ? 1 : 0
                        hist = hist.slice(0, at + 1).concat([id]); at = hist.length - 1 }
      // back: the history first; with none (opened straight on a sub-page) go up to the parent page (Arrangement -> Displays)
      function parentId() { const p = pageOf(cur); return p && p.parent ? String(p.parent) : "" }
      readonly property bool canBack: at > 0 || parentId() !== ""
      function back() { navDir = -1; if (at > 0) { at--; return } const p = parentId(); if (p) { hist = [p].concat(hist); at = 0 } }
      function fwd() { if (at < hist.length - 1) { navDir = 1; at++ } }
      Connections { target: root; function onNavigate(id) { win.go(id) } }
      // the sidebar keeps its section lit on a sub-page
      readonly property string side: pageOf(cur).parent || stubParent[cur] || cur
      property var stubParent: ({})
      function openLink(r) {
        const id = r.go || ("stub:" + r.l);
        if (!pages[id] && id.indexOf("/") < 0) { const o = Object.assign({}, stubParent); o[id] = side; stubParent = o }
        go(id)
      }
      function pageOf(id) {
        if (pages[id]) return pages[id];
        const k = id.indexOf("/");
        if (k > 0 && pages[id.slice(0, k)]) {   // sub-page of a wired page: its own builder, else the engine rows of that tab / header
          const par = id.slice(0, k), name = id.slice(k + 1), pp = pages[par];
          return { title: name, parent: pp.parent || par, src: pp.src,
                   monmap: par === "displays" && name === "Arrangement",
                   qsgrid: par === "control" && name === "Arrange tiles",
                   build: (pp.subs && pp.subs[name]) || (() => win.eCards(win.eBlocks(pp.src).filter(b => b.tab === name || b.h === name))) }
        }
        const t = id.indexOf("stub:") === 0 ? id.slice(5) : id;
        return { title: t, cards: [{ rows: [{ t: "info", l: "Not in the mock yet", v: "" }] }] }
      }

      // ---- the engine: settings/SettingsNew.qml, hidden; its section follows the page so its own on-open scans run
      // (Wi-Fi / Network: NetInfo, VPN list, profile; Bluetooth: discovery; Sound: sound packs, mic loopback state; modules)
      Loader { id: engL; asynchronous: true; visible: false; sourceComponent: SettingsNew {} onLoaded: win.syncEng() }
      readonly property var eng: engL.status === Loader.Ready ? engL.item : null
      readonly property string engSec: pageOf(cur).src || ""
      onEngSecChanged: syncEng()
      function syncEng() {
        if (!eng) return;
        if (engSec === "network") eng.refreshRemote();   // the firewall row comes from System -> Advanced
        const i = eng.sections.findIndex(s => s.id === engSec), want = i >= 0 ? i : 0;
        if (eng.section !== want) eng.section = want;
      }
      function park() {
        if (!eng) return;
        if (eng.listenId) Quickshell.execDetached(["pactl", "unload-module", eng.listenId]);
        eng.section = 0;
      }
      Connections { target: root; function onShownChanged() { if (!root.shown) win.park() } }

      // ---- D134/D132/D138/D140/D148/D149/D150 live state & probes ----
      property string soundDrawer: ""   // the one open Sound drawer: "mixer" | "dev" | "groups"
      property real soundClosedH: 0     // Sound page content height with every drawer shut: the open one gets the rest of the window
      function drawerSet(id, open) { if (open) soundDrawer = id; else if (soundDrawer === id) soundDrawer = "" }
      readonly property var audioStreams: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && !(n.name || "").startsWith("easyeffects_"))
      PwObjectTracker { objects: win.cur === "sound/Mixer" ? win.audioStreams : [] }
      property string btDevAddr: ""
      property bool resetArmed: false
      Timer { id: resetArmTimer; interval: 5000; onTriggered: win.resetArmed = false }

      property var privInfo: ({ portal: "Checking…", cam: "Checking…" })
      Process {
        id: privScan
        command: ["bash", "-c", "p=$(systemctl --user is-active xdg-desktop-portal 2>/dev/null); "
          + "c=$(grep -m1 '^org.freedesktop.impl.portal.ScreenCast=' \"$HOME/.config/xdg-desktop-portal/niri-portals.conf\" 2>/dev/null | cut -d= -f2); "
          + "echo \"portal=${p:-off}${c:+ · $c}\"; "
          + "if ls /dev/video* >/dev/null 2>&1; then "
          + "  pids=$(fuser /dev/video* 2>/dev/null | tr -s ' ' '\\n' | grep -E '^[0-9]+$' | sort -u | tr '\\n' ','); "
          + "  if [ -n \"$pids\" ]; then echo \"cam=$(ps -o comm= -p ${pids%,} 2>/dev/null | sort -u | paste -sd ', ')\"; else echo 'cam=None in use'; fi; "
          + "else echo 'cam=No camera device'; fi"]
        stdout: StdioCollector { onStreamFinished: {
          const o = { portal: "Unknown", cam: "None in use" };
          for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim() }
          win.privInfo = o;
        } }
      }

      property var userInfo: ({ gecos: "", groups: "", face: false, autologin: "Checking…" })
      property int faceRev: 0
      Process {
        id: userScan
        running: true
        command: ["bash", "-c", "u=\"${USER:-$(id -un)}\"; g=$(getent passwd \"$u\" | cut -d: -f5 | cut -d, -f1); "
          + "gr=$(id -Gn \"$u\" 2>/dev/null); fc=no; [ -f \"$HOME/.face\" ] && fc=yes; "
          + "al=$(grep -E '^\\s*command\\s*=' /etc/greetd/config.toml 2>/dev/null | head -1); "
          + "echo \"gecos=$g\"; echo \"groups=$gr\"; echo \"face=$fc\"; echo \"autologin=$al\""]
        stdout: StdioCollector { onStreamFinished: {
          const o = { gecos: "", groups: "", face: false, autologin: "Off" };
          for (const l of text.split("\n")) {
            const i = l.indexOf("="); if (i < 0) continue;
            const k = l.slice(0, i), v = l.slice(i + 1).trim();
            if (k === "face") o.face = v === "yes";
            else if (k === "autologin") o.autologin = v ? (v.indexOf("niri") >= 0 ? "Enabled (greetd · niri)" : "Configured") : "Off";
            else o[k] = v;
          }
          win.userInfo = o;
          win.faceRev++;
        } }
      }

      property var snapInfo: ({ sync: "Checking…", snappac: "Checking…", rows: [] })
      Process {
        id: snapScan
        command: ["bash", "-c", "s=$(systemctl is-enabled limine-snapper-sync.service 2>/dev/null || echo disabled); "
          + "p=$(pacman -Q snap-pac 2>/dev/null || echo 'not installed'); "
          + "echo \"sync=$s\"; echo \"snappac=$p\"; "
          + "snapper -c root --csvout list --columns number,date,description 2>/dev/null | tail -n 6 | sed 's/^/row=/'"]
        stdout: StdioCollector { onStreamFinished: {
          const o = { sync: "disabled", snappac: "not installed", rows: [] };
          for (const l of text.split("\n")) {
            if (l.startsWith("sync=")) o.sync = l.slice(5).trim();
            else if (l.startsWith("snappac=")) o.snappac = l.slice(8).trim();
            else if (l.startsWith("row=")) { const p = l.slice(4).split(","); if (p[0] && /^\d+$/.test(p[0].trim())) o.rows.push(p) }
          }
          win.snapInfo = o;
        } }
      }

      property var backupInfo: ({ count: 0, latest: "None" })
      Process {
        id: backupScan
        command: ["bash", "-c", "ls -t \"$HOME\"/.config/themes/settings.toml.backup-* 2>/dev/null | { mapfile -t a; echo ${#a[@]}; [ ${#a[@]} -gt 0 ] && basename \"${a[0]}\" || echo None; }"]
        stdout: StdioCollector { onStreamFinished: {
          const l = text.trim().split("\n");
          win.backupInfo = { count: Number(l[0] || 0), latest: l[1] || "None" };
        } }
      }

      property var lwtsGit: ({ branch: "dev", last: "Checking…", dirty: 0, remote: "Not checked" })
      Process {
        id: lwtsGitScan
        command: ["bash", "-c", "d=''; for c in \"$HOME/Projects/LWTS/git\" \"$HOME/Projects/LWTS-Lightweight-Wayland-Tiling-Shell\"; do [ -d \"$c/.git\" ] && { d=\"$c\"; break; }; done; [ -n \"$d\" ] || { echo 'branch=—'; echo 'last=Repo not found'; exit 0; }; "
          + "echo \"branch=$(git -C \"$d\" rev-parse --abbrev-ref HEAD 2>/dev/null)\"; "
          + "echo \"last=$(git -C \"$d\" log -1 --format='%h · %cs · %s' 2>/dev/null)\"; "
          + "echo \"dirty=$(git -C \"$d\" status --porcelain 2>/dev/null | wc -l)\""]
        stdout: StdioCollector { onStreamFinished: {
          const o = Object.assign({}, win.lwtsGit);
          for (const l of text.split("\n")) {
            const i = l.indexOf("="); if (i < 0) continue;
            const k = l.slice(0, i), v = l.slice(i + 1).trim();
            o[k] = k === "dirty" ? Number(v || 0) : v;
          }
          win.lwtsGit = o;
        } }
      }
      Process {
        id: lwtsRemoteCheck
        command: ["bash", "-c", "d=''; for c in \"$HOME/Projects/LWTS/git\" \"$HOME/Projects/LWTS-Lightweight-Wayland-Tiling-Shell\"; do [ -d \"$c/.git\" ] && { d=\"$c\"; break; }; done; [ -n \"$d\" ] || exit 1; "
          + "loc=$(git -C \"$d\" rev-parse --short HEAD 2>/dev/null); "
          + "rem=$(git -C \"$d\" ls-remote --heads origin dev 2>/dev/null | cut -c1-7); "
          + "[ -z \"$rem\" ] && echo 'Offline or unreachable' || { [ \"$loc\" = \"$rem\" ] && echo \"Up to date ($loc)\" || echo \"Remote $rem · Local $loc\"; }"]
        stdout: StdioCollector { onStreamFinished: win.lwtsGit = Object.assign({}, win.lwtsGit, { remote: text.trim() || "Offline" }) }
      }
      Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: root.shown && win.cur === "games" && !!win.eng; onTriggered: win.eng.gpuPoll() }   // live GPU sensors
      SystemClock { id: dtClock; precision: SystemClock.Minutes; enabled: root.shown && win.cur === "datetime" }
      onCurChanged: {
        boxQ = ""; kRow = kRow >= 0 ? 0 : -1; soundDrawer = "";   // drawers are rebuilt shut
        monDraft = ({});   // an unapplied arrangement is dropped when leaving the page
        if (cur === "privacy") privScan.running = true;
        else if (cur === "users") userScan.running = true;
        else if (cur === "snapshots") snapScan.running = true;
        else if (cur === "transfer") backupScan.running = true;
        else if (cur === "update") lwtsGitScan.running = true;
      }
      // engine rows of one section (+ module rows), split into blocks { tab, h, rows } at every tab / header
      function eSec(id) { const s = eng ? eng["sec_" + id] : null; return s ? Modules.extend([s]).find(o => o.id === id) : null }
      // "Default output / input" = the standard LWTS pop-up row (window menu): options are the visible devices at page build time
      function defaultPickRow(out) {
        const list = Pipewire.nodes.values.filter(n => !n.isStream && n.audio && (out ? n.isSink : !n.isSink)
                                                       && !(n.name || "").startsWith("easyeffects_") && !(n.name || "").includes(".monitor")
                                                       && (Prefs.get("audio_hidden", []) || []).indexOf(n.name) < 0);
        return { t: "pop", l: out ? "Default output" : "Default input", s: "",
                 opts: list.map(n => [n.name, Audio.label(n)]), live: true,
                 get: () => { const d = out ? Audio.sink : Audio.source; return d ? d.name : "" },
                 set: name => { const n = list.find(x => x.name === name); if (!n) return; if (out) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n } }
      }
      function eBlocks(id) {
        const s = eSec(id); if (!s) return [];
        const out = []; let tab = "", cur = null;
        for (const r of [].concat(...s.rows.map(x => x && x.type === "multi" ? eng.expandMulti(x, false) : [x]))) {
          if (!r) continue;
          if (r.type === "tab") { tab = r.label; cur = null; continue }
          if (r.type === "header") { cur = { tab, h: r.label, rows: [] }; out.push(cur); continue }
          if (!cur) { cur = { tab, h: "", rows: [] }; out.push(cur) }
          cur.rows.push(r);
        }
        return out;
      }
      // blocks from the one headed `from` up to (not incl.) the one headed `to`, flattened into one list: each block's header
      // becomes a caption row ("cap") inside it (long grouped lists that live in one box)
      function eRange(bs, from, to) { const i = bs.findIndex(b => b.h === from); if (i < 0) return []; let j = to ? bs.findIndex((b, k) => k > i && b.h === to) : -1; if (j < 0) j = bs.length; return bs.slice(i, j) }
      function eFlat(bs, skipFirstHead) { return [].concat(...bs.map((b, i) => (b.h && !(skipFirstHead && i === 0) ? [{ t: "cap", l: b.h }] : []).concat(b.rows.map(toMac)))) }
      function eRow(id, label) { for (const b of eBlocks(id)) for (const r of b.rows) if (r.label === label) return r; return null }
      function eCards(bs, h) { return bs.filter(b => b.rows.length).map(b => ({ h: h !== undefined ? h : b.h, rows: b.rows.map(toMac) })) }
      // one engine row -> one Mac row (live rows carry get / set; the delegate reads them, so values stay live)
      function toMac(r) {
        const s = r.desc || "";
        if (r.type === "choice" && eng.isSwitch(r)) return { t: "toggle", l: r.label, s, get: () => eng.switchOn(r), set: () => eng.toggleSwitch(r) };
        if (r.type === "choice") return { t: "seg", l: r.label, s, opts: r.options, get: r.get, set: r.set };
        if (r.type === "cycle") return { t: "pop", l: r.label, s, opts: r.options, get: r.get, set: r.set };
        if (r.type === "slider") return { t: "ks", l: r.label, s, steps: r.steps, unit: r.unit, format: r.format || null, get: r.get, set: r.set };
        if (r.type === "info") return { t: "info", l: r.label, v: typeof r.value === "function" ? r.value() : r.value, vf: r.live && typeof r.value === "function" ? r.value : null };   // live: value re-read by the delegate
        if (r.type === "action") return { t: "act", l: r.label, s, b: r.buttons || [] };
        if (r.type === "input") return { t: "field", l: r.label, s, e: r, get: r.get };
        if (r.type === "hotkey") return { t: "hotkey", l: r.label, s, e: r };
        if (r.type === "padview") return { t: "padview", part: r.part || "l" };
        if (r.type === "padwiz") return { t: "padwiz" };
        if (r.type === "mouseview") return { t: "mouseview" };
        if (r.type === "kbview") return { t: "kbview" };
        if (r.type === "soundview") return { t: "soundview" };
        if (r.type === "micview") return { t: "micview" };
        if (r.type === "cardsview") return { t: "cardsview" };
        if (r.type === "devout") return { t: "devout" };
        if (r.type === "devin") return { t: "devin" };
        if (r.type === "soundgroups") return { t: "soundgroups" };
        if (r.type === "meter") return { t: "meter", l: r.label };
        if (r.type === "repeattest") return { t: "repeattest", l: r.label, s };
        if (r.type === "kbswitch" || r.type === "kbcaps") return { t: r.type, l: r.label, s };
        if (r.type === "picker") return { t: "link", icon: "palette", l: r.label, v: String(r.value ? r.value() : "").toUpperCase(), go: "wallpaper" };   // the Wallpaper page holds wallpapers + themes
        if (r.type === "progress") return { t: "info", l: r.label, v: r.text || "" };
        return { t: "info", l: r.label || "", v: "" };
      }
      function optLabel(opts, v) { const o = (opts || []).find(x => String(x[0]) === String(v)); return o ? String(o[1]) : (v === undefined ? "" : String(v)) }
      function fv(x) { return typeof x === "function" ? x() : (x || "") }
      // Arrangement draft: drags and typed X / Y move monitors only on the map; Apply sends them to niri (then Keep / Revert)
      property var monDraft: ({})
      readonly property bool hasDraft: Object.keys(monDraft).length > 0
      function monLayout() { return eng ? eng.monLogical().map(m => monDraft[m.name] ? Object.assign({}, m, monDraft[m.name]) : m) : [] }
      function setDraft(name, x, y) { const d = Object.assign({}, monDraft), real = (eng ? eng.monLogical() : []).find(m => m.name === name);
                                      if (real && real.x === x && real.y === y) delete d[name]; else d[name] = { x: x, y: y }; monDraft = d }
      function draftDrop(i, x, y, tol) {   // snap to the nearest side of a neighbour (start / centre / end aligned when close), like the old live drop
        const ms = monLayout(), me = ms[i]; if (!me) return; let best = null, bd = 1e9;
        for (let j = 0; j < ms.length; j++) {
          if (j === i) continue; const o = ms[j];
          for (const side of ["right", "left", "up", "down"]) {
            const horiz = side === "right" || side === "left";
            const cx0 = side === "right" ? o.x + o.w : side === "left" ? o.x - me.w : x;
            const cy0 = side === "up" ? o.y - me.h : side === "down" ? o.y + o.h : y;
            const free = horiz ? cy0 : cx0, os = horiz ? o.y : o.x, ol = horiz ? o.h : o.w, ml = horiz ? me.h : me.w;
            let f = Math.max(os - ml + 1, Math.min(os + ol - 1, free));
            let al = false;
            for (const a of [os, os + (ol - ml) / 2, os + ol - ml]) if (Math.abs(f - a) < tol) { f = a; al = true; break }
            if (!al) f = Math.max(os - ml + 1, Math.min(os + ol - 1, Math.round(f / gridStep) * gridStep));   // else on the dot grid
            const cx = horiz ? cx0 : f, cy = horiz ? f : cy0, d = Math.hypot(cx - x, cy - y);
            if (d < bd) { bd = d; best = [Math.round(cx), Math.round(cy)] }
          }
        }
        if (best) setDraft(me.name, best[0], best[1]); else monDraft = Object.assign({}, monDraft);   // re-bind the dragged rect
      }
      // Arrangement by keys: an arrow slides the picked monitor one grid step along its neighbour; when that cannot move it
      // (the arrow points into / away from the neighbour) it jumps by its own size, to the next side
      function monKey(dx, dy) {
        if (!eng) return; const i = eng.monSel, me = monLayout()[i]; if (!me) return;
        draftDrop(i, me.x + dx * gridStep, me.y + dy * gridStep, 1);
        const now = monLayout()[i]; if (now && now.x === me.x && now.y === me.y) draftDrop(i, me.x + dx * me.w, me.y + dy * me.h, 1);
      }
      function gcd(a, b) { a = Math.abs(a); b = Math.abs(b); while (b) { [a, b] = [b, a % b] } return a }
      readonly property int gridStep: { const ms = monLayout(); let g = 0; for (const m of ms) for (const v of [m.x, m.y, m.w, m.h]) g = gcd(g, v); return Math.max(8, g || 40) }   // dots land on every monitor edge
      function applyDraft() { for (const n in monDraft) Look.setDisplay(n, "position", monDraft[n].x + "x" + monDraft[n].y); monDraft = ({}); System.refresh() }
      function monOrder() { return System.monitors.slice().sort((a, b) => a.x - b.x || a.y - b.y) }   // left to right, as they stand
      function monNum(name) {   // the main display is 1, the rest follow left to right
        const p = primaryName(), rest = monOrder().map(m => m.name).filter(n => n !== p);
        return name === p ? 1 : rest.indexOf(name) + 2;
      }
      Binding { target: Look; property: "displaySel"; value: (win.curMon() || {}).name || "" }
      property var scaleDraft: null   // { name, v } while the Scale slider moves; sent to niri when it stops
      Timer { id: scaleApply; interval: 700; onTriggered: { const d = win.scaleDraft; if (d) Look.setDisplay(d.name, "scale", d.v / 100); clearDraft.restart() } }
      Timer { id: clearDraft; interval: 1500; onTriggered: win.scaleDraft = null }   // niri has reported the new scale by then
      function primaryName() { return Prefs.get("primary_monitor", "") || (System.monitors.find(m => m.x === 0 && m.y === 0) || {}).name || "" }
      function curMon() {
        const all = System.monitors; if (!all.length) return null;
        return (eng && eng.dspSel ? all.find(x => x.name === eng.dspSel) : null) || all[0];
      }
      // pop-up button -> the button itself unfolds into its list (UiDropList, the old bar-Settings look; was a UiMenu under it)
      function popMenu(item, r) { dropList.open(item, r) }

      // ---- keys (keyboard = mouse): one cursor. kRow -1 = the sidebar (Up / Down pick a section, Right / Enter / Tab enter the page);
      // on the page Up / Down / Tab walk the rows that do something, Enter / Space acts, Left / Right change a value (segment, pop-up,
      // slider) or pick a button; Left elsewhere goes back to the sidebar. Esc / Backspace = back (Shortcuts below).
      property int kRow: -1
      property int kBtn: 0
      property Item kItem: null       // the row delegate under the cursor (its kKey() does the row's own action)
      property string boxQ: ""        // filter of the page's long list box
      property string boxType: ""     // a letter typed on the page goes to that filter
      onKRowChanged: kBtn = 0
      function kActable(r) { return !!r && (["toggle", "link", "app", "net", "dev", "pop", "seg", "ks", "field", "hotkey", "kbswitch", "kbcaps", "wallhero", "walltools", "wallpick", "wallstyle"].indexOf(r.t) >= 0 || (r.t === "act" && !!r.b && r.b.length > 0)) }

      // ---- mock state: toggles / pop-ups / sliders / segments by "page.card.row"
      property var mock: ({})
      function val(k, d) { return mock[k] !== undefined ? mock[k] : d }
      function setVal(k, v) { const o = Object.assign({}, mock); o[k] = v; mock = o }

      // ---- the sidebar: Mac order and Mac names verbatim (settings-mac-structure.md = THE LAW)
      readonly property bool isLaptop: (win.eng && win.eng.laptop) || !!(Session.bat && Session.bat.isLaptopBattery)
      readonly property bool hasPadInput: !!(win.eng && (win.eng.hasTouchpad || win.eng.hasTrackpoint))
      readonly property var groups: [
        [["wifi", "wifi-high", "Wi-Fi"], ["bluetooth", "bluetooth", "Bluetooth"], ["network", "network", "Network"]],
        [["notifications", "bell", "Notifications"], ["sound", "speaker-high", "Sound"], ["focus", "moon-stars", "Focus"],
         ["wellbeing", "timer", "Wellbeing"]],
        [["general", "gear", "General"], ["appearance", "palette", "Appearance"], ["accessibility", "eye", "Accessibility"],
         ["control", "sliders-horizontal", "Control Center"], ["spotlight", "magnifying-glass", "Spotlight"],
         ["privacy", "shield-check", "Privacy & Security"], ["desktop", "desktop", "Desktop & Dock"],
         ["displays", "monitor", "Displays"], ["wallpaper", "image", "Wallpaper"], ["screensaver", "moon", "Screen Saver"]],
        [["power", isLaptop ? "battery-charging" : "lightning", isLaptop ? "Battery" : "Energy"],
         ["lock", "lock", "Lock Screen"], ["users", "user", "Users & Groups"]],
        [["games", "game-controller", "Games"], ["clips", "film-slate", "Roman clip that shi"], ["autosort", "folder-simple", "Auto-Sort"]],
        [["keyboard", "keyboard", "Keyboard"], ["mouse", "mouse", "Mouse"]]
         .concat(hasPadInput ? [["trackpad", "hand", "Trackpad"]] : [])
         .concat([["controllers", "game-controller", "Game Controllers"], ["printers", "printer", "Printers & Scanners"]])
      ]
      readonly property var iconOf: { const m = {}; for (const g of groups) for (const s of g) m[s[0]] = s[1]; return m }
      property string filter: ""

      // ---- the pages (mock contents = our real functions, Mac order and names)
      readonly property var pages: ({
        // parked (not in sidebar per D135)
        pinned: { title: "Pinned", src: "pinned",   // the engine's pin registry (settings.toml `pinned`): the same row objects, no copies
          build: () => { const rs = (win.eng.pinnedRows || []).filter(r => r.type !== "header" && r.type !== "tab").map(win.toMac);
                         return [{ rows: rs.length ? rs : [{ t: "info", l: "Nothing pinned", v: "" }] }] } },
        // ---- WIRED (engine rows): Wi-Fi, Bluetooth, Network, Sound
        wifi: { title: "Wi-Fi", desc: "Set up Wi-Fi to wirelessly connect to the internet.", src: "wifi", hero: () => win.eRow("wifi", "Wi-Fi"),
          build: () => {
            const bs = win.eBlocks("wifi"), top = bs.find(b => b.h === ""), nets = bs.find(b => b.h === "Networks");
            if (!top) return [{ rows: [{ t: "info", l: "No Wi-Fi adapter", v: "" }] }];
            return [{ rows: top.rows.filter(r => r.label !== "Wi-Fi").map(win.toMac) },
                    { h: "Networks", rows: nets && nets.rows.length ? nets.rows.map(r => Object.assign(win.toMac(r), r.type === "action" ? { icon: "wifi-high" } : {}))
                                                                   : [{ t: "info", l: Networking.wifiEnabled ? "Searching…" : "Wi-Fi is off", v: "" }] },
                    { rows: [{ t: "link", icon: "broadcast", l: "Hotspot", v: String(Prefs.get("hotspot_ssid", "LWTS")).toUpperCase(), go: "wifi/Hotspot" }] }]
          } },
        bluetooth: { title: "Bluetooth", desc: "Connect to accessories you can use for activities such as streaming music, typing and gaming.", src: "bluetooth",
          hero: () => win.eRow("bluetooth", "Bluetooth"),
          build: () => {
            const rows = [].concat(...win.eBlocks("bluetooth").map(b => b.rows));
            if (!rows.length || !Bluetooth.defaultAdapter) return [{ rows: [{ t: "info", l: "No Bluetooth adapter", v: "" }] }];
            const devs = rows.filter(r => r.type === "action"), look = rows.find(r => r.label === "Look for new devices");
            const dev = r => Object.assign(win.toMac(r), { icon: "bluetooth" });
            const mine = devs.filter(r => !/^Nearby/.test(r.desc)), near = devs.filter(r => /^Nearby/.test(r.desc));
            const paired = Bluetooth.devices.values.filter(d => d.connected || d.paired);
            const details = paired.map(d => ({ t: "link", icon: "info", l: d.name || d.address, v: d.connected ? "CONNECTED" : "PAIRED",
              act: () => { win.btDevAddr = d.address; win.go("bluetooth/Device") } }));
            return [{ h: "My devices", rows: mine.length ? mine.map(dev) : [{ t: "info", l: "No paired devices", v: "" }] },
                    { h: "Nearby devices", rows: near.length ? near.map(dev) : [{ t: "info", l: Bluetooth.defaultAdapter.discovering ? "Searching…" : "None", v: "" }] }]
                   .concat(details.length ? [{ h: "Device details", rows: details }] : [])
                   .concat(look ? [{ rows: [win.toMac(look)] }] : [])
          },
          subs: { "Device": () => {
            const d = Bluetooth.devices.values.find(x => x.address === win.btDevAddr);
            if (!d) return [{ rows: [{ t: "info", l: "Device not found", v: "" }] }];
            return [{ rows: [
              { t: "info", l: "Name", v: d.name || d.deviceName || d.address },
              { t: "info", l: "Address", v: d.address || "" },
              { t: "info", l: "State", v: d.connected ? "Connected" : d.paired ? "Paired" : "Nearby" }
            ].concat(d.batteryAvailable ? [{ t: "info", l: "Battery", v: Math.round(d.battery * 100) + "%" }] : []) },
            { rows: [
              { t: "toggle", l: "Trusted", s: "Allow automatic reconnection", get: () => !!d.trusted, set: () => { d.trusted = !d.trusted } },
              { t: "toggle", l: "Blocked", get: () => !!d.blocked, set: () => { d.blocked = !d.blocked } },
              { t: "act", l: "Connection", b: [d.connected ? ["Disconnect", () => d.disconnect()] : d.paired ? ["Connect", () => d.connect()] : ["Pair", () => d.pair()]]
                .concat(d.paired ? [["Forget", () => { d.forget(); win.back() }]] : []) }
            ] }];
          } } },
        network: { title: "Network", src: "network",
          build: () => {
            const w = win.eng.wifiDev, e = win.eng.wired, fm = win.eRow("network", "Flight mode"), vpn = win.eng.vpnConns, fw = win.eRow("system", "Firewall (nftables)");
            const wifiV = !w ? "NONE" : w.connected ? "CONNECTED" : Networking.wifiEnabled ? "NOT CONNECTED" : "OFF";
            const ethV = !e ? "NONE" : e.connected ? "CONNECTED" : "CABLE UNPLUGGED";
            return [{ rows: fm ? [Object.assign(win.toMac(fm), { icon: "airplane-tilt" })] : [] },
                    { rows: [{ t: "link", icon: "wifi-high", l: "Wi-Fi", v: wifiV, led: !!(w && w.connected), go: "wifi" },
                             e && e.connected ? { t: "link", icon: "plugs-connected", l: "Ethernet", v: ethV, led: true, go: "network/Details" }
                                              : { t: "info", icon: "plugs-connected", l: "Ethernet", v: ethV },
                             { t: "link", icon: "shield-check", l: "VPN", v: vpn.some(c => c.active) ? "CONNECTED" : vpn.length ? vpn.length + " PROFILES" : "NONE", go: "network/VPN" }]
                            .concat(win.eng.modemPresent ? [{ t: "link", icon: "sim-card", l: "Mobile", v: "MODEM", go: "network/Mobile" }] : []) },
                    { rows: [{ t: "link", icon: "info", l: "Details", v: String(win.eng.np.id || "").toUpperCase(), go: "network/Details" }] },
                    { h: "Firewall", rows: fw ? [{ t: "info", icon: "wall", l: "Firewall (nftables)",
                                                   v: win.eng.netRemote.fwEnabled === undefined ? "Checking…" : win.eng.netRemote.fwEnabled ? "On at boot" : "Not enabled" }] : [] }]
          },
          subs: { Details: () => {   // Mac Details…: the active connection: status, profile, TCP/IP + DNS, hardware
            const bs = win.eBlocks("network");
            return win.eCards(bs.filter(b => b.tab === "Connection" && b.h === "").map(b => ({ h: "", rows: b.rows.filter(r => r.label !== "Flight mode") })))
              .concat(win.eCards(bs.filter(b => b.tab === "IP & DNS"), "TCP/IP & DNS"))
              .concat(win.eCards(bs.filter(b => b.tab === "Connection" && b.h === "Advanced"), "Hardware"))
          } } },
        notifications: { title: "Notifications", src: "notifications",
          build: () => {
            const bs = win.eBlocks("notifications").filter(b => b.tab === "Notifications");
            const fv = Notifs.mode === "silence" ? "SILENCE" : Notifs.mode === "dot" ? "DOT ONLY" : "DOT + POP-UPS";
            return [{ rows: [
              { t: "link", icon: "moon-stars", l: "Focus", v: fv, led: Notifs.dnd, go: "focus" },
              { t: "link", icon: "app-window", l: "Per-app notifications", v: Notifs.muted.length ? Notifs.muted.length + " MUTED" : "ALL ALLOWED", go: "notifications/Apps" }
            ] }]
              .concat(win.eCards(bs.filter(b => b.h === "Pop-ups")))
              .concat(win.eCards(bs.filter(b => b.h === "History")))
          },
          subs: { "Apps": () => {
            const seen = new Set();
            const list = [];
            for (const a of Notifs.muted) if (a && !seen.has(a)) { seen.add(a); list.push(a) }
            for (const n of Notifs.list) if (n.appName && !seen.has(n.appName)) { seen.add(n.appName); list.push(n.appName) }
            const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay && a.name).map(a => a.name).sort((a, b) => a.localeCompare(b));
            for (const a of apps) if (!seen.has(a)) { seen.add(a); list.push(a) }
            // one list in a box (no page scroll): muted first, then every app; on = its notifications show
            const rows = list.map(a => ({ t: "toggle", l: a, get: () => !Notifs.muted.includes(a), set: () => Notifs.setMuted(a, !Notifs.muted.includes(a)) }));
            return [{ h: "Allow notifications", box: true, rows: rows.length ? rows : [{ t: "info", l: "No applications found", v: "" }] }];
          } } },
        sound: { title: "Sound", src: "sound", num: () => String(Audio.pct(Audio.volume)), unit: "%",
          numCap: () => (Audio.muted ? "MUTED · " : "") + (Audio.sink ? win.eng.audioLabel(Audio.sink) : "No output"),
          build: () => {   // Mac: Sound effects, then Output | Input with its devices and levels; Mixer + module tabs = › rows
            const bs = win.eBlocks("sound"), io = win.val("sound.io", "Output"), known = ["Output", "Input", "System sounds"];
            const more = bs.map(b => b.tab).filter((t, i, a) => t && known.indexOf(t) < 0 && a.indexOf(t) === i);
            const links = [].concat(more.map(t => ({ t: "link", icon: t === "EasyEffects" ? "waveform" : "sliders-horizontal", l: t, go: "sound/" + t })));
            const ioCards = win.eCards(bs.filter(b => b.tab === io));
            if (io === "Output" && ioCards.length) ioCards[0].rows = ioCards[0].rows.concat([{ t: "mixerdrawer" }]);   // mixer = end of the output block, above the devices
            // Output | Input tabs + the default-device picker live inside the picture (SoundView / MicView), user 2026-12-01
            return ioCards
              .concat(win.eCards(bs.filter(b => b.tab === "System sounds"), "Sound effects"))
              .concat(links.length ? [{ rows: links }] : [])
          },
          subs: { "Mixer": () => {
            const streams = win.audioStreams;
            if (!streams.length) return [{ rows: [{ t: "info", l: "No apps playing audio", v: "" }] }];
            const steps = win.eng.rng(0, Math.round(Audio.maxVolume * 100), 1);
            return streams.map(n => ({
              h: (n.properties && n.properties["application.name"]) || n.description || n.name || "App",
              rows: [
                { t: "ks", l: "Volume", steps, unit: "%",
                  get: () => n.audio ? Math.round(n.audio.volume * 100) : 0,
                  set: v => { if (n.audio) n.audio.volume = v / 100 } },
                { t: "toggle", l: "Mute",
                  get: () => !!(n.audio && n.audio.muted),
                  set: () => { if (n.audio) n.audio.muted = !n.audio.muted } }
              ]
            }));
          } } },
        focus: { title: "Focus", desc: "Silence notifications and pop-ups while you play or work.", src: "notifications",
          build: () => {
            const ft = Tiles.all["focus"], sl = Tiles.all["sleep"], st = Tiles.all["stream"];
            const dndV = Notifs.mode === "silence" ? "SILENCE" : Notifs.mode === "dot" ? "DOT ONLY" : "OFF";
            const gamOn = Prefs.get("notif_quiet_in_game", true) !== false;
            const workV = ft && ft.on() ? (ft.status() || "ON").toUpperCase() : (Prefs.get("modes_focus_work", 25) + " / " + Prefs.get("modes_focus_break", 5) + " MIN");
            const slpV = sl && sl.on() ? "ON" : ("CAP " + Prefs.get("modes_sleep_volume", 30) + "%");
            const stmV = st && st.on() ? "ON" : (Prefs.get("modes_stream_quiet", "silence") === "silence" ? "SILENCE" : "DOT") + (Prefs.get("modes_stream_caffeine", true) !== false ? " + CAFFEINE" : "");
            const schOn = Prefs.get("focus_sched_on", false) === true;
            return [{ rows: [
              { t: "link", icon: "moon-stars", l: "Do Not Disturb", v: dndV, led: Notifs.dnd, go: "focus/Do Not Disturb" },
              { t: "link", icon: "game-controller", l: "Gaming", v: gamOn ? "QUIET IN LITE" : "OFF", led: Session.game && gamOn, go: "focus/Gaming" },
              { t: "link", icon: "clock", l: "Work", v: workV, led: !!(ft && ft.on()), go: "focus/Work" },
              { t: "link", icon: "moon", l: "Sleep", v: slpV, led: !!(sl && sl.on()), go: "focus/Sleep" },
              { t: "link", icon: "broadcast", l: "Stream", v: stmV, led: !!(st && st.on()), go: "focus/Stream" }
            ] },
            { rows: [
              { t: "link", icon: "clock", l: "Schedule", v: schOn ? (Prefs.get("focus_sched_from", "22:00") + " – " + Prefs.get("focus_sched_to", "08:00")) : "OFF", led: schOn, go: "focus/Schedule" },
              { t: "link", icon: "app-window", l: "Allowed apps", v: Notifs.focusAllowed.length ? Notifs.focusAllowed.length + " ALLOWED" : "NONE", go: "focus/Allowed apps" }
            ] }]
          },
          subs: {
            "Do Not Disturb": () => {
              const r = win.eRow("notifications", "Mode");
              return [{ rows: r ? [win.toMac(r)] : [] }]
            },
            "Gaming": () => {
              const r = win.eRow("notifications", "Quiet while Lite mode is on");
              return [{ rows: r ? [win.toMac(r)] : [] }]
            },
            "Work": () => {
              const ft = Tiles.all["focus"];
              const bs = win.eBlocks("preferences").filter(b => b.tab === "Modes" && b.h === "Focus");
              return [{ rows: ft ? [{ t: "toggle", l: "Work mode", s: "Do Not Disturb + Pomodoro timer", get: () => ft.on(), set: () => ft.act() }] : [] }]
                .concat(win.eCards(bs, "Pomodoro"))
            },
            "Sleep": () => {
              const sl = Tiles.all["sleep"];
              const bs = win.eBlocks("preferences").filter(b => b.tab === "Modes" && b.h === "Sleep");
              return [{ rows: sl ? [{ t: "toggle", l: "Sleep mode", s: "Night light + volume cap + power timer", get: () => sl.on(), set: () => sl.act() }] : [] }]
                .concat(win.eCards(bs))
            },
            "Stream": () => {
              const st = Tiles.all["stream"];
              const bs = win.eBlocks("preferences").filter(b => b.tab === "Modes" && b.h === "Stream");
              return [{ rows: st ? [{ t: "toggle", l: "Stream mode", s: "Silence notifications + optional Caffeine", get: () => st.on(), set: () => st.act() }] : [] }]
                .concat(win.eCards(bs))
            },
            "Schedule": () => {
              const hmOk = t => /^([01]?\d|2[0-3]):[0-5]\d$/.test(String(t || "").trim());
              return [{ rows: [
                { t: "toggle", l: "Enable schedule", s: "Automatically switch notification mode",
                  get: () => Prefs.get("focus_sched_on", false) === true,
                  set: () => { Prefs.set("focus_sched_on", Prefs.get("focus_sched_on", false) !== true); Notifs.checkFocusSchedule() } },
                { t: "seg", l: "Mode", opts: [["dot", "Dot only"], ["silence", "Full silence"]],
                  get: () => Prefs.get("focus_sched_mode", "dot"),
                  set: v => Prefs.set("focus_sched_mode", v) },
                { t: "field", l: "From", s: "24-hour HH:MM", get: () => Prefs.get("focus_sched_from", "22:00"),
                  e: { placeholder: "22:00", validate: t => hmOk(t) ? "" : "HH:MM (00:00–23:59)",
                       set: t => { Prefs.set("focus_sched_from", t.trim()); Notifs.checkFocusSchedule() } } },
                { t: "field", l: "To", s: "24-hour HH:MM", get: () => Prefs.get("focus_sched_to", "08:00"),
                  e: { placeholder: "08:00", validate: t => hmOk(t) ? "" : "HH:MM (00:00–23:59)",
                       set: t => { Prefs.set("focus_sched_to", t.trim()); Notifs.checkFocusSchedule() } } }
              ] }];
            },
            "Allowed apps": () => {
              const seen = new Set(), list = [];
              for (const a of Notifs.focusAllowed) if (a && !seen.has(a)) { seen.add(a); list.push(a) }
              for (const n of Notifs.list) if (n.appName && !seen.has(n.appName)) { seen.add(n.appName); list.push(n.appName) }
              const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay && a.name).map(a => a.name).sort((a, b) => a.localeCompare(b));
              for (const a of apps) if (!seen.has(a)) { seen.add(a); list.push(a) }
              return [{ h: "Allowed during Focus (Dot only)", box: true, rows: list.map(a => ({
                t: "toggle", l: a, get: () => Notifs.focusAllowed.includes(a), set: () => Notifs.setFocusAllowed(a, !Notifs.focusAllowed.includes(a))
              })) }];
            }
          } },
        wellbeing: { title: "Wellbeing", desc: "Daily quests: hydration, posture, eye rest and sleep schedule.", src: "notifications",
          build: () => {
            const bs = win.eBlocks("notifications").filter(b => b.tab === "Daily quests");
            return bs.length ? win.eCards(bs) : [{ rows: [
              { t: "info", l: "Daily quests module", v: "DISABLED IN MODULES" },
              { t: "act", l: "Enable Daily quests", b: [["Enable", () => { Modules.setEnabled("quests", true); Quickshell.reload(false) }]] }
            ] }]
          } },
        accessibility: { title: "Accessibility", desc: "Motion, text scale, contrast and cursor.",
          build: () => [
            { h: "Motion & Transparency", rows: [
              { t: "toggle", l: "Reduce motion", s: "Disable shell and window animations",
                get: () => Prefs.get("motion", "on") === "off",
                set: () => { Prefs.set("motion", Prefs.get("motion", "on") === "off" ? "on" : "off"); NiriConf.apply() } },
              { t: "toggle", l: "Reduce transparency", s: "Use solid surfaces instead of glass",
                get: () => Prefs.transparency === "solid",
                set: () => Look.setHypr(Prefs.transparency === "solid" ? { transparency: "glass", opacity: 0.75 } : { transparency: "solid", opacity: 1 }) },
              { t: "toggle", l: "High-contrast borders", s: "Stronger window borders",
                get: () => Number(Prefs.get("border_opacity", 0.19)) >= 0.45,
                set: () => Look.setHypr({ border_opacity: Number(Prefs.get("border_opacity", 0.19)) >= 0.45 ? 0.19 : 0.6 }) }
            ] },
            { h: "Text & Cursor", rows: [
              { t: "seg", l: "Text size", opts: [[90, "90%"], [100, "100%"], [110, "110%"], [125, "125%"]],
                get: () => Number(Prefs.get("ui_scale", 100)),
                set: v => Look.oldSet("ui_scale", Number(v)) },
              { t: "seg", l: "Cursor size", opts: [["20", "Small"], ["24", "Normal"], ["32", "Large"]],
                get: () => String(Prefs.get("cursor_size", 24)),
                set: v => Look.oldSet("cursor_size", Number(v)) },
              { t: "toggle", l: "Hide cursor while typing",
                get: () => Prefs.get("cursor_hide_typing", false) === true,
                set: () => { Prefs.set("cursor_hide_typing", Prefs.get("cursor_hide_typing", false) !== true); NiriConf.apply() } }
            ] }
          ] },
        privacy: { title: "Privacy & Security", desc: "Active microphone, camera, screen sharing and system protection.", src: "system",
          build: () => {
            const casts = Compositor.castList;
            // capture streams that take a microphone (a ".monitor" source = sound output, not the mic), one row per app
            const appOf = n => { const nm = String(n.name || ""), an = n.properties && n.properties["application.name"];
                                 return /^gsr-|gpu-screen-recorder/i.test(nm) || /gpu-screen-recorder/i.test(an || "") ? "Instant replay (Clips)" : an || n.description || nm };
            const micApps = Array.from(new Set(Pipewire.nodes.values.filter(n => n.isStream && !n.isSink && !(n.name || "").startsWith("easyeffects_") && !/\.monitor/.test(n.name || "")).map(appOf)));
            const fw = win.eng && win.eng.netRemote ? win.eng.netRemote.fwEnabled : undefined;
            const castRows = casts.length
              ? casts.map(c => ({ t: "info", icon: "broadcast", l: Compositor.castTarget(c), v: "CASTING" }))
                  .concat([{ t: "act", l: "Screen sharing", b: [["Stop all", () => Compositor.stopCasts()]] }])
              : [{ t: "info", icon: "broadcast", l: "Screen sharing", v: "None active" }];
            const micRows = (micApps.length
              ? micApps.map(a => ({ t: "info", icon: "microphone", l: a, v: "RECORDING" }))
              : [{ t: "info", icon: "microphone", l: "Microphone", v: "Not in use" }])
              .concat([{ t: "toggle", l: "Mute microphone", get: () => Audio.micMuted, set: () => Audio.toggleMic() }]);
            return [
              { h: "Screen Recording & Casting", rows: castRows },
              { h: "Microphone", rows: micRows },
              { h: "Camera", rows: [{ t: "info", icon: "camera", l: "Video devices", v: win.privInfo.cam || "Checking…" }] },
              { h: "Portals & Firewall", rows: [
                { t: "info", icon: "shield-check", l: "xdg-desktop-portal", v: win.privInfo.portal || "Checking…" },
                { t: "link", icon: "wall", l: "Firewall (nftables)", v: fw === undefined ? "Checking…" : fw ? "On at boot" : "Not enabled", go: "network" }
              ] }
            ];
          } },
        autosort: { title: "Auto-Sort", desc: "Files saved in the top of Downloads, Pictures and Documents move into the right subfolder by themselves. Nothing is deleted or overwritten.",
          build: () => {
            const A = Autosort;
            // "Downloads: pdf docx > Study": words with * or ? are name masks, "nexus" = Nexus Mods archives, the rest are extensions
            const parse = t => {
              const m = /^\s*([^:>]+?)\s*:\s*(.+?)\s*>\s*([^>]+?)\s*$/.exec(t);
              if (!m) return null;
              const root = A.roots.find(r => r.base.toLowerCase() === m[1].toLowerCase());
              if (!root) return { err: "Folder must be one of: " + A.roots.map(r => r.base).join(", ") };
              const to = m[3].trim();
              if (to.startsWith("/") || to.split("/").some(x => x === ".." || x === "." || x === "")) return { err: "Subfolder must be a plain relative name" };
              const w = m[2].trim().split(/[\s,]+/).filter(x => x);
              const names = w.filter(x => /[*?]/.test(x)), nexus = w.indexOf("nexus") >= 0;
              const exts = w.filter(x => !/[*?]/.test(x) && x !== "nexus").map(x => x.replace(/^\./, "").toLowerCase());
              if (!names.length && !exts.length && !nexus) return { err: "Give at least one extension or mask" };
              return { root: root.base, to: to, names: names, exts: exts, nexus: nexus };
            };
            const addRule = t => { const r = parse(t); if (r && !r.err) A.addRule(r.root, r.to, r.names, r.exts, 0, 0, r.nexus) };
            const cards = [{ rows: [
              { t: "toggle", l: "Auto-sort", s: A.alive ? "Watching the folders, no polling" : "The sorting daemon is not running", get: () => A.enabled, set: () => A.setEnabled(!A.enabled) }
            ] }];
            cards.push({ h: "Folders", rows: A.roots.length ? A.roots.map((r, i) => ({ t: "toggle", l: r.base, s: r.path,
              get: () => !!(A.roots[i] && A.roots[i].on), set: () => A.setRoot(i, !(A.roots[i] && A.roots[i].on)) })) : [{ t: "info", l: "No folders", v: "" }] });
            for (const root of A.roots) {
              const idx = []; A.rules.forEach((r, i) => { if (r.root === root.base) idx.push(i) });
              cards.push({ h: root.base + ": rules, first match wins", rows: idx.length ? idx.map((gi, k) => ({ t: "act", l: A.ruleText(A.rules[gi]), s: "Moves to " + A.rules[gi].to + "/",
                b: [["Up", () => { if (k > 0) A.moveRule(gi, idx[k - 1] - gi) }], ["Down", () => { if (k < idx.length - 1) A.moveRule(gi, idx[k + 1] - gi) }], ["Delete", () => A.delRule(gi)]] }))
                : [{ t: "info", l: "No rules", v: "Files stay where they are" }] });
            }
            cards.push({ h: "New rule", rows: [
              { t: "field", l: "Add a rule", s: "Folder: extensions or masks > subfolder. Example: Downloads: pdf docx > Study", get: () => "",
                e: { placeholder: "Downloads: pdf docx > Study", validate: t => { if (!t.trim()) return ""; const r = parse(t); return !r ? "Use  Folder: pdf docx > Subfolder" : (r.err || "") }, set: addRule } }
            ] });
            cards.push({ h: "Recent moves", rows: A.recent.length ? A.recent.map(m => ({ t: "act", l: m.name,
              s: m.root + " > " + (m.kind === "dup" ? "duplicate kept in ~/.Backups/duplicates" : m.to_dir + "/") + (m.undone ? "  (undone)" : ""),
              b: m.undone ? [] : [["Undo", () => A.undo(m.id)]] })) : [{ t: "info", l: "No moves yet", v: "" }] });
            const ex = [{ t: "act", l: "Files already in the folders", s: "Preview first, nothing moves until you confirm",
              b: [["Preview", () => A.preview()]].concat(A.planN > 0 ? [["Move " + A.planN + (A.planN === 1 ? " file" : " files"), () => A.sortNow()]] : []) }];
            if (A.planN === 0) ex.push({ t: "info", l: "Nothing matches the rules", v: "" });
            for (const p of A.plan.slice(0, 12)) ex.push({ t: "info", l: p.name, v: p.root + " > " + p.to_dir });
            if (A.plan.length > 12) ex.push({ t: "info", l: "and " + (A.plan.length - 12) + " more", v: "" });
            if (A.info) ex.push({ t: "info", l: A.info, v: "" });
            cards.push({ h: "Sort existing files", rows: ex });
            const fl = [{ t: "act", l: "Files", s: "~/.config/lwts/autosort.toml, ~/.local/state/lwts/autosort.log", b: [["Open log", () => A.openLog()], ["Edit rules file", () => A.openConfig()]] }];
            if (A.error) fl.push({ t: "info", l: "Last error", v: A.error });
            cards.push({ rows: fl });
            return cards;
          } },
        screensaver: { title: "Screen Saver", desc: "Idle screen shown before the lock screen.",
          build: () => [
            { rows: [
              { t: "seg", l: "Style", opts: [["clock", "Dot Clock"], ["wallpaper", "Wallpaper"], ["black", "Black"]],
                get: () => Prefs.get("screensaver_style", "clock"),
                set: v => Prefs.set("screensaver_style", v) },
              { t: "pop", l: "Start after", opts: [[0, "Off"], [1, "1 min"], [2, "2 min"], [5, "5 min"], [10, "10 min"], [15, "15 min"], [30, "30 min"]],
                get: () => Number(Prefs.get("screensaver_after", 0)),
                set: v => Prefs.set("screensaver_after", Number(v)) },
              { t: "toggle", l: "Require password on wake", s: "Lock session when dismissed after idle",
                get: () => Prefs.get("screensaver_lock", false) === true,
                set: () => Prefs.set("screensaver_lock", Prefs.get("screensaver_lock", false) !== true) },
              { t: "act", l: "Preview", b: [["Preview…", () => { Lock.saverPreview = true; Lock.saverActive = true }]] }
            ] }
          ] },
        users: { title: "Users & Groups", desc: "Account, avatar, password and login options.",
          build: () => {
            const uname = Quickshell.env("USER") || "user";
            const gecos = win.userInfo.gecos || uname;
            const copyFace = p => {
              p = String(p || "").trim().replace(/^file:\/\//, "");
              if (!p) return;
              Quickshell.execDetached(["bash", "-c", "[ -f \"$1\" ] && cp \"$1\" \"$HOME/.face\"", "bash", p]);
              Qt.callLater(() => { userScan.running = true });
            };
            return [
              { h: "Current User", rows: [
                { t: "info", l: "Username", v: uname },
                { t: "info", l: "Full name", v: gecos },
                { t: "info", l: "Groups", v: win.userInfo.groups || "Checking…" },
                { t: "act", l: "Credentials", b: [
                  ["Change password…", () => Quickshell.execDetached(["alacritty", "-e", "passwd"])],
                  ["Edit profile…", () => Quickshell.execDetached(["alacritty", "-e", "sh", "-c", "chfn; echo; read -p 'Press Enter to close' x"])]
                ] }
              ] },
              { h: "Avatar (~/.face)", rows: [
                { t: "info", l: "Status", v: win.userInfo.face ? "Set (~/.face)" : "Not set" },
                { t: "field", l: "Image path", s: "Copies a PNG/JPG to ~/.face", get: () => "",
                  e: { placeholder: "/home/.../avatar.png", validate: t => !t.trim() || /\.(png|jpe?g|webp)$/i.test(t.trim()) ? "" : "PNG / JPG / WEBP path", set: copyFace } }
              ].concat(win.userInfo.face ? [{ t: "act", l: "Remove avatar", b: [["Remove", () => { Quickshell.execDetached(["rm", "-f", Quickshell.env("HOME") + "/.face"]); userScan.running = true }]] }] : []) },
              { h: "Login", rows: [
                { t: "info", l: "Autologin", v: win.userInfo.autologin || "Checking…" }
              ] }
            ];
          } },
        general: { title: "General", desc: "Manage your overall setup and preferences: updates, storage, language, startup and more.", cards: [
          { rows: [{ t: "link", icon: "info", l: "About", go: "about" }, { t: "link", icon: "arrow-clockwise", l: "Software Update", go: "update" },
                   { t: "link", icon: "hard-drives", l: "Storage", go: "storage" }] },
          { rows: [{ t: "link", icon: "clock", l: "Date & Time", go: "datetime" }, { t: "link", icon: "globe", l: "Language & Region", go: "language" }] },
          { rows: [{ t: "link", icon: "power", l: "Login Items & Extensions", go: "login" }, { t: "link", icon: "network", l: "Sharing", go: "sharing" },
                   { t: "link", icon: "clock-counter-clockwise", l: "Snapshots", go: "snapshots" }, { t: "link", icon: "arrow-counter-clockwise", l: "Transfer or Reset", go: "transfer" }] }] },
        about: { title: "About", parent: "general", src: "about",
          build: () => {
            const rows = win.eBlocks("about").reduce((a, b) => a.concat(b.rows.map(win.toMac)), []);
            const mons = System.monitors.map(m => {
              const r = m.transform % 2 === 1, w = r ? m.height : m.width, h = r ? m.width : m.height;
              const hz = (m.mode.match(/@([\d.]+)/) || [])[1];
              const nm = (Compositor.outputs[m.name] && Compositor.outputs[m.name].model) || m.name;
              return { t: "info", l: nm, v: w + " × " + h + (hz ? " · " + Math.round(Number(hz)) + " Hz" : "") };
            });
            return [{ hero: System.about.host || "host", rows }]
              .concat(mons.length ? [{ h: "Displays", rows: mons }] : []);
          } },
        update: { title: "Software Update", parent: "general", src: "system",
          build: () => win.eCards(win.eBlocks("system").filter(b => b.tab === "Updates" && b.h === "Packages"), "")
            .concat([{ h: "LWTS Shell", rows: [
              { t: "info", l: "Branch", v: win.lwtsGit.branch || "dev" },
              { t: "info", l: "Local commit", v: win.lwtsGit.last || "Checking…" },
              { t: "info", l: "Working tree", v: win.lwtsGit.dirty > 0 ? win.lwtsGit.dirty + " modified" : "Clean" },
              { t: "act", l: "GitHub (origin/dev)", s: win.lwtsGit.remote || "Not checked", b: [["Check GitHub", () => { lwtsRemoteCheck.running = true }]] }
            ] }]) },
        storage: { title: "Storage", parent: "general", src: "storage",
          num: () => { const d = (win.eng.disks || []).find(x => x.mountpoint === "/"); return d && d.fsused ? String(d.fsused).replace(/[^\d.,]/g, "") : "—" },
          unit: () => { const d = (win.eng.disks || []).find(x => x.mountpoint === "/"); return d && d.fsused ? String(d.fsused).replace(/[\d.,\s]/g, "").toUpperCase() : "" },
          numCap: () => { const d = (win.eng.disks || []).find(x => x.mountpoint === "/"); return d ? ("OF " + d.size + " · " + d.name).toUpperCase() : "" },
          build: () => {
            const bs = win.eBlocks("storage");
            const d = (win.eng.disks || []).find(x => x.mountpoint === "/");
            const pct = d ? Math.max(0, Math.min(1, win.eng.pctOf(d))) : 0;
            const space = bs.filter(b => b.tab === "Disks" && b.h === "Space").map(b => ({
              h: "Space", meter: pct > 0 ? [{ v: pct, a: 1 }, { v: Math.max(0, 1 - pct), a: 0.16 }] : true, rows: b.rows.map(win.toMac)
            }));
            const drives = win.eCards(bs.filter(b => b.tab === "Disks" && b.h === "Drives"));
            const care = win.eCards(bs.filter(b => b.tab === "Care"));
            const links = [{ rows: [
              { t: "link", icon: "hard-drives", l: "Mounts & Shares", v: String((win.eng.mounts || []).length), go: "storage/Mounts" },
              { t: "link", icon: "app-window", l: "Installed Apps", v: String((win.eng.appRows || []).length), go: "storage/Apps" },
              { t: "link", icon: "terminal", l: "Disks, TRIM, SMART & Format", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }
            ] }];
            return space.concat(drives, links, care);
          },
          subs: {
            "Mounts": () => win.eCards(win.eBlocks("storage").filter(b => b.tab === "Mounting")),
            "Apps": () => win.eCards(win.eBlocks("storage").filter(b => b.tab === "Apps"), "Installed apps · biggest first").map(c => Object.assign(c, { box: true }))
          } },
        datetime: { title: "Date & Time", parent: "general", src: "system",
          num: () => Qt.formatTime(dtClock.date, Prefs.get("clock_24h", true) === false ? "h:mm" : "HH:mm"),
          numCap: () => Qt.formatDate(dtClock.date, "dddd d MMMM yyyy").toUpperCase(),
          build: () => win.eCards(win.eBlocks("system").filter(b => b.tab === "Time & language" && b.h === "Date & time")) },
        language: { title: "Language & Region", parent: "general", src: "system",
          build: () => win.eCards(win.eBlocks("system").filter(b => b.tab === "Time & language" && b.h === "Language")) },
        login: { title: "Login Items & Extensions", parent: "general", src: "preferences",
          build: () => win.eCards(win.eBlocks("preferences").filter(b => b.tab === "Autostart"))
            .concat([{ rows: [{ t: "link", icon: "terminal", l: "Niri startup", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }] }]) },
        sharing: { title: "Sharing", parent: "general", src: "system",
          build: () => win.eCards(win.eBlocks("system").filter(b => b.tab === "Advanced" && b.h === "Network & remote access"))
            .concat([{ rows: [{ t: "link", icon: "terminal", l: "Services & DNS", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }] }]) },
        snapshots: { title: "Snapshots", parent: "general",
          build: () => [
            { h: "System Snapshots (Snapper)", rows: [
              { t: "info", l: "Boot menu sync", v: win.snapInfo.sync || "Checking…" },
              { t: "info", l: "Pacman hooks (snap-pac)", v: win.snapInfo.snappac || "Checking…" }
            ] },
            { h: "Recent root snapshots", rows: win.snapInfo.rows && win.snapInfo.rows.length
              ? win.snapInfo.rows.map(r => ({ t: "info", l: "#" + r[0] + " · " + (r[2] || "snapshot"), v: r[1] || "" }))
              : [{ t: "info", l: "Snapshot list", v: "Root-only (use Create or TUI)" }] },
            { rows: [
              { t: "act", l: "Create manual snapshot", s: "Opens terminal with sudo snapper", b: [["Create now", () => Quickshell.execDetached(["alacritty", "-e", "sh", "-c", "sudo snapper -c root create -d 'manual (LWTS Settings)'; echo; read -p 'Press Enter to close' x"])]] },
              { t: "link", icon: "terminal", l: "Rollback & delete snapshots", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }
            ] }
          ] },
        transfer: { title: "Transfer or Reset", parent: "general", src: "system",
          build: () => win.eCards(win.eBlocks("system").filter(b => b.tab === "Updates" && b.h === "Settings backup"))
            .concat([{ h: "Export & Reset", rows: [
              { t: "info", l: "Saved backups", v: win.backupInfo.count + " · " + win.backupInfo.latest },
              { t: "act", l: "Export settings", s: "Copies settings.toml to ~/Desktop", b: [["Export to Desktop", () => {
                Quickshell.execDetached(["bash", "-c", "f=\"$HOME/Desktop/lwts-settings-$(date +%Y%m%d-%H%M%S).toml\"; cp \"$HOME/.config/themes/settings.toml\" \"$f\" && notify-send -a LWTS 'Settings exported' \"$f\""]);
              }]] },
              { t: "act", l: "Reset LWTS settings", s: win.resetArmed ? "Click again to reset settings.toml (backup saved first)" : "Backs up current settings.toml before resetting to defaults",
                b: [[win.resetArmed ? "Really reset?" : "Reset to defaults", () => {
                  if (!win.resetArmed) { win.resetArmed = true; resetArmTimer.restart(); return }
                  win.resetArmed = false;
                  Quickshell.execDetached(["bash", "-c", "cp \"$HOME/.config/themes/settings.toml\" \"$HOME/.config/themes/settings.toml.backup-pre-reset-$(date +%Y%m%d-%H%M%S)\" && : > \"$HOME/.config/themes/settings.toml\" && qs -c lwts ipc call shell reload"]);
                }]] },
              { t: "link", icon: "terminal", l: "Restore in TUI", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }
            ] }]) },
        appearance: { title: "Appearance", src: "appearance",
          build: () => win.eCards(win.eBlocks("appearance").filter(b => b.tab === "Look")) },
        control: { title: "Control Center", src: "appearance",
          build: () => {
            const bars = win.eBlocks("appearance").filter(b => b.tab === "Bars" && b.h === "Launcher")
              .map(b => ({ h: "Bars", rows: b.rows.filter(r => r.label !== "Tray in launcher") }));
            return win.eCards(bars, "Launcher bars")
              .concat([{ rows: [
                { t: "link", icon: "sliders-horizontal", l: "Menu bar & Control Center items", v: String(Tiles.activeIds.length) + " IN CC", go: "control/Items" },
                { t: "link", icon: "squares-four", l: "Arrange tiles", v: String(Tiles.activeIds.length), go: "control/Arrange tiles" }
              ] }])
          },
          subs: {
            "Arrange tiles": () => [],
            "Items": () => {
              const barItems = [["hyprland/workspaces", "Strip map"], ["hyprland/window", "App title & menus"], ["hyprland/language", "Keyboard layout"],
                                ["sound", "Sound icon"], ["net", "Network status"], ["bt", "Bluetooth status"], ["battery", "Battery status"]];
              const ccTiles = [["dark", "Dark / Light"], ["night", "Night Shift"], ["game", "Lite mode"], ["dnd", "Do Not Disturb"],
                               ["caffeine", "Caffeine"], ["profile", "Power profile"], ["powertimer", "Power timer"], ["mic", "Microphone"]];
              return [
                { h: "Menu bar visibility", rows: barItems.map(it => ({
                  t: "toggle", l: it[1], get: () => Prefs.module(it[0]), set: () => { if (win.eng) win.eng.toggleIn("waybar_hidden", it[0], []) }
                })) },
                { h: "Control Center tiles", rows: ccTiles.filter(it => !!Tiles.all[it[0]]).map(it => ({
                  t: "toggle", l: it[1], get: () => Tiles.lookOf(it[0]) !== "off",
                  set: () => Tiles.setLook(it[0], Tiles.lookOf(it[0]) === "off" ? "text" : "off")
                })) }
              ];
            }
          } },
        spotlight: { title: "Spotlight", desc: "Spotlight finds apps, notes, clipboard items and settings.", src: "preferences",
          build: () => {
            const tray = win.eRow("appearance", "Tray in launcher");
            const tmr = win.eBlocks("preferences").filter(b => b.tab === "Modules" && b.h === "Timer");
            return [
              { h: "Position", rows: [
                { t: "pop", l: "Open Spotlight at", opts: [["screen", "Screen centre"], ["center", "Bar centre"], ["cursor", "Bar under cursor"], ["plate", "Floating at cursor"], ["left", "Bar left"], ["right", "Bar right"]],
                  get: () => Prefs.get("launcher_position", "center"), set: v => Prefs.set("launcher_position", v) }
              ] },
              { h: "Search categories", rows: [
                { t: "toggle", l: "Applications", get: () => Prefs.get("spot_apps", true) !== false, set: () => Prefs.set("spot_apps", Prefs.get("spot_apps", true) === false) },
                { t: "toggle", l: "Calculator", get: () => Prefs.get("spot_calc", true) !== false, set: () => Prefs.set("spot_calc", Prefs.get("spot_calc", true) === false) },
                { t: "toggle", l: "System actions", get: () => Prefs.get("spot_actions", true) !== false, set: () => Prefs.set("spot_actions", Prefs.get("spot_actions", true) === false) },
                { t: "toggle", l: "Notes", get: () => Prefs.get("spot_notes", true) !== false, set: () => Prefs.set("spot_notes", Prefs.get("spot_notes", true) === false) }
              ] }
            ]
              .concat(tray ? [{ rows: [win.toMac(tray)] }] : [])
              .concat([{ rows: [
                { t: "link", icon: "eye-slash", l: "Hidden apps", v: String((Prefs.get("apps_hidden", []) || []).length) + " HIDDEN", go: "spotlight/Hidden apps" },
                { t: "link", icon: "clipboard-text", l: "Clipboard history", v: "OPEN", act: () => { if (Modules.ctx.launcher) { Modules.ctx.launcher.open(); Modules.ctx.launcher.setBrowse("clip") } } },
                { t: "link", icon: "keyboard", l: "Keyboard shortcut", v: "SUPER + SPACE", go: "keyboard/Keyboard Shortcuts" }
              ] }])
              .concat(win.eCards(tmr).map(c => Object.assign(c, { rows: c.rows.map(r => Object.assign(r, { s: "" })) })))   // no key hints
          },
          subs: { "Hidden apps": () => [{ h: "Shown in Spotlight", box: true, rows: (win.eng.appRows || []).map(([id, name]) => ({
                    t: "toggle", l: name, get: () => !win.eng.appHidden(id), set: () => win.eng.toggleAppHidden(id) })) }] } },
        desktop: { title: "Desktop & Dock", src: "appearance",
          build: () => {
            const top = win.eBlocks("appearance").filter(b => b.tab === "Bars" && b.h !== "Launcher");
            const dw = win.eBlocks("preferences").find(b => b.tab === "Modules" && b.h === "Own widgets and shortcuts");
            const dwCnt = dw ? Math.max(0, dw.rows.length - 1) : 0;
            const brw = String(Prefs.get("default_browser", "")).replace(/\.desktop$/, "").toUpperCase();
            const hideVal = () => { const h = String(Prefs.get("dock_hide", "never") || "never"); return (h === "smart" || h === "always") ? h : "never" };
            const posVal = () => { const p = String(Prefs.get("dock_position", "bottom") || "bottom"); return (p === "left" || p === "right") ? p : "bottom" };
            const delayVal = () => { const n = Number(Prefs.get("dock_hide_delay", 450)); return isNaN(n) ? 450 : n };
            const sizeVal = () => { const n = Number(Prefs.get("dock_size", 38)); return isNaN(n) ? 38 : n };
            const magVal = () => { const n = Number(Prefs.get("dock_mag_scale", 1.38)); return isNaN(n) ? 1.38 : n };
            const dockCard = { h: "Dock", rows: [
              { t: "toggle", l: "Enable Dock", get: () => Prefs.get("dock_enabled", true) !== false, set: () => Prefs.set("dock_enabled", Prefs.get("dock_enabled", true) === false) },
              { t: "seg", l: "Position on screen", opts: [["bottom", "Bottom"], ["left", "Left"], ["right", "Right"]], get: posVal, set: v => Prefs.set("dock_position", v) },
              { t: "seg", l: "Automatically hide and show", s: "Smart hides when tiled windows occupy the workspace", opts: [["never", "Never"], ["smart", "Smart"], ["always", "Always"]], get: hideVal, set: v => Prefs.set("dock_hide", v) },
              { t: "ks", l: "Hide delay", s: "Used when auto-hide is Smart or Always", steps: win.eng.rng(0, 1500, 25), unit: "ms", get: delayVal, set: v => Prefs.set("dock_hide_delay", Math.round(v)) },
              { t: "seg", l: "Dock icons", s: "Apps' own colours (Mac) or the monochrome Nothing ink", opts: [["color", "Color"], ["mono", "Mono"]], get: () => String(Prefs.get("dock_icon_style", "color")), set: v => Prefs.set("dock_icon_style", v) },
              { t: "seg", l: "Show Dock on", opts: [["", "All"], ["primary", "Primary"]], get: () => String(Prefs.get("dock_monitor", "") || "") === "" ? "" : "primary", set: v => Prefs.set("dock_monitor", v) }
            ] };
            const dockLookCard = { h: "Dock size & items", rows: [
              { t: "ks", l: "Icon size", steps: win.eng.rng(28, 64, 1), unit: "px", get: sizeVal, set: v => Prefs.set("dock_size", Math.round(v)) },
              { t: "toggle", l: "Magnification", s: "Enlarge icons on hover", get: () => Prefs.get("dock_mag", true) !== false, set: () => Prefs.set("dock_mag", Prefs.get("dock_mag", true) === false) },
              { t: "ks", l: "Magnification scale", steps: win.eng.rng(1.1, 2, 0.01), unit: "×", format: v => Number(v).toFixed(2).replace(/0$/, "") + "×", get: magVal, set: v => Prefs.set("dock_mag_scale", Number(v.toFixed(2))) },
              { t: "toggle", l: "Show hover labels", get: () => Prefs.get("dock_labels", true) !== false, set: () => Prefs.set("dock_labels", Prefs.get("dock_labels", true) === false) },
              { t: "toggle", l: "Show running indicators", get: () => Prefs.get("dock_indicators", true) !== false, set: () => Prefs.set("dock_indicators", Prefs.get("dock_indicators", true) === false) },
              { t: "toggle", l: "Show Apps launcher", get: () => Prefs.get("dock_apps", true) !== false, set: () => Prefs.set("dock_apps", Prefs.get("dock_apps", true) === false) },
              { t: "toggle", l: "Show Trash in Dock", get: () => Prefs.get("dock_trash", true) !== false, set: () => Prefs.set("dock_trash", Prefs.get("dock_trash", true) === false) },
              { t: "act", l: "Pinned applications", b: [["Reset Defaults", () => Prefs.set("dock_pinned", "default")]] }
            ] };
            return [dockCard, dockLookCard]
              .concat(win.eCards(top))
              .concat([{ rows: [
                { t: "link", icon: "squares-four", l: "Desktop widgets", v: String(dwCnt), go: "desktop/Desktop widgets" },
                { t: "link", icon: "browsers", l: "Default apps", v: brw || "DEFAULT", go: "desktop/Default apps" }
              ] }])
          },
          subs: {
            "Desktop widgets": () => win.eCards(win.eBlocks("preferences").filter(b => b.tab === "Modules" && (b.h === "New shortcut" || b.h === "Own widgets and shortcuts"))),
            "Default apps": () => win.eCards(win.eBlocks("preferences").filter(b => b.tab === "Default apps"))
          } },
        displays: { title: "Displays", src: "appearance", displays: true,
          num: () => { const m = win.curMon(), mt = m && m.mode ? m.mode.match(/@([\d.]+)/) : null; return mt ? String(Math.round(Number(mt[1]))) : "" },
          unit: "HZ",
          numCap: () => { const m = win.curMon(); if (!m) return ""; const r = m.transform % 2 === 1; return m.name + " · " + (r ? m.height : m.width) + " × " + (r ? m.width : m.height) },
          build: () => {
            const bs = win.eBlocks("appearance").filter(b => b.tab === "Displays");
            const all = [].concat(...bs.map(b => b.rows)).filter(r => r.type !== "monmap" && r.label !== "Monitor");
            const by = lbls => all.filter(r => lbls.includes(r.label)).map(win.toMac);
            const main0 = by(["Resolution", "Scale", "Rotation", "Adaptive sync (VRR)"]);   // Primary monitor lives in Arrangement (user 2026-11-29)
            // Scale like KDE (user 2026-11-29): 50-300 % in 1 % steps (user: finer steps); applied 0.7 s after the last move, then Keep / Revert
            const cm = win.curMon(), scaleSteps = win.eng.rng(50, 300, 1);
            const main = main0.map(r => r.l !== "Scale" || !cm ? r : { t: "ks", l: "Scale", s: "50–300 %, applied when you stop · reverts in 12 s unless kept", steps: scaleSteps, unit: "%",
              get: () => win.scaleDraft && win.scaleDraft.name === cm.name ? win.scaleDraft.v : Math.round(cm.scale * 100),
              set: v => { win.scaleDraft = { name: cm.name, v: Math.round(v) }; scaleApply.restart() } });
            const m = win.curMon(), mk = m ? "dsp_" + m.name.replace(/-/g, "_") + "_" : "";
            const pct = v => (v > 0 ? "+" : "") + Math.round(v) + "%";
            // brightness: one master value for all screens (mon-brightness keeps the calibration ratio) + a trim of the selected one
            const bri = !Brightness.available ? [] : [{ rows: [
              { t: "ks", l: "Brightness", s: Brightness.ddc ? "All screens together, balanced" : "", steps: win.eng.rng(15, 100, 1), unit: "%",
                get: () => Math.round(Brightness.value * 100), set: v => Brightness.set(v / 100) } ]
              .concat(Brightness.ddc && m ? [{ t: "ks", l: m.name + " trim", s: "Adjusts this screen against the others", steps: win.eng.rng(-20, 20, 1), unit: "%", format: pct,
                get: () => Number(Prefs.get(mk + "bri_offset", 0)) || 0, set: v => { Prefs.set(mk + "bri_offset", Math.round(v)); Brightness.reapply() } }] : []) }];
            // niri options of the selected monitor (written to its output block by NiriConf)
            const nir = !m ? [] : [{ h: m.name, rows: [
              { t: "pop", l: "Hot corner", s: "Opens the overview", opts: [["", "Default"], ["off", "Off"], ["top-left", "Top left"], ["top-right", "Top right"], ["bottom-left", "Bottom left"], ["bottom-right", "Bottom right"]],
                get: () => String(Prefs.get(mk + "hotcorner", "") || ""), set: v => Prefs.set(mk + "hotcorner", v) },
              { t: "pop", l: "New window width", opts: [["0", "Default"], ["0.33333", "1/3"], ["0.5", "1/2"], ["0.66667", "2/3"], ["1", "Full"]],
                get: () => String(Number(Prefs.get(mk + "colwidth", 0)) || 0), set: v => Prefs.set(mk + "colwidth", Number(v)) } ] }];
            const col = by(["Colour depth"]);   // Colour space: niri cannot (removed, niri-fork.md); Mirror of -> "Use as" (modules/screens)
            const useAs = by(["Use as"]);
            const nt = Tiles.all["night"], nOn = !!(nt && nt.on());
            const pend = Look.displayPending ? [{ rows: [{ t: "act", l: "Keep display changes for " + Look.displayPending + "?",
              s: "Reverts automatically in 12 s", b: [["Keep", () => Look.keepDisplay()], ["Revert", () => Look.revertDisplay()]] }] }] : [];
            const colBri = col.concat(bri.length ? bri[0].rows : []);   // brightness + trim live in the colour card (user 2026-11-29)
            return pend
              .concat(main.length || useAs.length ? [{ rows: useAs.concat(main) }] : [])
              .concat(nir)
              .concat(colBri.length ? [{ rows: colBri }] : [])
              .concat([{ rows: [{ t: "link", icon: "moon", l: "Night Shift", v: nOn ? Prefs.get("nightlight_temp", 4000) + " K" : "OFF", led: nOn, go: "displays/Night Shift" }]
                .concat(System.monitors.length > 1 ? [{ t: "link", icon: "monitor", l: "Arrangement", v: System.monitors.length + " DISPLAYS", go: "displays/Arrangement" }] : []) }])
          },
          subs: {
            "Night Shift": () => win.eCards(win.eBlocks("appearance").filter(b => b.tab === "Night light")),
            "Arrangement": () => {
              return (Look.displayPending ? [{ rows: [{ t: "act", l: "Keep display arrangement?",
                s: "Reverts automatically in 12 s", b: [["Keep", () => Look.keepDisplay()], ["Revert", () => Look.revertDisplay()]] }] }] : [])
                .concat(win.hasDraft ? [{ rows: [{ t: "act", l: "Apply new arrangement?", s: "Nothing moves until you apply",
                  b: [["Apply", () => win.applyDraft()], ["Reset", () => { win.monDraft = ({}) }]] }] }] : [])
                ;
            }
          } },
        // Wallpaper (Mac pane): the picked monitor's wallpaper big, the tools line (monitor, Add…, Folder), the desktop drawer's picker itself
        // (Wallpapers | Themes reel, settings/components/WallpaperView.qml part "pick" = launcher/Picker.qml inWindow), then Tint / Dim / Dots
        wallpaper: { title: "Wallpaper", src: "appearance",
          build: () => [{ bare: true, rows: [{ t: "wallhero" }, { t: "walltools" }] },
                        { bare: true, rows: [{ t: "wallpick" }] },
                        { rows: [
                          { t: "seg", l: "Tint", opts: [["off", "Off"], ["soft", "Soft"], ["full", "Full"]], get: () => Prefs.get("recolor", "off"), set: v => Look.setRecolor(v) },
                          { t: "seg", l: "Dim", opts: [["off", "Off"], ["light", "Low"], ["strong", "High"]], get: () => Prefs.get("wall_dim", "off"), set: v => Look.setDim(v) },
                          { t: "seg", l: "Dots", opts: [["on", "On"], ["off", "Off"]], get: () => Prefs.get("wallpaper_dots", true) !== false ? "on" : "off",
                            set: v => { Prefs.set("wallpaper_dots", v === "on"); Qt.callLater(() => Look.setDim(Prefs.get("wall_dim", "off"))) } }
                        ].concat(Modules.enabled("livewall") ? [{ t: "link", icon: "film-strip", l: "Live wallpaper", go: "wallpaper/Live wallpaper" }] : [])
                          .concat([{ t: "link", icon: "sliders-horizontal", l: "Style", go: "wallpaper/Style" }]) }],
          // Style = the drawer's Style tab (launcher/PersonalRows.qml) in one column, without its Wallpaper rows (they are on the page)
          subs: { "Live wallpaper": () => win.eCards(win.eBlocks("appearance").filter(b => b.tab === "Live wallpaper")),
                  "Style": () => [{ bare: true, rows: [{ t: "wallstylehero" }] }, { bare: true, rows: [{ t: "wallstyle" }] }] } },
        power: { title: win.isLaptop ? "Battery" : "Energy", src: "power",
          build: () => {
            const bs = win.eBlocks("power").filter(b => b.tab === "Battery & buttons" && (b.h === "Power profile" || b.h === "Battery"));
            const caf = Tiles.all["caffeine"], pt = Tiles.all["powertimer"];
            return win.eCards(bs)
              .concat([{ rows: [
                { t: "link", icon: "power", l: "Options", v: "LID · POWER BUTTON", go: "power/Options" },
                { t: "link", icon: "coffee", l: "Caffeine", led: !!(caf && caf.on()), v: caf && caf.on() ? (caf.status() || "ON").toUpperCase() : "OFF", go: "power/Caffeine" },
                { t: "link", icon: "timer", l: "Power timer", led: !!(pt && pt.on()), v: (pt && pt.status ? pt.status() : "OFF").toUpperCase(), go: "power/Power timer" },
                { t: "link", icon: "feather", l: "Lite mode", led: Session.game, v: Session.game ? "ON" : "OFF", go: "power/Lite mode" }
              ] }])
          },
          subs: {
            "Options": () => win.eCards(win.eBlocks("power").filter(b => b.h === "Lid and power button")),
            "Caffeine": () => win.eCards(win.eBlocks("power").filter(b => b.tab === "Caffeine")),
            "Power timer": () => win.eCards(win.eBlocks("power").filter(b => b.tab === "Power timer")),
            "Lite mode": () => win.eCards(win.eBlocks("power").filter(b => b.tab === "Lite mode"))
          } },
        lock: { title: "Lock Screen", src: "appearance",
          build: () => win.eCards(win.eBlocks("power").filter(b => b.tab === "Sleep & lock"))
            .concat(win.eCards(win.eBlocks("appearance").filter(b => b.tab === "Lock screen"), "Lock screen"))
            .concat([{ rows: [{ t: "act", l: "Lock screen look", b: [["Preview…", () => Quickshell.execDetached(["qs", "-c", "lwts", "ipc", "call", "lockpreview", "toggle"])]] }] }]) },
        // parked (not in sidebar per D135)
        apps: { title: "Apps", src: "preferences",   // parked hub (alias apps -> desktop): every row is the real one from its home page
          build: () => win.eCards(win.eBlocks("preferences").filter(b => b.tab === "Default apps"))
            .concat([{ rows: [
              { t: "link", icon: "eye-slash", l: "Hidden from Spotlight", v: String((Prefs.get("apps_hidden", []) || []).length), go: "spotlight/Hidden apps" },
              { t: "link", icon: "power", l: "Autostart", v: String((win.eng.autostartApps || []).length), go: "login" },
              { t: "link", icon: "package", l: "Install & Remove", v: String((win.eng.appRows || []).length), go: "storage/Apps" }
            ] }]) },
        keyboard: { title: "Keyboard", src: "devices",
          build: () => win.eCards(win.eBlocks("devices").filter(b => b.tab === "Keyboard"))
            .concat([{ rows: [{ t: "link", icon: "keyboard", l: "Keyboard Shortcuts", v: (win.eng ? win.eng.binds.length : 0) + " BINDS", go: "keyboard/Keyboard Shortcuts" }] }]),
          subs: { "Keyboard Shortcuts": () => [{ rows: [{ t: "hkpane" }] }] } },   // Mac layout: overlays/MacShortcuts.qml
        mouse: { title: "Mouse", src: "devices",
          build: () => win.eCards(win.eBlocks("devices").filter(b => b.tab === "Mouse")) },
        trackpad: { title: "Trackpad", desc: "Touchpad and TrackPoint settings.", src: "devices",
          build: () => { const bs = win.eBlocks("devices").filter(b => b.tab === "Touchpad" || b.tab === "TrackPoint");
                         return bs.length ? win.eCards(bs) : [{ rows: [{ t: "info", l: "No touchpad or TrackPoint", v: "" }] }] } },
        controllers: { title: "Game Controllers", src: "devices",
          build: () => {
            const bs = win.eBlocks("devices").filter(b => b.tab === "Gamepad");
            return bs.length ? win.eCards(bs) : [{ rows: [{ t: "info", l: "No game controller connected", v: "" }] }];
          } },
        printers: { title: "Printers & Scanners", src: "devices",
          build: () => win.eCards(win.eBlocks("devices").filter(b => b.tab === "Printers")) },
        // Highlights "Roman clip that shi" (NVIDIA Instant Replay / Highlights analogue, user 2026-12-01). Restructured the same day
        // (user: "overloaded, unclear"): main = on + length + quality preset (NVIDIA app / Steam recording / OBS replay buffer pattern),
        // details behind 4 links. Rows write clip_* now; the engine (gpu-screen-recorder + lwts-highlights) reads them later (D145).
        // Presets (CBR, kbps at 60 fps, from ai/highlights-spec.md, estimates): low 1080p 6000, medium 1080p 12000, high native 30000, ultra native 45000
        clips: { title: "Roman clip that shi", desc: "Instant replay: the last moments of a game, saved by a key or by itself.",
          num: () => String(Prefs.get("clip_len", 30)), unit: () => "SEC",
          numCap: () => (Prefs.get("clip_on", false) ? "ON" : "OFF") + " · ALT+F10 SAVES A CLIP · ALT+SHIFT+F10 ON / OFF",
          build: () => {
            const P = (k, d) => () => Prefs.get(k, d), S = k => v => Prefs.set(k, v), T = (k, d) => () => Prefs.set(k, !(Prefs.get(k, d) === true));
            const tracks = ["clip_tr_mix", "clip_tr_game", "clip_tr_voice", "clip_tr_mic"].filter(k => Prefs.get(k, true) === true).length;
            const auto = Prefs.get("clip_auto", true) === true;
            const on = { low: "EVERY GOOD", normal: "GOOD ONES", strict: "ONLY THE BEST" }[Prefs.get("clip_picky", "normal")] || "";
            const lim = String(Prefs.get("clip_limit", "10"));
            return [
              { rows: [
                { t: "toggle", icon: "record", l: "Instant replay", s: "Keeps the last moments in memory, nothing is saved until a clip", get: () => Prefs.get("clip_on", false) === true, set: T("clip_on", false) },
                // user 2026-12-01: record always (Discord hangouts too); off = only while a game runs (lwts-game)
                { t: "toggle", l: "Always record", s: "Off: only while a game is running", get: () => Prefs.get("clip_desktop", true) === true, set: T("clip_desktop", true) },
                { t: "ks", l: "Length", steps: [15, 30, 45, 60, 90, 120], unit: "s", get: P("clip_len", 30), set: S("clip_len") },
                { t: "seg", l: "Quality", opts: [["light", "Light"], ["standard", "Standard"], ["max", "High"]], get: P("clip_quality", Clips.defQuality), set: S("clip_quality") }
              ] },
              { rows: [
                { t: "link", icon: "lightning", l: "Dota & games", v: !auto ? "OFF" : Clips.dotaGsi === "on" ? "DOTA 2 · " + on : "DOTA 2 NOT SET UP", go: "clips/Dota & games" },
                { t: "link", icon: "speaker-high", l: "Sound", v: tracks + (tracks === 1 ? " TRACK" : " TRACKS"), go: "clips/Sound" },
                { t: "link", icon: "folder", l: "Files & names", v: (lim === "0" ? "NO LIMIT" : lim + " GB") + (Prefs.get("clip_voice_names", false) === true ? " · VOICE NAMES" : ""), go: "clips/Files & names" },
                { t: "link", icon: "sliders-horizontal", l: "Picture", v: Clips.codec.toUpperCase() + " · " + (String(Prefs.get("clip_res", Clips.defRes)) === "auto" ? "BY QUALITY" : String(Prefs.get("clip_res", Clips.defRes)).toUpperCase()) + " · " + String(Prefs.get("clip_fps", Clips.defFps)) + " FPS", go: "clips/Picture" }
              ] }
            ]
          },
          subs: {
            "Dota & games": () => {
              const P = (k, d) => () => Prefs.get(k, d), S = k => v => Prefs.set(k, v), T = (k, d) => () => Prefs.set(k, !(Prefs.get(k, d) === true));
              const g = Clips.dotaGsi;
              return [{ rows: [
                { t: "toggle", icon: "lightning", l: "Clip by itself", s: "In games that report what happens: Dota 2", get: () => Prefs.get("clip_auto", true) === true, set: T("clip_auto", true) },
                { t: "pop", l: "How picky", s: "Strict = only the best moments", opts: [["low", "Every good moment"], ["normal", "Good ones"], ["strict", "Only the best"]], get: P("clip_picky", "normal"), set: S("clip_picky") },
                { t: "toggle", l: "Fights", s: "Multi-kills, teamfights, streaks, first blood", get: () => Prefs.get("clip_ev_fight", true) === true, set: T("clip_ev_fight", true) },
                { t: "toggle", l: "Survival", s: "Escapes at low HP, smoke ganks", get: () => Prefs.get("clip_ev_survive", true) === true, set: T("clip_ev_survive", true) },
                { t: "toggle", l: "Funny fails", s: "One-shots, shutdowns, died again - never plain deaths", get: () => Prefs.get("clip_ev_fails", true) === true, set: T("clip_ev_fails", true) },
                { t: "toggle", l: "Items & ultimate", s: "Aegis, buyback and kill, ultimate and kill", get: () => Prefs.get("clip_ev_items", true) === true, set: T("clip_ev_items", true) },
                { t: "toggle", l: "Match end", s: "Victory, comeback", get: () => Prefs.get("clip_ev_match", true) === true, set: T("clip_ev_match", true) },
                { t: "ks", l: "Keep after the moment", steps: [2, 4, 6, 8, 10], unit: "s", get: P("clip_tail", 4), set: S("clip_tail") },
              ] },
              // one row per supported game that is installed (user 2026-12-01: a list, not a tab per game); others = Alt+F10 only.
              // Dota 2 = Valve Game State Integration (user ok): cfg in Dota's cfg/gamestate_integration + -gamestateintegration via lwts-game
              { h: "Games", rows: [].concat(g === "nogame" ? [] : [
                { t: "toggle", icon: "game-controller", l: "Dota 2",
                  s: g === "on" ? "Game state feed · ready (restart Dota once after turning on)" : g === "partial" ? "Half set up: turn off and on again" : "Valve's own game state feed, no game files changed",
                  get: () => Clips.dotaGsi === "on", set: () => Clips.setDotaGsi(Clips.dotaGsi !== "on") }
              ]).concat(g === "nogame" ? [{ t: "info", l: "No supported game installed", v: "ALT+F10 WORKS EVERYWHERE" }] : []) }]
            },
            // 4 tracks in one file (user 2026-12-01): track 1 = the mix, the only one Discord / Telegram / browsers play
            "Sound": () => {
              const P = (k, d) => () => Prefs.get(k, d), S = k => v => Prefs.set(k, v), T = (k, d) => () => Prefs.set(k, !(Prefs.get(k, d) === true));
              const ins = Pipewire.nodes.values.filter(n => !n.isStream && n.audio && !n.isSink && !(n.name || "").includes(".monitor"));
              const mics = [["default", "System default"]].concat(ins.map(n => [n.name, n.name === "easyeffects_source" ? "EasyEffects · noise suppression" : Audio.label(n)]));
              return [
                { rows: [{ t: "pop", icon: "microphone", l: "Microphone", opts: mics, get: P("clip_mic", "default"), set: S("clip_mic") },
                         { t: "toggle", icon: "waveform", l: "Without EasyEffects", s: "Clips keep the clean sound, your EQ and effects stay out", get: () => Prefs.get("clip_clean", true) === true, set: T("clip_clean", true) }] },
                { h: "Tracks in a clip", rows: [
                  { t: "toggle", l: "1 · Everything", s: "Game, friends and you: what Discord and Telegram play", get: () => Prefs.get("clip_tr_mix", true) === true, set: T("clip_tr_mix", true) },
                  { t: "toggle", l: "2 · Game or desktop", s: "A known game alone, else everything except Discord, Spotify and the mic", get: () => Prefs.get("clip_tr_game", true) === true, set: T("clip_tr_game", true) },
                  { t: "toggle", l: "3 · Friends", s: "Only Discord, any client", get: () => Prefs.get("clip_tr_voice", true) === true, set: T("clip_tr_voice", true) },
                  { t: "toggle", l: "4 · You", s: "Only your mic", get: () => Prefs.get("clip_tr_mic", true) === true, set: T("clip_tr_mic", true) }
                ] }
              ]
            },
            // files, the popup and names (user 2026-12-01 regroup: Auto clips / Clips / Advanced -> Dota & games / Files & names / Picture)
            "Files & names": () => {
              const P = (k, d) => () => Prefs.get(k, d), S = k => v => Prefs.set(k, v), T = (k, d) => () => Prefs.set(k, !(Prefs.get(k, d) === true));
              return [{ rows: [
                { t: "link", icon: "folder", l: "Open the folder", v: "~/VIDEOS/HIGHLIGHTS", act: () => Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/Videos/Highlights" && xdg-open "$HOME/Videos/Highlights"']) },
                { t: "pop", l: "Space for clips", s: "Oldest clips go first", opts: [["5", "5 GB"], ["10", "10 GB"], ["25", "25 GB"], ["0", "No limit"]], get: P("clip_limit", "10"), set: S("clip_limit") },
                // not a notification: a small plate, never in the clip (game screen = hidden from the recording by a planned niri-lwts rule)
                { t: "pop", l: "Popup when saved", opts: [["game", "Game screen"], ["second", "Second monitor"], ["off", "Off"]], get: P("clip_popup", "game"), set: S("clip_popup") },
                // experimental (user 2026-12-01): after the game whisper.cpp hears the Microphone track at the moment; the phrase, any language,
                // transliterated to Latin, becomes the name; silence = the English template name stays
                { t: "toggle", l: "Name by your voice", s: "After the game, what you said on track 4 becomes the name", get: () => Prefs.get("clip_voice_names", false) === true, set: T("clip_voice_names", false) }
              ] }]
            },
            "Picture": () => {
              const P = (k, d) => () => Prefs.get(k, d), S = k => v => Prefs.set(k, v);
              const mons = Object.values(Compositor.outputs).sort((a, b) => (a.logical ? a.logical.x : 0) - (b.logical ? b.logical.x : 0))
                .map(o => [o.name, o.name + " · " + (o.model || o.make || "") + (o.logical ? " · " + o.logical.width + "x" + o.logical.height : "")]);
              return [{ rows: [
                { t: "pop", l: "Monitor", s: "Auto: the screen the game is on, else the biggest one", opts: [["auto", "Auto · game's screen"]].concat(mons), get: P("clip_monitor", "auto"), set: S("clip_monitor") },
                // codecs come from `gpu-screen-recorder --info` (Clips.codecs): only what this GPU really encodes is offered
                { t: "pop", l: "Codec", s: Clips.codecs.indexOf("hevc") < 0 && Clips.codecs.indexOf("av1") < 0 ? "Only H.264 on this GPU. It opens everywhere" : "H.264 opens everywhere. HEVC / AV1: smaller files, some apps cannot play them" + (Clips.gpuVendor === "amd" ? " (HEVC on AMD can show black bars)" : ""),
                  opts: Clips.codecs.map(c => [c, ({ h264: "H.264 · best for sharing", hevc: "HEVC · smaller files", av1: "AV1 · smallest files" })[c]]), get: () => Clips.codec, set: S("clip_codec") },
                { t: "pop", l: "Resolution", s: "Quality picks it, this overrides", opts: [["auto", "By quality"], ["native", "Native"], ["2160", "2160p (4K)"], ["1440", "1440p"], ["1080", "1080p"], ["720", "720p"]], get: P("clip_res", Clips.defRes), set: S("clip_res") },
                { t: "pop", l: "Frame rate", opts: [["30", "30 fps"], ["60", "60 fps"], ["120", "120 fps"], ["144", "144 fps"]], get: P("clip_fps", Clips.defFps), set: S("clip_fps") }
              ] }]
            }
          } },
        games: { title: "Games", src: "gaming",
          num: () => win.eng.gpu && win.eng.gpu.temp != null ? String(win.eng.gpu.temp) : "—", unit: "°C",
          numCap: () => { const g = win.eng.gpu || {}; return "GPU" + (g.power != null ? " · " + g.power + " W" : "") + (g.freq != null ? " · " + g.freq + " MHZ" : "") + (g.fan != null ? " · " + g.fan + " RPM" : "") },
          build: () => {
            const gpu = win.eBlocks("gaming").filter(b => b.tab === "GPU" && b.h === "Sensors (live)");
            return win.eCards(gpu, "Live GPU sensors")
              .concat([{ rows: [
                { t: "link", icon: "feather", l: "Lite mode", led: Session.game, v: Session.game ? "ON" : "OFF", go: "games/Lite mode" },
                { t: "link", icon: "gauge", l: "Overlay", v: String(Prefs.get("mango_preset", "full")).toUpperCase(), go: "games/Overlay" },
                { t: "link", icon: "terminal", l: "Launch options", v: Prefs.get("game_auto", false) ? "AUTO LITE" : "MANUAL", go: "games/Launch options" },
                { t: "link", icon: "terminal", l: "Tuning & GPU", v: "TUI", act: () => Quickshell.execDetached(["alacritty", "-e", "tsettings"]) }
              ] }])
          },
          subs: {
            "Lite mode": () => win.eCards(win.eBlocks("power").filter(b => b.tab === "Lite mode")),
            // Overlay (MangoHud) did not fit one page: the main knobs here, metrics / presets / keys one level deeper
            "Overlay": () => {
              const bs = win.eBlocks("gaming").filter(b => b.tab === "Overlay"), ov = bs.find(b => b.h === "Overlay"), pre = bs.find(b => b.h === "My presets");
              const main = ov ? ov.rows.filter(r => r.label === "Position" || r.label === "Quick pick") : [];
              const nMet = [].concat(...win.eRange(bs, "Overlay", "My presets").slice(1).map(b => b.rows)).filter(r => r.type === "choice" && win.eng.isSwitch(r) && win.eng.switchOn(r)).length;
              const nPre = pre ? pre.rows.filter(r => r.type === "action").length : 0;
              return [{ rows: main.map(win.toMac) },
                      { rows: [{ t: "link", icon: "list-checks", l: "Metrics", v: nMet ? nMet + " SHOWN" : "", go: "games/Overlay metrics" },
                               { t: "link", icon: "bookmarks", l: "My presets", v: nPre ? String(nPre) : "NONE", go: "games/Overlay presets" },
                               { t: "link", icon: "keyboard", l: "Keys in a game", go: "games/Overlay keys" }] }]
                .concat(win.eCards(bs.filter(b => b.h === "FPS limit" || b.h === "Style")));
            },
            "Overlay metrics": () => [{ h: "Shown in the overlay", box: true, rows: win.eFlat(win.eRange(win.eBlocks("gaming").filter(b => b.tab === "Overlay"), "Overlay", "My presets").slice(1)) }],
            "Overlay presets": () => win.eCards(win.eBlocks("gaming").filter(b => b.tab === "Overlay" && b.h === "My presets"), ""),
            "Overlay keys": () => win.eCards(win.eBlocks("gaming").filter(b => b.tab === "Overlay" && b.h === "Keys in a game"), ""),
            // Launch options: the switch here, the variable lists one level deeper
            "Launch options": () => {
              const bs = win.eBlocks("gaming").filter(b => b.tab === "Launch options");
              const nAll = [].concat(...win.eRange(bs, "All games", "One game").map(b => b.rows)).filter(r => r.type === "action" || (r.type === "choice" && win.eng.isSwitch(r) && win.eng.switchOn(r))).length;
              return win.eCards(bs.filter(b => b.h === "When a game starts"), "")
                .concat([{ rows: [{ t: "link", icon: "globe", l: "All games", v: nAll ? nAll + " VARIABLES" : "", go: "games/All games" },
                                  { t: "link", icon: "game-controller", l: "One game", go: "games/One game" },
                                  { t: "act", l: "Steam launch options", s: "lwts-game %command%", b: [["Copy", () => Quickshell.execDetached(["bash", "-c", "printf %s 'lwts-game %command%' | wl-copy"])]] }] }])
            },
            "All games": () => [{ box: true, rows: win.eFlat(win.eRange(win.eBlocks("gaming").filter(b => b.tab === "Launch options"), "All games", "One game"), true) }],
            "One game": () => { const bs = win.eRange(win.eBlocks("gaming").filter(b => b.tab === "Launch options"), "One game", "");
                                return [{ rows: bs.length ? bs[0].rows.slice(0, 1).map(win.toMac) : [] }].concat(bs.length && (bs[0].rows.length > 1 || bs.length > 1) ? [{ box: true, rows: win.eFlat([{ h: "", rows: bs[0].rows.slice(1) }].concat(bs.slice(1))) }] : []) }
          } }
      })

      ShortcutInhibitor { window: win; enabled: (!!win.eng && win.eng.capturing !== "") || win.kbCap !== "" }
      // layout switch recording: the largest set of keys held at once is the combo, applied when all are released
      property string kbCap: ""      // "" | "kbswitch" | "kbcaps": which row is recording
      property var kbHeld: []
      property var kbMax: []
      property string kbMsg: ""
      property string kbMsgRow: ""
      // shortcut recording state (keys of eng.capturing)
      property var hkHeld: []
      property var hkMods: []
      property string hkKey: ""
      function hkCombo(partial) { const o = ["Mod", "Ctrl", "Alt", "Shift"].filter(x => hkMods.indexOf(x) >= 0); return o.concat(hkKey ? [hkKey] : partial && o.length ? ["…"] : []).join("+") }
      function hkReset() { hkHeld = []; hkMods = []; hkKey = ""; if (eng) eng.capPreview = "" }
      function kbCapStart(t) { kbCap = t; kbHeld = []; kbMax = []; kbMsg = ""; kbCapTimer.restart(); capItem.forceActiveFocus() }
      function kbCapEnd() { kbCap = ""; kbHeld = []; kbCapTimer.stop() }
      function kbCapDone(keys) {   // the recorded combo -> the option of the row being recorded
        const e = eng, t = kbCap; kbMsgRow = t; kbMsg = "";
        if (t === "kbcaps") {
          const o = e.kbCapsFrom(keys);
          if (o === null) kbMsg = "Caps Lock can be Esc, Shift+Esc, Super, Ctrl, Backspace, Enter, Menu, Num Lock";
          else if (o !== "" && e.kbSwUsesCaps()) kbMsg = "Caps Lock switches layouts: change Switch layout first";
          else e.setKb("kb_caps", o);
        } else {
          const name = e.kbSwName(keys), opt = name ? e.kbSwMap[name] : "";
          if (!opt) kbMsg = "Not possible in xkb: use Alt, Ctrl, Shift, Super, Caps Lock, Space, Menu";
          else {
            if (e.kbSwUsesCaps(opt) && Prefs.get("kb_caps", "") !== "") { Prefs.set("kb_caps", ""); kbMsg = "Caps Lock is back to normal: it switches layouts now" }
            else if (name === "Win+Space" && e.binds.some(b => /^Mod\+Space$/i.test(b.keys))) kbMsg = "Super+Space is also a shortcut (Spotlight)";
            e.setKb("kb_switch", opt);
          }
        }
        kbCapEnd();
      }
      Timer { id: kbCapTimer; interval: 8000; onTriggered: win.kbCapEnd() }
      Item {
        id: capItem
        focus: (!!win.eng && win.eng.capturing !== "") || win.kbCap !== ""
        Keys.onReleased: e => {
          if (!win.kbCap && win.eng && win.eng.capturing !== "" && !e.isAutoRepeat) {   // shortcut recording: applied once every key is up
            e.accepted = true;
            win.hkHeld = win.hkHeld.filter(c => c !== e.nativeScanCode - 8);
            if (win.hkHeld.length || !win.hkKey) return;
            const old = win.eng.capturing, k = win.hkCombo();
            win.hkReset(); win.eng.endCapture(); win.eng.setRebind(old, k);
            return;
          }
          if (!win.kbCap || e.isAutoRepeat) return;
          e.accepted = true;
          win.kbHeld = win.kbHeld.filter(c => c !== e.nativeScanCode - 8);
          if (win.kbHeld.length || !win.kbMax.length) return;
          win.kbCapDone(win.kbMax);
        }
        Keys.onPressed: e => {
          if (win.kbCap) {
            e.accepted = true;
            if (e.isAutoRepeat) return;
            const c = e.nativeScanCode - 8;
            if (win.kbHeld.indexOf(c) < 0) win.kbHeld = win.kbHeld.concat([c]);
            if (win.kbHeld.length > win.kbMax.length) win.kbMax = win.kbHeld.slice();
            kbCapTimer.restart();
            return;
          }
          if (!win.eng || win.eng.capturing === "") return;
          e.accepted = true;
          if (e.key === Qt.Key_Escape) { win.hkReset(); win.eng.endCapture(); return }
          if (e.isAutoRepeat) return;
          // modifiers add up while held, the last ordinary key is the key; live preview in eng.capPreview, applied on release
          const c = e.nativeScanCode - 8;
          if (win.hkHeld.indexOf(c) < 0) win.hkHeld = win.hkHeld.concat([c]);
          const m = ({ 125: "Mod", 126: "Mod", 29: "Ctrl", 97: "Ctrl", 56: "Alt", 100: "Alt", 42: "Shift", 54: "Shift" })[c];
          const add = m ? [m] : [];
          if (e.modifiers & Qt.MetaModifier) add.push("Mod");
          if (e.modifiers & Qt.ControlModifier) add.push("Ctrl");
          if (e.modifiers & Qt.AltModifier) add.push("Alt");
          if (e.modifiers & Qt.ShiftModifier) add.push("Shift");
          win.hkMods = win.hkMods.concat(add.filter(x => win.hkMods.indexOf(x) < 0));
          if (!m) { const k = win.eng.keyName(e); if (k) win.hkKey = k.split("+").pop() }
          win.eng.capPreview = win.hkCombo(true);
          win.eng.startCaptureTimer();
        }
      }
      Shortcut { sequence: "Esc"; enabled: win.kbCap !== "kbcaps"; onActivated: if (win.kbCap) win.kbCapEnd(); else if (win.eng && win.eng.capturing !== "") win.eng.endCapture(); else win.back() }   // Esc = back, never closes (user 2026-11-29): the × button or Ctrl+W
      Shortcut { sequence: "Ctrl+W"; onActivated: root.shown = false }
      Shortcut { sequence: "Backspace"; enabled: (!win.eng || win.eng.capturing === "") && !win.kbCap; onActivated: win.back() }
      Shortcut { sequence: "Alt+Left"; enabled: (!win.eng || win.eng.capturing === "") && !win.kbCap; onActivated: win.back() }   // browser keys = the side buttons
      Shortcut { sequence: "Alt+Right"; enabled: (!win.eng || win.eng.capturing === "") && !win.kbCap; onActivated: win.fwd() }

      UiDotBackdrop { anchors.leftMargin: Theme.wSidebar + Theme.padSidebar * 2 + Theme.borderW }   // dots on the page only; the sidebar is a flat, darker pane

      RowLayout {
        anchors.fill: parent
        spacing: 0

        // ================= sidebar
        Item {
          Layout.preferredWidth: Theme.wSidebar + Theme.padSidebar * 2; Layout.fillHeight: true
          Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.mantle.r, Theme.mantle.g, Theme.mantle.b, Theme.opWindow) }
          Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.crust.r, Theme.crust.g, Theme.crust.b, Math.min(1, Theme.opWindow * 0.75)) }
          ColumnLayout {
            anchors { fill: parent; margins: Theme.padSidebar }
            spacing: Theme.sp8
            UiField {   // search (spec: filter field with a "/" key hint)
              id: searchBox
              Layout.fillWidth: true
              icon: "magnifying-glass"; placeholder: "Search"; hint: "/"
              input.onTextChanged: win.filter = input.text.toLowerCase()
              input.Keys.onPressed: e => {
                if (e.key !== Qt.Key_Return && e.key !== Qt.Key_Enter && e.key !== Qt.Key_Down && e.key !== Qt.Key_Escape) return;
                e.accepted = true;
                if (e.key === Qt.Key_Escape) { searchBox.text = ""; pageFl.forceActiveFocus(); return }
                const hit = [].concat(...win.groups).find(x => x[2].toLowerCase().includes(win.filter));
                if (hit) win.go(hit[0]); win.kRow = -1; pageFl.forceActiveFocus();
              }
            }
            Flickable {
              Layout.fillWidth: true; Layout.fillHeight: true
              contentHeight: navCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
              Column {
                id: navCol
                width: parent.width; spacing: 0
                Rectangle {   // User card (avatar, name, machine -> Users & Groups)
                  id: userCard
                  readonly property bool on: win.side === "users"
                  visible: !win.filter || "users & groups".includes(win.filter) || (Quickshell.env("USER") || "").toLowerCase().includes(win.filter)
                  width: navCol.width; height: visible ? Theme.hMd + Theme.sp12 : 0; radius: Theme.radiusInner
                  color: userMa.pressed || on ? Theme.surface1 : userMa.containsMouse ? Theme.surface0 : "transparent"
                  Rectangle {
                    id: uAv; width: Theme.hMd; height: width; radius: Theme.radiusInner; color: Theme.surface2; clip: true
                    anchors { left: parent.left; leftMargin: Theme.sp10; verticalCenter: parent.verticalCenter }
                    Image { visible: !!win.userInfo.face; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: win.userInfo.face ? "file://" + Quickshell.env("HOME") + "/.face?r=" + win.faceRev : "" }
                    Icon { visible: !win.userInfo.face; anchors.centerIn: parent; name: "user"; fill: userCard.on; color: Theme.subtext1; font.pixelSize: Theme.iconMd }
                  }
                  Column {
                    anchors { left: uAv.right; leftMargin: Theme.sp8; right: parent.right; rightMargin: Theme.sp10; verticalCenter: parent.verticalCenter }
                    spacing: Theme.sp2
                    Text { width: parent.width; elide: Text.ElideRight; text: win.userInfo.gecos || Quickshell.env("USER") || "User"; color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody }
                    UiCaption { width: parent.width; elide: Text.ElideRight; text: System.about.host || "Local" }
                  }
                  MouseArea { id: userMa; anchors.fill: parent; hoverEnabled: true; onClicked: win.go("users") }
                }
                Item { width: navCol.width; height: Theme.gapNavGroup; visible: !win.filter
                       UiDotLine { width: parent.width; anchors.verticalCenter: parent.verticalCenter } }
                Repeater {
                  model: win.groups
                  Column {
                    id: grp
                    required property var modelData
                    required property int index
                    readonly property var items: modelData.filter(s => !win.filter || s[2].toLowerCase().includes(win.filter))
                    width: navCol.width; visible: items.length > 0
                    Item { width: parent.width; height: Theme.gapNavGroup; visible: grp.index > 0 && !win.filter
                           UiDotLine { width: parent.width; anchors.verticalCenter: parent.verticalCenter } }
                    Repeater {
                      model: grp.items
                      UiNavItem {
                        id: nav
                        required property var modelData
                        width: navCol.width
                        label: modelData[2]; glyph: modelData[1]
                        on: win.side === modelData[0]
                        focusedChip: on && pageFl.activeFocus && win.kRow < 0
                        onClicked: win.go(modelData[0])
                      }
                    }
                  }
                }
              }
            }
          }
        }
        Rectangle { Layout.fillHeight: true; implicitWidth: Theme.borderW; color: Theme.overlay0 }

        // ================= page
        ColumnLayout {
          Layout.fillWidth: true; Layout.fillHeight: true
          spacing: 0
          Item {   // toolbar: ‹ ›  Title
            Layout.fillWidth: true; implicitHeight: Theme.hMd + Theme.sp12
            // the QML header is the window's title bar: drag it to move, double-click to maximize
            DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
            TapHandler { acceptedButtons: Qt.LeftButton; gesturePolicy: TapHandler.ReleaseWithinBounds; onDoubleTapped: win.maximized = !win.maximized }
            Row {
              anchors { left: parent.left; leftMargin: Theme.sp12; verticalCenter: parent.verticalCenter }
              spacing: Theme.sp2
              Repeater {
                model: [["caret-left", win.canBack, () => win.back()], ["caret-right", win.at < win.hist.length - 1, () => win.fwd()]]
                UiIconButton {
                  required property var modelData
                  anchors.verticalCenter: parent.verticalCenter
                  flat: true; icon: modelData[0]; enabled: modelData[1]; onClicked: modelData[2]()
                }
              }
              UiCaption {
                text: "Settings \u00b7 " + win.pageOf(win.cur).title; leftPadding: Theme.sp10
                anchors.verticalCenter: parent.verticalCenter
              }
            }
            Row {   // minimize / maximize, left of the close button (window buttons on the RIGHT, spec 5)
              anchors { right: parent.right; rightMargin: Theme.gapScreen - Theme.sp4 + Theme.hMd + Theme.sp2; verticalCenter: parent.verticalCenter }
              spacing: Theme.sp2
              Repeater {
                model: [["minus", () => win.minimized = true], [win.maximized ? "arrows-in-simple" : "arrows-out-simple", () => win.maximized = !win.maximized]]
                UiIconButton { required property var modelData; flat: true; icon: modelData[0]; onClicked: modelData[1]() }
              }
            }
            UiIconButton {   // close (Esc does not close Settings): top-right corner of the page
              anchors { right: parent.right; rightMargin: Theme.gapScreen - Theme.sp4; verticalCenter: parent.verticalCenter }
              flat: true; icon: "x"; onClicked: root.shown = false
            }
          }
          Flickable {
            id: pageFl
            Layout.fillWidth: true; Layout.fillHeight: true
            focus: true
            Connections { target: root; function onShownChanged() { if (root.shown) pageFl.forceActiveFocus() } }
            Keys.onPressed: e => { if (pageFl.pageKey(e.key, e.modifiers, e.text)) e.accepted = true }
            Connections { target: root; function onTestKey(k) { pageFl.forceActiveFocus(); pageFl.pageKey(k, 0, "") } }
            function pageKey(k, mods, text) {   // true = handled
              const n = pageCol.kList.length, shift = mods & Qt.ShiftModifier;
              const up = k === Qt.Key_Up || k === Qt.Key_Backtab || (k === Qt.Key_Tab && shift), down = k === Qt.Key_Down || (k === Qt.Key_Tab && !shift);
              if (win.kRow < 0) {   // sidebar
                const side = [].concat(...win.groups).map(x => x[0]), i = side.indexOf(win.side);
                if (up || down) { const j = Math.max(0, Math.min(side.length - 1, i + (up ? -1 : 1))); if (k === Qt.Key_Tab && n) win.kRow = 0; else if (side[j]) win.go(side[j]) }
                else if ((k === Qt.Key_Right || k === Qt.Key_Return || k === Qt.Key_Enter) && n) win.kRow = 0;
                else return false;
                return true;
              }
              if (up) { win.kRow = win.kRow - 1; return true }   // above the first row = the sidebar
              if (down) { win.kRow = Math.min(n - 1, win.kRow + 1); return true }
              if (win.kItem && win.kItem.kFoc && win.kItem.kKey(k)) return true;
              if (k === Qt.Key_Left) { win.kRow = -1; return true }
              if (text && text.length === 1 && text.trim() !== "" && text.charCodeAt(0) >= 32 && !(mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && pageCol.cards.some(c => c.box)) { win.boxType = text; return true }
              return false;
            }
            contentHeight: pageCol.implicitHeight + 14; clip: true; boundsBehavior: Flickable.StopAtBounds
            onContentHeightChanged: if (win.soundDrawer === "") win.soundClosedH = contentHeight
            Binding { target: root; property: "kInfo"; value: win.cur + " row " + win.kRow + "/" + pageCol.kList.length + " " + (win.kItem && win.kItem.kFoc ? (win.kItem.r.l || win.kItem.r.t) : win.kRow < 0 ? "SIDEBAR " + win.side : "?") + " btn " + win.kBtn }
            Binding { target: root; property: "fit"; value: win.cur + " " + Math.round(pageFl.contentHeight) + "/" + Math.round(pageFl.height) }
            Connections { target: win; function onMonDraftChanged() { pageCol.editingFields = 0; pageCol.cards = pageCol._liveCards } }   // Apply card + X / Y follow the map at once
            Connections { target: win; function onCurChanged() { pageFl.contentY = 0; pageCol.editingFields = 0; pageCol.cards = pageCol._liveCards; pageIn.restart() } }
            // page transition: fade + a short slide (deeper from the right, back from the left, sidebar = a small rise); whole px, no overshoot
            ParallelAnimation {
              id: pageIn
              NumberAnimation { target: pageCol; property: "opacity"; from: 0; to: 1; duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve }
              NumberAnimation { target: pageShift; property: "x"; from: win.navDir * 28; to: 0; duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve }
              NumberAnimation { target: pageShift; property: "y"; from: win.navDir === 0 ? 10 : 0; to: 0; duration: Motion.normal; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve }
            }
            ColumnLayout {
              id: pageCol
              readonly property var pg: win.pageOf(win.cur)
              // wired page: cards from the engine (frozen while an InputField is active so scans never drop typed text, D136)
              property int editingFields: 0
              property var cards: []
              readonly property var _liveCards: pg.build ? (win.eng ? pg.build() : [{ rows: [{ t: "info", l: "Loading…", v: "" }] }]) : pg.cards
              // swap the cards only when what is drawn changed (labels, options, info values): live values come through each row's get(),
              // so a slider step no longer rebuilds the page (it cost ~35 ms per rebuild, 4 per step, and killed the slider mid-drag)
              property string sig: ""
              function swapCards() {
                if (editingFields !== 0) return;
                let s; try { s = win.cur + JSON.stringify(_liveCards) } catch (e) { s = "" }
                if (s !== "" && s === sig) return;
                sig = s; cards = _liveCards
              }
              on_LiveCardsChanged: Qt.callLater(swapCards)
              onEditingFieldsChanged: Qt.callLater(swapCards)
              Component.onCompleted: swapCards()
              readonly property var heroRow: pg.hero && win.eng ? pg.hero() : null
              // the key cursor's stops: every row that does something, in page order ({ ci: card, ri: row index in the card's shown rows })
              readonly property var kList: {
                const out = [];
                cards.forEach((c, ci) => (c.box && win.boxQ ? c.rows.filter(r => String(r.l || "").toLowerCase().includes(win.boxQ)) : c.rows || [])
                  .forEach((r, ri) => { if (win.kActable(r)) out.push({ ci, ri }) }));
                return out;
              }
              x: Theme.gapScreen; width: pageFl.width - Theme.gapScreen * 2
              spacing: Theme.gapSection
              transform: Translate { id: pageShift }

              // page header (spec scene): title (Handjet 26) + one line of what the page is for on the left, the ONE hero numeral
              // (Handjet 56, volume % ...) with its unit on the right, caption under it; the page's master switch sits right when there is no numeral
              Item {
                id: pageHead
                Layout.fillWidth: true
                implicitHeight: Math.max(heroCol.implicitHeight, !!pageCol.pg.num ? Theme.tHero + Theme.sp24 : 0, heroTg.visible ? heroTg.height : 0) + Theme.sp12
                Column {
                  id: heroCol; spacing: Theme.gapRowText
                  anchors { left: parent.left; right: numRow.visible ? numRow.left : heroTg.visible ? heroTg.left : parent.right; rightMargin: Theme.sp12; verticalCenter: parent.verticalCenter }
                  UiTitle { text: pageCol.pg.title || "" }
                  Text { visible: !!pageCol.pg.desc; width: parent.width; text: pageCol.pg.desc || ""; wrapMode: Text.Wrap; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout; lineHeight: 1.15 }
                }
                Column {
                  id: numRow
                  visible: !!pageCol.pg.num
                  anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                  spacing: Theme.sp8
                  Row {
                    anchors.right: parent.right
                    spacing: Theme.sp4
                    UiNum { id: heroNum; visible: !pageCol.pg.displays; text: visible ? win.fv(pageCol.pg.num) : ""; size: Theme.tHero }
                    // Displays: the refresh rate rolls when another monitor is picked (a value that changes on a pick, not constantly)
                    UiRollNum { id: heroRoll; visible: !!pageCol.pg.displays; text: visible ? win.fv(pageCol.pg.num) : ""; size: Theme.tHero }
                    UiCaption { text: win.fv(pageCol.pg.unit); color: Theme.text; font.pixelSize: Theme.tCallout; anchors.baseline: (heroRoll.visible ? heroRoll : heroNum).baseline }
                  }
                  UiCaption { anchors.right: parent.right; text: win.fv(pageCol.pg.numCap) }
                }
                UiToggle {
                  id: heroTg; visible: !numRow.visible && (!!pageCol.pg.heroToggle || !!pageCol.heroRow)
                  anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                  on: pageCol.heroRow ? win.eng.switchOn(pageCol.heroRow) : win.val(win.cur + ".hero", true)
                  onClicked: pageCol.heroRow ? win.eng.toggleSwitch(pageCol.heroRow) : win.setVal(win.cur + ".hero", !on)
                }
                UiDotLine { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
              }
              // Displays: the monitors as outlines, pick one, its settings below (Mac arrangement strip)
              Item {
                id: stripBox
                visible: !!pageCol.pg.displays; Layout.fillWidth: true; implicitHeight: Math.max(Math.round(128 * Theme.geo), monStrip.implicitHeight + Math.round(12 * Theme.geo)); Layout.bottomMargin: 2
                // keys (keyboard = mouse): Left / Right pick a monitor, Enter = SET AS MAIN (same 12 s revert as the button)
                activeFocusOnTab: visible
                Keys.onPressed: e => {
                  const ms = win.monOrder(), i = ms.findIndex(m => m.name === (win.curMon() || {}).name);
                  if (!win.eng || !ms.length) return;
                  if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) win.eng.dspSel = ms[Math.max(0, Math.min(ms.length - 1, i + (e.key === Qt.Key_Left ? -1 : 1)))].name;
                  else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && ms[i] && ms[i].name !== win.primaryName()) Look.setPrimary(ms[i].name);
                  else return;
                  e.accepted = true;
                }
                Row {
                  id: monStrip
                  anchors.centerIn: parent; spacing: Math.round(18 * Theme.geo)
                  Repeater {
                    model: pageCol.pg.displays ? win.monOrder() : []
                    Column {
                      id: mon
                      required property var modelData
                      required property int index
                      readonly property bool on: (win.curMon() || {}).name === modelData.name
                      readonly property bool rot: modelData.transform % 2 === 1
                      readonly property int mw: rot ? modelData.height : modelData.width
                      readonly property int mh: rot ? modelData.width : modelData.height
                      readonly property string mdl: (Compositor.outputs[modelData.name] && Compositor.outputs[modelData.name].model) || modelData.name
                      spacing: Math.round(8 * Theme.geo)
                      Rectangle {
                        // size follows the monitor (rotation / mode changes glide); pick = white outline, hover / press fill
                        width: Math.max(Math.round(72 * Theme.geo), Math.round(mon.mw / 16)); height: Math.max(Math.round(46 * Theme.geo), Math.round(mon.mh / 16)); radius: Theme.radiusInner
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: monMa.pressed ? Theme.edge : monMa.containsMouse && !mon.on ? Theme.fill : "transparent"
                        border.width: mon.on && stripBox.activeFocus ? 2 : 1; border.color: mon.on ? (stripBox.activeFocus ? Theme.ring : Theme.text) : Theme.edge   // ring = key cursor
                        Behavior on width { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                        Behavior on height { NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                        Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                        UiNum { anchors.centerIn: parent; text: String(win.monNum(mon.modelData.name)); size: Theme.tLarge; color: mon.on ? Theme.text : Theme.dim
                                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } } }
                        Rectangle { visible: mon.modelData.name === win.primaryName(); width: Math.round(5 * Theme.geo); height: Math.round(5 * Theme.geo); radius: 2.5; color: Theme.red; anchors { right: parent.right; top: parent.top; margins: Math.round(7 * Theme.geo) } }   // red dot = main display
                        MouseArea { id: monMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (win.eng) win.eng.dspSel = mon.modelData.name }
                      }
                      Text { anchors.horizontalCenter: parent.horizontalCenter; text: mon.mdl.toUpperCase(); color: mon.on ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond
                             Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } } }
                      Item {   // main display: a red caption; the others: a SET AS MAIN button (At 0x0, carries the bar; reverts in 12 s unless kept). One 22 px slot.
                        readonly property bool main: mon.modelData.name === win.primaryName()
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: main ? mainCap.implicitWidth : setBtn.implicitWidth; height: Math.round(22 * Theme.geo)
                        UiCaption { id: mainCap; visible: parent.main; anchors.centerIn: parent; text: "MAIN"; color: Theme.red }
                        UiButton { id: setBtn; visible: !parent.main; anchors.centerIn: parent; text: "Set as main"; padX: 12
                                   onClicked: { if (win.eng) win.eng.dspSel = mon.modelData.name; Look.setPrimary(mon.modelData.name) } }
                      }
                    }
                  }
                }
              }

              // Displays -> Arrangement: drag monitors to snap positions
              Rectangle {
                visible: !!pageCol.pg.monmap; Layout.fillWidth: true; implicitHeight: Math.max(Math.round(380 * Theme.geo), pageFl.height - Math.round(220 * Theme.geo)); radius: Theme.radiusCard   // big: monitors can be stacked vertically too
                color: "transparent"; border.width: 1; border.color: activeFocus ? Theme.ring : Theme.edge
                Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                // keys (keyboard = mouse): Space or the monitor's number picks it, arrows move it (a draft, Apply below)
                activeFocusOnTab: visible
                Keys.onPressed: e => {
                  const ms = win.monLayout(); if (!win.eng || !ms.length) return;
                  const d = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[e.key];
                  if (d) win.monKey(d[0], d[1]);
                  else if (e.key === Qt.Key_Space) win.eng.monSel = (win.eng.monSel + 1) % ms.length;
                  else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { const j = ms.findIndex(m => win.monNum(m.name) === e.key - Qt.Key_0); if (j < 0) return; win.eng.monSel = j }
                  else return;
                  e.accepted = true;
                }
                Item {
                  id: monMap
                  anchors { fill: parent; margins: Math.round(12 * Theme.geo); topMargin: Math.round(28 * Theme.geo) }
                  readonly property var mons: pageCol.pg.monmap && win.eng ? win.monLayout() : []
                  readonly property real minX: mons.length ? Math.min(...mons.map(m => m.x)) : 0
                  readonly property real minY: mons.length ? Math.min(...mons.map(m => m.y)) : 0
                  readonly property real spanW: mons.length ? Math.max(...mons.map(m => m.x + m.w)) - minX : 1
                  readonly property real spanH: mons.length ? Math.max(...mons.map(m => m.y + m.h)) - minY : 1
                  readonly property real k: Math.min(width / spanW, height / spanH) * 0.7   // room around to drag a monitor to any side
                  readonly property real ox: (width - spanW * k) / 2
                  readonly property real oy: (height - spanH * k) / 2
                  // monitors glide only on data changes (snap after a drop, typed X / Y, a pick); a window resize or the first layout jumps
                  property bool settled: false
                  onWidthChanged: { settled = false; settleT.restart() }
                  onHeightChanged: { settled = false; settleT.restart() }
                  Timer { id: settleT; interval: 120; onTriggered: monMap.settled = true }
                  UiCaption { y: -20; text: win.hasDraft ? "NOT APPLIED · APPLY BELOW" : "DRAG OR TYPE X / Y BELOW · DOTS EVERY " + dotGrid.stepPx + " PX"; color: win.hasDraft ? Theme.red : Theme.dim
                              Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } } }
                  Canvas {   // dot grid in monitor pixels (Nothing dot-matrix), anchored to the layout origin
                    id: dotGrid
                    anchors.fill: parent
                    // dots: the first multiple of the snap step (gcd of all edges, 40 here) that is >= 160 px (user 2026-11-29); snapping stays at gridStep
                    readonly property int stepPx: win.gridStep * Math.max(1, Math.ceil(160 / win.gridStep))
                    readonly property real step: stepPx * monMap.k
                    onStepChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
                    Connections { target: monMap; function onOxChanged() { dotGrid.requestPaint() } function onOyChanged() { dotGrid.requestPaint() }
                                  function onMinXChanged() { dotGrid.requestPaint() } function onMinYChanged() { dotGrid.requestPaint() } }
                    onPaint: {
                      const c = getContext("2d"); c.reset(); if (step < 3) return;
                      c.fillStyle = Qt.rgba(Theme.dim.r, Theme.dim.g, Theme.dim.b, 0.4);
                      // screen x of logical X: ox + (X - minX) * k; start at the first multiple of stepPx left of the view
                      const X0 = Math.floor((monMap.minX - monMap.ox / monMap.k) / stepPx) * stepPx, Y0 = Math.floor((monMap.minY - monMap.oy / monMap.k) / stepPx) * stepPx;
                      for (let X = X0; ; X += stepPx) { const x = monMap.ox + (X - monMap.minX) * monMap.k; if (x > width) break; if (x < 0) continue;
                        for (let Y = Y0; ; Y += stepPx) { const y = monMap.oy + (Y - monMap.minY) * monMap.k; if (y > height) break; if (y < 0) continue; c.fillRect(Math.round(x) - 1, Math.round(y) - 1, 2, 2) } }
                    }
                  }
                  Repeater {
                    model: monMap.mons.length   // a count, so the rectangles live on and glide when the layout changes
                    Rectangle {
                      id: mrect
                      required property int index
                      readonly property var modelData: monMap.mons[index] || ({ name: "", x: 0, y: 0, w: 1, h: 1 })
                      readonly property bool sel: !!win.eng && win.eng.monSel === index
                      readonly property bool glide: monMap.settled && !mrMa.drag.active
                      function px() { return monMap.ox + (modelData.x - monMap.minX) * monMap.k }
                      function py() { return monMap.oy + (modelData.y - monMap.minY) * monMap.k }
                      x: px(); y: py()
                      width: modelData.w * monMap.k; height: modelData.h * monMap.k
                      radius: Theme.radiusInner
                      color: mrMa.pressed || sel ? Qt.tint(Theme.surface, Theme.tint) : mrMa.containsMouse ? Qt.tint(Theme.surface, Theme.fillHover) : Theme.surface   // opaque: the dot grid stays outside the monitors
                      border.width: 1; border.color: sel ? Theme.text : mrMa.containsMouse ? Theme.dim : Theme.edge
                      Behavior on x { enabled: mrect.glide; NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                      Behavior on y { enabled: mrect.glide; NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                      Behavior on width { enabled: mrect.glide; NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                      Behavior on height { enabled: mrect.glide; NumberAnimation { duration: Motion.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                      Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                      Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.fadeCurve } }
                      Text { anchors.centerIn: parent; text: win.monNum(mrect.modelData.name) + " · " + mrect.modelData.name; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tSecond }
                      Rectangle { visible: mrect.modelData.name === win.primaryName(); width: Math.round(5 * Theme.geo); height: Math.round(5 * Theme.geo); radius: 2.5; color: Theme.red; anchors { right: parent.right; top: parent.top; margins: Math.round(7 * Theme.geo) } }   // main display
                      MouseArea {
                        id: mrMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: mrect; drag.threshold: 3
                        onPressed: { pageFl.forceActiveFocus(); if (win.eng) win.eng.monSel = mrect.index }   // a field in edit mode would freeze the cards
                        onReleased: {
                          win.draftDrop(mrect.index, monMap.minX + (mrect.x - monMap.ox) / monMap.k,
                                        monMap.minY + (mrect.y - monMap.oy) / monMap.k, 24 / monMap.k);
                          mrect.x = Qt.binding(mrect.px); mrect.y = Qt.binding(mrect.py)   // the drag broke the bindings; the rect glides to its snapped place
                        }
                      }
                    }
                  }
                }
              }
              // Arrangement: the selected monitor in one line (name, size, X, Y); typing moves it on the map (a draft, Apply below)
              Rectangle {
                id: xyBar
                visible: !!pageCol.pg.monmap; Layout.fillWidth: true; implicitHeight: Math.round(44 * Theme.geo); radius: Theme.radiusCard
                color: "transparent"; border.width: 1; border.color: Theme.edge
                readonly property var sel: { const ms = win.monLayout(); return ms[win.eng ? win.eng.monSel : 0] || ms[0] || null }
                RowLayout {
                  anchors { fill: parent; leftMargin: Math.round(14 * Theme.geo); rightMargin: Math.round(10 * Theme.geo) }
                  spacing: Math.round(12 * Theme.geo)
                  Text { text: xyBar.sel ? xyBar.sel.name : ""; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody }
                  Text { text: xyBar.sel ? xyBar.sel.w + " × " + xyBar.sel.h : ""; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
                  Item { Layout.fillWidth: true }
                  Repeater {
                    model: ["X", "Y"]
                    Row {
                      id: xyRow
                      required property string modelData
                      spacing: Math.round(6 * Theme.geo)
                      Text { text: xyRow.modelData; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody; anchors.verticalCenter: parent.verticalCenter }
                      InputField {
                        id: xyF
                        width: Math.round(84 * Theme.geo); height: Math.round(26 * Theme.geo)
                        value: xyBar.sel ? String(xyRow.modelData === "X" ? xyBar.sel.x : xyBar.sel.y) : ""
                        validate: t => /^-?\d{1,5}$/.test(t.trim()) ? "" : "Whole px"
                        onAccepted: t => { const s = xyBar.sel; if (s) win.setDraft(s.name, xyRow.modelData === "X" ? parseInt(t) : s.x, xyRow.modelData === "Y" ? parseInt(t) : s.y) }
                        onDone: pageFl.forceActiveFocus()
                        MouseArea { anchors.fill: parent; enabled: !xyF.editing; cursorShape: Qt.IBeamCursor; onClicked: xyF.start() }
                      }
                    }
                  }
                }
              }

              // Control Center -> Arrange tiles: QsConstructor
              Loader {
                active: !!pageCol.pg.qsgrid; visible: active; Layout.fillWidth: true
                sourceComponent: QsConstructor {}
              }

              // Wallpaper: live preview of current wallpaper
              Rectangle {
                visible: !!pageCol.pg.wallpaper; Layout.fillWidth: true; implicitHeight: Math.round(width * 9 / 16 * 0.48); Layout.bottomMargin: Math.round(4 * Theme.geo)
                radius: Theme.radiusCard; color: "transparent"; border.width: 1; border.color: Theme.edge; clip: true
                Image {
                  anchors.fill: parent; anchors.margins: 1; fillMode: Image.PreserveAspectCrop; asynchronous: true
                  visible: !Wallpaper.isVideo && Wallpaper.source !== ""
                  source: Wallpaper.source ? "file://" + Wallpaper.source + (Wallpaper.rev ? "?r=" + Wallpaper.rev : "") : ""
                }
                UiCaption { anchors.centerIn: parent; visible: Wallpaper.isVideo || Wallpaper.source === ""; text: Wallpaper.isVideo ? "VIDEO WALLPAPER" : "NO WALLPAPER" }
              }

              Repeater {
                model: pageCol.cards
                ColumnLayout {
                  id: card
                  required property var modelData
                  required property int index
                  Layout.fillWidth: true; spacing: Theme.gapSectionHead
                  UiSectionHead { visible: !!card.modelData.h; Layout.fillWidth: true; title: card.modelData.h || ""; count: card.modelData.rows ? Math.min(99, card.modelData.rows.length) : -1; Layout.topMargin: Theme.sp6 }
                  Rectangle {
                    id: cardBox
                    // box: a long pick list (apps) scrolls inside a fixed box that ends at the window bottom; the page itself never scrolls.
                    // The box has a filter line; typing on a row of it lands there too.
                    readonly property bool boxed: !!card.modelData.box
                    readonly property real cap: Math.max(150, pageFl.height - card.y - (card.modelData.h ? 26 : 0) - 22)
                    readonly property var shownRows: boxed && win.boxQ ? card.modelData.rows.filter(r => String(r.l || "").toLowerCase().includes(win.boxQ)) : card.modelData.rows
                    Layout.fillWidth: true; implicitHeight: (boxed ? Math.min(rowsCol.implicitHeight + qBar.height, cap) : rowsCol.implicitHeight) + Theme.borderW * 2
                    radius: Theme.radiusCard; color: card.modelData.bare ? "transparent" : Theme.surface0; border.width: card.modelData.bare ? 0 : Theme.borderW; border.color: Theme.overlay0; clip: true   // bare: no frame (lone Output | Input seg)
                    Item {
                      id: qBar
                      visible: cardBox.boxed; width: parent.width; height: visible ? Theme.hMd + Theme.sp4 : 0; y: Theme.borderW
                      Icon { id: qLens; name: "magnifying-glass"; color: boxIn.activeFocus ? Theme.text : Theme.subtext0; font.pixelSize: Theme.iconMd; anchors { left: parent.left; leftMargin: Theme.padRowH; verticalCenter: parent.verticalCenter } }
                      TextInput {
                        id: boxIn
                        anchors { left: qLens.right; leftMargin: Theme.sp8; right: qCount.left; rightMargin: Theme.sp10; verticalCenter: parent.verticalCenter }
                        color: Theme.text; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody; clip: true
                        text: win.boxQ; onTextChanged: if (win.boxQ !== text.toLowerCase()) { win.boxQ = text.toLowerCase(); rowsFl.contentY = 0 }
                        Connections { target: win; function onBoxTypeChanged() { if (cardBox.boxed && win.boxType) { boxIn.forceActiveFocus(); boxIn.insert(boxIn.length, win.boxType); win.boxType = "" } } }
                        Keys.onPressed: e => {
                          if (e.key === Qt.Key_Down || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab) { pageFl.forceActiveFocus(); win.kRow = pageCol.kList.findIndex(k => k.ci === card.index); e.accepted = true }
                          else if (e.key === Qt.Key_Escape) { if (boxIn.text) boxIn.text = ""; else pageFl.forceActiveFocus(); e.accepted = true }
                        }
                        Text { visible: !boxIn.text; text: "Filter"; color: Theme.overlay2; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tBody; anchors.verticalCenter: parent.verticalCenter }
                      }
                      UiCaption { id: qCount; text: cardBox.shownRows.length; anchors { right: parent.right; rightMargin: Theme.padRowH; verticalCenter: parent.verticalCenter } }
                      UiDotLine { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
                    }
                    Flickable {
                      id: rowsFl
                      y: Theme.borderW + qBar.height; width: parent.width; height: parent.height - Theme.borderW * 2 - qBar.height
                      contentHeight: rowsCol.implicitHeight; interactive: cardBox.boxed; clip: cardBox.boxed; boundsBehavior: Flickable.StopAtBounds
                      Behavior on contentY { enabled: cardBox.boxed && !rowsFl.moving; NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.dropCurve } }
                      Rectangle {   // where the list is: a 2 px thumb on the right edge, only when it is longer than the box
                        visible: cardBox.boxed && rowsFl.contentHeight > rowsFl.height + 1; z: 2
                        x: rowsFl.width - Theme.sp6; width: Theme.sp2; radius: 1; color: Theme.overlay1
                        y: rowsFl.contentY + rowsFl.visibleArea.yPosition * rowsFl.height; height: Math.max(Theme.sp16, rowsFl.visibleArea.heightRatio * rowsFl.height)
                      }
                    Column {
                      id: rowsCol
                      x: 0; y: 0; width: rowsFl.width
                      // About: the machine, big
                      Item {
                        visible: !!card.modelData.hero; width: parent.width; height: visible ? Math.round(104 * Theme.geo) : 0
                        Icon { id: aboutIc; name: "desktop-tower"; font.pixelSize: 54; color: Theme.text; anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(12 * Theme.geo) } }
                        Text { text: (card.modelData.hero || "").toUpperCase(); color: Theme.text; font.family: Theme.numFont(Theme.tTitle); font.pixelSize: Theme.numPx(Theme.tTitle); renderType: Text.NativeRendering
                               anchors { horizontalCenter: parent.horizontalCenter; top: aboutIc.bottom; topMargin: Math.round(6 * Theme.geo) } }
                      }
                      // Storage: a dotted composition bar
                      Item {
                        visible: !!card.modelData.meter; width: parent.width; height: visible ? Math.round(34 * Theme.geo) : 0
                        UiComposeBar { anchors { left: parent.left; right: parent.right; margins: Math.round(14 * Theme.geo); verticalCenter: parent.verticalCenter }
                                       segments: Array.isArray(card.modelData.meter) ? card.modelData.meter : [{ v: 0.18, a: 1 }, { v: 0.08, a: 0.7 }, { v: 0.05, a: 0.45 }, { v: 0.69, a: 0.16 }] }
                      }
                      Repeater {
                        model: cardBox.shownRows
                        Item {
                          id: row
                          required property var modelData
                          required property int index
                          readonly property var r: modelData
                          readonly property string key: win.cur + "." + card.index + "." + index
                          readonly property bool tall: r.t === "slider" || !!r.s
                          readonly property bool isView: ["padview", "padwiz", "mouseview", "kbview", "soundview", "micview", "cardsview", "devout", "devin", "soundgroups", "mixerdrawer", "wallhero", "walltools", "wallpick", "wallstyle", "wallstylehero"].indexOf(r.t) >= 0   // a live picture drawn by a component
                          readonly property bool live: !!r.get   // engine row: value read live, writes go to the engine
                          readonly property bool kFoc: { const k = pageCol.kList[win.kRow]; return !!k && k.ci === card.index && k.ri === row.index && pageFl.activeFocus }
                          onKFocChanged: if (kFoc) {
                            win.kItem = row;
                            if (cardBox.boxed) { const top = row.y, bot = row.y + row.height; if (top < rowsFl.contentY) rowsFl.contentY = top; else if (bot > rowsFl.contentY + rowsFl.height) rowsFl.contentY = bot - rowsFl.height }
                          }
                          // the row's own key action; true = handled
                          function kKey(k) {
                            const r = row.r, en = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space, lr = k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : 0;
                            const step = (list, cur, d, wrap) => { const i = list.findIndex(o => String(o) === String(cur)); const j = wrap ? (i + d + list.length) % list.length : Math.max(0, Math.min(list.length - 1, i + d)); return list[j] };
                            if (r.t === "wallhero" || r.t === "walltools" || r.t === "wallpick" || r.t === "wallstyle") return !!padL.item && padL.item.key(k);
                            if (r.t === "toggle") { if (!en) return false; if (row.live) r.set(); return true }
                            if (r.t === "link" || r.t === "app" || r.t === "net" || r.t === "dev") { if (!en && lr !== 1) return false; rowMa.clicked(null); return true }
                            if (r.t === "pop") { if (en) { if (row.live && r.opts) win.popMenu(popBox, r); return true } if (lr && row.live && r.opts) { r.set(step(r.opts.map(o => o[0]), r.get(), lr, false)); return true } return false }
                            if (r.t === "seg") { if (!(en || lr) || !row.live) return false; r.set(step(r.opts.map(o => o[0]), r.get(), en ? 1 : lr, en)); return true }
                            if (r.t === "ks") { if (!lr) return false; const st = r.steps || [], v = Number(r.get()); let i = 0; for (let j = 0; j < st.length; j++) if (Math.abs(st[j] - v) < Math.abs(st[i] - v)) i = j; r.set(st[Math.max(0, Math.min(st.length - 1, i + lr))]); return true }
                            if (r.t === "act") { if (lr) { const nb = win.kBtn + lr; if (nb < 0 || nb >= r.b.length) return lr > 0; win.kBtn = nb; return true } if (!en) return false; const b = r.b[win.kBtn] || r.b[0]; b[1](); return true }
                            if (r.t === "field") { if (!en || !fldL.item) return false; fldL.item.start(); return true }
                            if (r.t === "hotkey") { if (!en || !win.eng) return false; if (r.e.removed) win.eng.restoreBind(r.e.keys); else win.eng.startCapture(r.e.keys); return true }
                            if (r.t === "kbswitch" || r.t === "kbcaps") { if (!en || !win.eng) return false; win.kbCapStart(r.t); return true }
                            return false;
                          }
                          width: rowsCol.width; height: row.r.t === "cap" ? Theme.hMd : row.isView ? (padL.item ? padL.item.implicitHeight + 16 : 160) : row.r.t === "hkpane" ? (hkL.item ? hkL.item.implicitHeight : 200) : r.s ? Theme.hRow + Theme.sp6 : Theme.hMd + Theme.sp12 + Theme.sp2
                          UiDotLine {   // hairline between rows (spec: overlay0)
                            visible: row.index > 0 && row.r.t !== "cap"
                            anchors { left: parent.left; right: parent.right; top: parent.top }
                          }
                          UiRing { visible: row.kFoc; shown: row.kFoc; inset: true; r: Theme.radiusInner; anchors.margins: Theme.sp2 }   // key cursor: accent ring inside the row
                          Rectangle {   // hover for the clickable rows (spec: surface1)
                            anchors { fill: parent; topMargin: Theme.borderW }
                            radius: 0; color: rowMa.pressed || rowMa.containsMouse ? Theme.surface1 : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            visible: ["link", "net", "dev", "app"].indexOf(row.r.t) >= 0
                          }
                          MouseArea {
                            id: rowMa; anchors.fill: parent; hoverEnabled: true
                            enabled: ["link", "net", "dev", "app"].indexOf(row.r.t) >= 0
                            onClicked: {
                              if (row.r.act) row.r.act();
                              else if (row.r.t === "link" || row.r.t === "app") win.openLink(row.r.t === "app" ? { l: row.r.n } : row.r);
                              else win.setVal(win.cur + ".card" + card.index + ".pick", row.index)
                            }
                          }
                          // left side: icon + label (+ sub line)
                          Loader {
                            id: padL
                            active: row.isView; visible: active
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Math.round(8 * Theme.geo) }
                            sourceComponent: row.r.t.startsWith("wall") ? wallC : row.r.t === "padwiz" ? wizC : row.r.t === "mouseview" ? mouseC : row.r.t === "kbview" ? kbC : row.r.t === "soundview" ? sndC : row.r.t === "micview" ? micC : row.r.t === "cardsview" ? cardsC : row.r.t === "devout" ? devOutC : row.r.t === "devin" ? devInC : row.r.t === "soundgroups" ? grpC : row.r.t === "mixerdrawer" ? mixC : padC
                          }
                          Loader {
                            id: hkL
                            active: row.r.t === "hkpane"; visible: active
                            anchors { left: parent.left; right: parent.right; top: parent.top }
                            sourceComponent: MacShortcuts { eng: win.eng; onCapture: k => { win.hkReset(); win.eng.startCapture(k); capItem.forceActiveFocus() } }
                          }
                          Component { id: padC; GamepadView { pad: win.eng ? win.eng.curPad : null; part: row.r.part || "l" } }
                          Component { id: mouseC; MouseView {} }
                          Component { id: kbC; KeyboardView {} }
                          Component { id: sndC; SoundView { id: sv; audioStreamsCount: win.audioStreams.length; io: win.val("sound.io", "Output"); pick: win.defaultPickRow(true)
                                                            onPickIo: id => win.setVal("sound.io", id); onOpenPick: a => win.popMenu(a, sv.pick) } }
                          Component { id: micC; MicView { id: mv; io: win.val("sound.io", "Output"); pick: win.defaultPickRow(false)
                                                          onPickIo: id => win.setVal("sound.io", id); onOpenPick: a => win.popMenu(a, mv.pick) } }
                          Component { id: cardsC; CardsView {} }
                          // Sound drawers: one open at a time (all three open overflowed the window; no-scroll rule, user 2026-12-01)
                          Component { id: devOutC; DevicesView { id: dvo; out: true; room: pageFl.height - win.soundClosedH - 8; onOpenChanged: win.drawerSet("dev", open)
                                                                 Connections { target: win; function onSoundDrawerChanged() { if (win.soundDrawer !== "dev") dvo.open = false } } } }
                          Component { id: devInC; DevicesView { id: dvi; out: false; room: pageFl.height - win.soundClosedH - 8; onOpenChanged: win.drawerSet("dev", open)
                                                                Connections { target: win; function onSoundDrawerChanged() { if (win.soundDrawer !== "dev") dvi.open = false } } } }
                          Component { id: grpC; SoundGroups { id: sgv; room: pageFl.height - win.soundClosedH - 8; onOpenChanged: win.drawerSet("groups", open)
                                                              Connections { target: win; function onSoundDrawerChanged() { if (win.soundDrawer !== "groups") sgv.open = false } } } }
                          Component { id: mixC; MixerView { id: mxv; streams: win.audioStreams; room: pageFl.height - win.soundClosedH - 8; onOpenChanged: win.drawerSet("mixer", open)
                                                            Connections { target: win; function onSoundDrawerChanged() { if (win.soundDrawer !== "mixer") mxv.open = false } } } }
                          Component { id: wizC; PadWizard { pad: win.eng ? win.eng.curPad : null } }
                          Component { id: wallC; WallpaperView { part: row.r.t.slice(4); keyOn: row.kFoc } }
                          Icon {
                            id: rIc
                            readonly property string nm: row.r.icon || (row.r.t === "net" ? "wifi-high" : row.r.t === "app" ? "app-window" : "")
                            visible: nm !== "" && !padL.active; name: nm; fill: pickIc.picked; font.pixelSize: Theme.iconMd; color: pickIc.picked ? Theme.text : Theme.subtext1
                            anchors { left: parent.left; leftMargin: Theme.padRowH; verticalCenter: parent.verticalCenter }
                            Rectangle { visible: pickIc.picked; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark; anchors { top: parent.top; right: parent.right; rightMargin: -Theme.sp4 } }
                          }
                          Column {
                            visible: row.r.t !== "seg" || !!row.r.l
                            anchors { left: rIc.visible ? rIc.right : parent.left; leftMargin: rIc.visible ? Theme.sp10 : Theme.padRowH; right: rr.mid ? parent.right : rr.left; rightMargin: Theme.sp12
                                      verticalCenter: parent.verticalCenter }
                            spacing: Theme.gapRowText
                            Text { width: parent.width; elide: Text.ElideRight; text: row.r.l || row.r.n || ""; color: row.r.t === "cap" ? Theme.subtext0 : Theme.text; font.family: row.r.t === "cap" ? Theme.fontMono : Theme.font; font.weight: row.r.t === "cap" ? Theme.wMono : Theme.wUi; font.variableAxes: Theme.ax(row.r.t === "cap" ? Theme.wMono : Theme.wUi); font.pixelSize: row.r.t === "cap" ? Theme.tCaption : Theme.tBody; font.capitalization: row.r.t === "cap" ? Font.AllUppercase : Font.MixedCase }
                            Text { width: parent.width; elide: Text.ElideRight; visible: !!row.r.s; text: row.r.s || ""; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout }
                          }
                          // right side, by row type
                          Row {
                            id: rr
                            readonly property bool mid: row.r.t === "seg" && !row.r.l   // a bare segmented control sits in the middle (Mac Output | Input)
                            anchors { right: mid ? undefined : parent.right; rightMargin: Theme.padRowH; horizontalCenter: mid ? parent.horizontalCenter : undefined; verticalCenter: parent.verticalCenter }
                            spacing: Theme.sp8
                            layoutDirection: Qt.LeftToRight
                            // drill-in: value + ›
                            Rectangle { visible: !!row.r.led; width: Theme.dotSm; height: width; radius: width / 2; color: Theme.mark; anchors.verticalCenter: parent.verticalCenter }
                            Text { visible: row.r.t === "link" && !!row.r.v; width: Math.min(implicitWidth, row.width * 0.48); elide: Text.ElideRight
                                   text: row.r.t === "link" ? String(row.r.v || "") : ""; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout; anchors.verticalCenter: parent.verticalCenter }
                            Text { visible: row.r.t === "info"; width: Math.min(implicitWidth, row.width * 0.6); elide: Text.ElideRight
                                   text: row.r.t === "info" ? String(row.r.vf ? row.r.vf() : row.r.v === undefined || row.r.v === null ? "" : row.r.v) : ""; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout; anchors.verticalCenter: parent.verticalCenter }
                            Icon { visible: row.r.t === "link" || row.r.t === "app"; name: "caret-right"; color: Theme.subtext0; font.pixelSize: Theme.iconMd; anchors.verticalCenter: parent.verticalCenter }
                            // lists (networks / devices): lock, current = check
                            Icon { visible: row.r.t === "net" && !!row.r.lock; name: "lock"; color: Theme.subtext0; font.pixelSize: Theme.iconMd; anchors.verticalCenter: parent.verticalCenter }
                            Icon {
                              id: pickIc
                              readonly property bool picked: (row.r.t === "dev" || row.r.t === "net")
                                && win.val(win.cur + ".card" + card.index + ".pick", -1) === -1 ? !!row.r.on
                                : win.val(win.cur + ".card" + card.index + ".pick", -1) === row.index
                              visible: picked; name: "check"; color: Theme.text; font.pixelSize: Theme.iconMd; anchors.verticalCenter: parent.verticalCenter
                            }
                            Text { visible: row.r.t === "app"; text: row.r.s || ""; color: Theme.subtext1; font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout; anchors.verticalCenter: parent.verticalCenter }
                            // toggle
                            UiToggle {
                              visible: row.r.t === "toggle" || !!row.r.mute; anchors.verticalCenter: parent.verticalCenter
                              on: row.live ? !!row.r.get() : win.val(row.key, row.r.mute ? false : !!row.r.on)
                              onClicked: row.live ? row.r.set() : win.setVal(row.key, !on)
                            }
                            // pop-up button: value + ⇅ (Mac), no plate at rest
                            UiPopButton {   // as wide as its longest value: the list unfolds out of it at the same width
                              id: popBox
                              visible: row.r.t === "pop"; anchors.verticalCenter: parent.verticalCenter
                              text: row.live && row.r.t === "pop" ? win.optLabel(row.r.opts, row.r.get()) : row.r.t === "pop" ? String(row.r.v || "") : ""
                              options: row.r.t === "pop" && row.r.opts ? row.r.opts : []
                              onClicked: if (row.live && row.r.opts) win.popMenu(popBox, row.r)
                            }
                            // slider: lo icon/text, dot track, hi icon/text
                                                        UiCaption { visible: row.r.t === "slider" && !!row.r.loT; text: row.r.loT || ""; anchors.verticalCenter: parent.verticalCenter }
                            Slider {
                              visible: row.r.t === "slider"; width: Theme.wSlider; anchors.verticalCenter: parent.verticalCenter
                              value: win.val(row.key, row.r.v || 0); onMoved: v => win.setVal(row.key, v)
                            }
                            Text { visible: row.r.t === "slider" && !row.r.hiT; width: Theme.sp32 + Theme.sp4; horizontalAlignment: Text.AlignRight; text: Math.round(win.val(row.key, row.r.v || 0) * 100) + "%"
                                   color: Theme.subtext1; font.family: Theme.fontMono; font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.pixelSize: Theme.tSecond; anchors.verticalCenter: parent.verticalCenter }
                            UiCaption { visible: row.r.t === "slider" && !!row.r.hiT; text: row.r.hiT || ""; anchors.verticalCenter: parent.verticalCenter }
                            // segmented
                            UiSegmented {
                              visible: row.r.t === "seg"; anchors.verticalCenter: parent.verticalCenter
                              options: row.r.opts || []; current: row.live && row.r.t === "seg" ? row.r.get() : win.val(row.key, row.r.cur || "")
                              onPicked: id => row.live ? row.r.set(id) : win.setVal(row.key, id)
                            }
                            // engine slider (steps + unit, value text on the right)
                            Loader {
                              active: row.r.t === "ks"; visible: active; anchors.verticalCenter: parent.verticalCenter
                              sourceComponent: KnoblessSlider { width: Theme.wSlider + Theme.sp32 + Theme.sp20 + Theme.sp10; highlighted: activeFocus || row.kFoc; steps: row.r.steps || []; unit: row.r.unit || ""; format: row.r.format || null; value: Number(row.r.get()); onMoved: v => row.r.set(v) }
                            }
                            // layout switch: caps of the saved combo; click = record (live caps while held), message on a combo xkb has no option for
                            Text { visible: row.r.t === win.kbMsgRow && win.kbMsg !== "" && !win.kbCap; text: win.kbMsg; color: Theme.error
                                   font.family: Theme.font; font.weight: Theme.wUi; font.variableAxes: Theme.ax(Theme.wUi); font.pixelSize: Theme.tCallout; anchors.verticalCenter: parent.verticalCenter }
                            UiKeyCombo {   // idle / recording (accent caps + red LED) / conflict (red: refused or taken, message on the left)
                              id: swCaps
                              readonly property bool rec: row.r.t === "kbswitch" || row.r.t === "kbcaps"
                              readonly property bool capt: rec && win.kbCap === row.r.t
                              visible: rec; anchors.verticalCenter: parent.verticalCenter
                              recording: capt
                              conflict: rec && !capt && row.r.t === win.kbMsgRow && win.kbMsg !== "" && !/back to normal/.test(win.kbMsg)
                              onClicked: if (win.eng) { if (swCaps.capt) win.kbCapEnd(); else win.kbCapStart(row.r.t) }
                              keys: !swCaps.rec || !win.eng ? []
                                   : swCaps.capt ? (win.kbMax.length ? win.kbMax.map(c => { const k = win.eng.kbSwKeys[c]; return k ? (k[1] ? k[1] + " " : "") + win.eng.kbSwCaps(k[0])[0] : c === 1 ? "Esc" : c === 14 ? "Backspace" : c === 28 ? "Enter" : c === 69 ? "Num Lock" : "?" }) : ["PRESS KEYS…"])
                                   : row.r.t === "kbcaps" ? win.eng.kbCapsCurrent() : win.eng.kbSwCurrent()
                            }
                            // hotkey: key caps (click = record new combo) + Remove / Restore / Reset
                            MouseArea {
                              id: hkCaps
                              visible: row.r.t === "hotkey"
                              readonly property bool capt: !!win.eng && row.r.t === "hotkey" && win.eng.capturing === row.r.e.keys
                              width: capRow.width; height: Theme.hSm; anchors.verticalCenter: parent.verticalCenter
                              cursorShape: Qt.PointingHandCursor
                              onClicked: if (win.eng && row.r.t === "hotkey") { if (row.r.e.removed) win.eng.restoreBind(row.r.e.keys); else win.eng.startCapture(row.r.e.keys) }
                              Row {
                                id: capRow; spacing: Theme.sp4; anchors.verticalCenter: parent.verticalCenter
                                Repeater {
                                  model: hkCaps.capt ? ["PRESS KEYS…"] : row.r.t !== "hotkey" ? [] : row.r.e.removed ? ["REMOVED"] : (row.r.e.keys || "").split(/\s*\+\s*/).filter(x => x)
                                  Rectangle {
                                    required property string modelData
                                    height: Theme.hXs + Theme.sp2; width: capText.implicitWidth + Theme.sp10; radius: Theme.radiusCheck
                                    color: Theme.surface1; border.width: hkCaps.capt ? Theme.ringW : Theme.borderW; border.color: hkCaps.capt ? Theme.accent : Theme.overlay0
                                    UiCaption { id: capText; anchors.centerIn: parent; text: parent.modelData; font.capitalization: Font.MixedCase
                                           color: row.r.e.removed ? Theme.subtext0 : Theme.text }
                                  }
                                }
                              }
                            }
                            UiButton { visible: row.r.t === "hotkey" && !row.r.e.removed; text: "Remove"; anchors.verticalCenter: parent.verticalCenter; onClicked: if (win.eng) win.eng.setRebind(row.r.e.keys, "") }
                            UiButton { visible: row.r.t === "hotkey" && !!row.r.e.removed; text: "Restore"; anchors.verticalCenter: parent.verticalCenter; onClicked: if (win.eng) win.eng.restoreBind(row.r.e.keys) }
                            UiButton { visible: row.r.t === "hotkey" && !!row.r.e.def; text: "Reset"; anchors.verticalCenter: parent.verticalCenter; onClicked: if (win.eng) win.eng.setRebind(row.r.e.keys, row.r.e.def) }
                            // engine text field (Enter applies, Esc / focus lost = back; validator message under it)
                            Loader {
                              id: fldL
                              active: row.r.t === "field"; visible: active; anchors.verticalCenter: parent.verticalCenter
                              sourceComponent: InputField {
                                id: fld
                                width: Math.round(220 * Theme.geo); height: Math.round(24 * Theme.geo)
                                value: String(row.r.get() || ""); placeholder: row.r.e.placeholder || ""; secret: !!row.r.e.secret; validate: row.r.e.validate || null
                                onAccepted: t => row.r.e.set(t)
                                onDone: pageFl.forceActiveFocus()
                                onEditingChanged: pageCol.editingFields = Math.max(0, pageCol.editingFields + (editing ? 1 : -1))
                                Component.onDestruction: if (editing) pageCol.editingFields = Math.max(0, pageCol.editingFields - 1)
                                MouseArea { anchors.fill: parent; enabled: !fld.editing; cursorShape: Qt.IBeamCursor; onClicked: fld.start() }
                              }
                            }
                            // key repeat test (Keyboard -> Typing): hold a key in the field; measures what apps really get
                            // (Wayland repeat_info sent by niri): delay = press -> first repeat, rate = repeats per second after it
                            Loader {
                              active: row.r.t === "repeattest"; visible: active; anchors.verticalCenter: parent.verticalCenter
                              sourceComponent: Row {
                                spacing: Math.round(10 * Theme.geo)
                                Text {
                                  property int delay: 0
                                  property real rate: 0
                                  id: rtOut
                                  anchors.verticalCenter: parent.verticalCenter
                                  text: delay ? delay + " MS · " + (rate ? Math.round(rate) : "…") + "/S" : ""
                                  color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody
                                }
                                Rectangle {
                                  width: Math.round(220 * Theme.geo); height: Math.round(24 * Theme.geo); radius: Theme.radiusInner; color: "transparent"
                                  border.width: 1; border.color: rtIn.activeFocus ? Theme.accent : Theme.line
                                  TextInput {
                                    id: rtIn
                                    property real t0: 0
                                    property real t1: 0
                                    property int n: 0
                                    anchors { fill: parent; leftMargin: Math.round(8 * Theme.geo); rightMargin: Math.round(8 * Theme.geo) }
                                    verticalAlignment: TextInput.AlignVCenter; clip: true
                                    color: Theme.text; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: Theme.tBody
                                    Keys.onPressed: e => {
                                      const now = Date.now();
                                      if (!e.isAutoRepeat) { t0 = now; t1 = 0; n = 0; if (length > 60) clear() }
                                      else if (!t1) { t1 = now; rtOut.delay = now - t0; rtOut.rate = 0 }
                                      else { n++; rtOut.rate = n * 1000 / (now - t1) }
                                    }
                                    Text { visible: !rtIn.text && !rtIn.activeFocus; anchors.verticalCenter: parent.verticalCenter
                                           text: "Type or hold a key…"; color: Theme.dim; font: rtIn.font }
                                  }
                                }
                              }
                            }
                            // live mic level: the peak monitor runs only while this row exists
                            Loader {
                              active: row.r.t === "meter"; visible: active; anchors.verticalCenter: parent.verticalCenter
                              sourceComponent: Item {
                                width: Math.round(220 * Theme.geo); height: Math.round(6 * Theme.geo)
                                PwNodePeakMonitor { id: mic; node: Audio.source; enabled: true }
                                DotMeter { anchors.verticalCenter: parent.verticalCenter; fit: parent.width; value: Math.min(1, mic.peak) }
                              }
                            }
                            // engine action row: its own buttons
                            Repeater {
                              model: row.r.t === "act" ? row.r.b : []
                              UiButton { required property var modelData; required property int index; focusedChip: row.kFoc && index === win.kBtn; text: modelData[0]; anchors.verticalCenter: parent.verticalCenter; onClicked: modelData[1]() }
                            }
                            // buttons (the last one "?" = Mac help ring)
                            Repeater {
                              model: row.r.t === "buttons" || row.r.t === "button" ? (row.r.b instanceof Array ? row.r.b : [row.r.b]) : []
                              UiButton { required property var modelData; text: modelData; anchors.verticalCenter: parent.verticalCenter }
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
        }
      }
      // pop-up values (one at a time), over the whole window
      // Back / Forward like a browser: mouse side buttons, and a two-finger horizontal swipe on the touchpad (fingers right = back).
      // Swipe = Chrome: an arrow bubble slides in from that edge and fills as the fingers travel; lifting them past the mark turns the page,
      // lifting earlier cancels; the page itself stays still. Takes only the side buttons and horizontal wheel: clicks, hover and vertical
      // scroll pass to the page under it.
      MouseArea {
        id: navGest
        anchors.fill: parent; z: 40
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onPressed: m => { if (m.button === Qt.BackButton) win.back(); else win.fwd() }
        property real acc: 0                  // horizontal travel of the current swipe, px (+ = back)
        property bool tracking: false
        property bool backSide: true          // which edge the bubble is on; kept while it slides out after the swipe
        readonly property real need: 160
        readonly property real p: Math.min(1, Math.abs(acc) / need)
        readonly property bool armed: p >= 1
        Timer {   // fingers lifted (the wheel went quiet): commit or cancel
          id: gestRest; interval: 160
          onTriggered: { if (navGest.armed) { if (navGest.acc > 0) win.back(); else win.fwd() } navGest.tracking = false; navGest.acc = 0 }
        }
        onWheel: w => {
          const dx = w.pixelDelta.x !== 0 ? w.pixelDelta.x : w.angleDelta.x / 4, dy = w.pixelDelta.y !== 0 ? w.pixelDelta.y : w.angleDelta.y / 4;
          if (!tracking && (Math.abs(dx) <= Math.abs(dy) || dx === 0 || (win.eng && win.eng.capturing !== "") || dropList.isOpen)) { w.accepted = false; return }
          gestRest.restart();
          const next = acc + dx;
          if (!(next > 0 ? win.canBack : win.at < win.hist.length - 1)) { acc = 0; tracking = false; return }   // nowhere to go that way
          tracking = true; acc = Math.max(-need * 1.3, Math.min(need * 1.3, next)); if (acc !== 0) backSide = acc > 0;
        }
        Rectangle {   // the arrow bubble at the edge the page would come from
          id: gestBub
          readonly property int size: Math.round(44 * Theme.geo)
          readonly property bool backSide: navGest.backSide
          width: size; height: size; radius: size / 2
          y: Math.round((navGest.height - size) / 2)
          x: backSide ? Math.round(-size + navGest.p * (size + 18)) : Math.round(navGest.width - navGest.p * (size + 18))
          visible: x > -size && x < navGest.width
          color: navGest.armed ? Theme.surface2 : Theme.surface
          border.width: 1; border.color: navGest.armed ? Theme.overlay1 : Theme.edge
          Behavior on x { enabled: !navGest.tracking; NumberAnimation { duration: Motion.dropClose; easing.type: Motion.type; easing.bezierCurve: Motion.curve } }
          Behavior on color { ColorAnimation { duration: Motion.fast } }
          Icon { anchors.centerIn: parent; name: gestBub.backSide ? "arrow-left" : "arrow-right"; font.pixelSize: Theme.tTitle2
                 color: Theme.text }
        }
      }
      UiDropList { id: dropList }
    }
  }
}

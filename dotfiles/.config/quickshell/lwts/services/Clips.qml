// "Roman clip that shi" engine (NVIDIA Instant Replay analogue, user 2026-12-01; D145; spec ~/Projects/LWTS/ai/highlights-spec.md).
// gpu-screen-recorder keeps the last clip_len seconds in RAM (replay mode). save() = SIGUSR1: gsr writes the clip into .buffer,
// prints its path; we move it to ~/Videos/Highlights/<game>/<date> <reason>.mp4, trim the folder to clip_limit GB and pop the plate.
// Capture = KMS (-w <monitor>): measured in Dota 2 ~2-3 % fps, no dialog; gsr-kms-server carries cap_sys_admin from the package.
// Runs while clip_on and (clip_desktop "Always record", default on, or a game is up via lwts-game; off 60 s after the game).
// Settings change while running -> restart (the buffer starts over). Keys: Alt+F10 save, Alt+Shift+F10 on / off (niri binds.kdl).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core
import "ClipEvents.js" as CE

Singleton {
  id: root
  signal saved(string path, string reason)
  signal toggled(bool on)

  readonly property bool enabled: Prefs.get("clip_on", false) === true
  // a game = Lite through lwts-game (every Steam game launches with it). NOT any fullscreen window: a fullscreen film started the buffer (2026-12-01)
  readonly property bool gameUp: Session.game
  property bool gameHold: false   // a game was up in the last 60 s (alt-tab must not drop the buffer)
  onGameUpChanged: if (gameUp) { gameHold = true; holdT.stop() } else { holdT.restart(); voiceT.restart() }
  Timer { id: holdT; interval: 60000; onTriggered: root.gameHold = root.gameUp }
  readonly property bool want: enabled && (Prefs.get("clip_desktop", true) === true || gameUp || gameHold)
  readonly property bool running: gsr.running
  property string monitor: ""
  property string reason: ""
  property string gameName: ""

  readonly property string home: Quickshell.env("HOME")
  readonly property string dir: home + "/Videos/Highlights"

  // presets (user 2026-12-02: fewer modes): 3 levels, CBR kbps at 60 fps (estimates), rows = output height class, columns = light / standard / high (pref key "max"; for editing, big files).
  // 1440p standard 40 Mbps ~ PS5 4K (~49) / Xbox 4K (~43) measured by users; 1080p light 16 ~ PS5 1080p (~20). Quality barely changes the FPS cost
  // (resolution x fps does), it only changes file size. Final bitrate capped at 100000.
  readonly property var kbpsTable: ({ 2160: [45000, 70000, 100000], 1440: [24000, 40000, 55000], 1080: [16000, 26000, 38000], 720: [8000, 13000, 20000] })
  function kbps(h) {
    const row = kbpsTable[h >= 2000 ? 2160 : h >= 1300 ? 1440 : h >= 900 ? 1080 : 720];
    const qp = String(Prefs.get("clip_quality", defQuality));
    const q = (qp === "light" || qp === "low" || qp === "medium") ? 0 : (qp === "max" || qp === "ultra") ? 2 : 1;   // old low/medium -> light, old ultra -> high, old high -> standard
    const fpsK = ({ "30": 0.6, "60": 1, "120": 1.6, "144": 1.8 })[String(Prefs.get("clip_fps", defFps))] || 1;
    const codecK = codec === "hevc" ? 0.7 : codec === "av1" ? 0.55 : 1;
    return Math.min(100000, Math.round(row[q] * fpsK * codecK));
  }
  // hardware (user 2026-12-02: the shell must fit any machine): codecs + vendor come from `gpu-screen-recorder --info`, defaults follow the GPU.
  // Intel (iGPU like the laptop's UHD 620; Arc cards also report intel, they just start light) = 1080p 30 fps Light; AMD / Nvidia = native 60 fps Standard.
  // Unverified: recording cost on the Intel iGPU (no measurement yet).
  property string gpuVendor: ""
  property var codecs: ["h264"]
  readonly property bool weakGpu: gpuVendor === "intel"
  readonly property string defQuality: weakGpu ? "light" : "standard"
  readonly property string defFps: weakGpu ? "30" : "60"
  readonly property string defRes: weakGpu ? "1080" : "auto"
  readonly property string codec: { const c = String(Prefs.get("clip_codec", "h264")); return codecs.indexOf(c) >= 0 ? c : "h264" }
  function parseInfo(t) {
    let sec = "", list = [];
    for (const ln of String(t).split("\n")) {
      const l = ln.trim();
      if (l.startsWith("section=")) { sec = l.slice(8); continue }
      if (sec === "gpu_info" && l.startsWith("vendor|")) gpuVendor = l.slice(7).trim();
      if (sec === "video_codecs" && ["h264", "hevc", "av1"].indexOf(l) >= 0) list.push(l);
    }
    codecs = list.length ? list : ["h264"];
  }
  Process { id: infoP; command: ["gpu-screen-recorder", "--info"]; running: true; stdout: StdioCollector { onStreamFinished: root.parseInfo(this.text) } }
  // Serein uses cpal, which names its PipeWire stream "cpal-pulseaudio-<PID>"
  readonly property string sereinAudio: {
    const ws = Compositor.windowList || [];
    for (const w of ws) {
      if (String(w.app_id || "") === "cz.viceverse.serein" && Number(w.pid) > 0) return "cpal-pulseaudio-" + w.pid;
    }
    return "";
  }
  readonly property var voiceApps: sereinAudio
    ? ["WEBRTC VoiceEngine", "Discord", "discord", "Vesktop", "vesktop", "WebCord", sereinAudio]
    : ["WEBRTC VoiceEngine", "Discord", "discord", "Vesktop", "vesktop", "WebCord"]
  // games whose PipeWire app name we know (gsr --list-application-audio), found by their window (app_id or title)
  readonly property string knownGame: {
    const ws = Compositor.windowList || [];
    for (const w of ws) {
      const id = String(w.app_id || ""), t = String(w.title || "");
      if (/^(steam_app_570|dota2?)$/i.test(id) || t === "Dota 2") return "dota2";
      if (/^(steam_app_730|cs2)$/i.test(id) || t === "Counter-Strike 2") return "cs2";
    }
    return "";
  }
  // capture output (user 2026-12-01: it recorded HDMI-A-1 while Dota ran on DP-2): the game's monitor, else the main one
  // (largest, i.e. DP-2), never "whatever had focus when the buffer started"
  readonly property string targetOutput: {
    const pick = String(Prefs.get("clip_monitor", "auto"));   // Settings > Clips > Picture > Monitor
    if (pick !== "auto" && Compositor.outputs[pick]) return pick;
    const ws = Compositor.windowList || [];
    for (const w of ws) {
      const id = String(w.app_id || ""), t = String(w.title || "");
      if (/^(steam_app_\d+|dota2?|cs2)$/i.test(id) || t === "Dota 2" || t === "Counter-Strike 2") {
        const sp = Compositor.workspaces.find(x => x.id === w.workspace_id);
        if (sp && sp.output) return sp.output;
      }
    }
    let best = "", area = -1;
    for (const n in Compositor.outputs) {
      const l = Compositor.outputs[n].logical, a = l ? l.width * l.height : 0;
      if (a > area) { area = a; best = n }
    }
    return best || "DP-2";
  }
  property string recGame: ""
  property double startedAt: 0   // gsr start: a young buffer holds less than clip_len (popup shows the real length)
  // for the popup card: manual (Alt+F10) or an event, who / K-D-A, length in s
  property bool lastManual: true
  property string lastWho: ""
  property int lastLen: 0   // knownGame when gsr started = what track 2 holds
  function args() {
    const mon = monitor || targetOutput;
    const o = Compositor.outputs[mon], natH = o && o.logical ? o.logical.height : 1440;
    const res = String(Prefs.get("clip_res", defRes));
    const wantH = res === "2160" ? 2160 : res === "1440" ? 1440 : res === "1080" ? 1080 : res === "720" ? 720 : natH;
    const outH = Math.min(wantH, natH);   // never upscale: 2160p on a 1440p monitor records 1440p (and the bitrate follows the real height)
    const scale = outH < natH ? ["-s", Math.round(outH * 16 / 9) + "x" + outH] : [];
    const micPref = String(Prefs.get("clip_mic", "default"));
    const mic = micPref === "default" ? "default_input" : micPref;
    const a = [];
    // clean system sound (user 2026-12-01: no EasyEffects processing in clips): EasyEffects moves every app into easyeffects_sink and
    // plays its processed result into the real output, so default_output = processed; easyeffects_sink's monitor = the apps, untouched
    const ee = Prefs.get("clip_clean", true) === true && Pipewire.nodes.values.some(n => n.name === "easyeffects_sink");
    const sys = ee ? "easyeffects_sink.monitor" : "default_output";
    if (Prefs.get("clip_tr_mix", true) === true) a.push("-a", sys + "|" + mic);
    // track 2 (user 2026-12-01): a known game = only that game ("Game"); otherwise every app except Discord ("Desktop").
    // The mic is not an app, so app-inverse leaves it out by itself; EasyEffects' own output is excluded (would double the sound);
    // Spotify too (user 2026-12-01: music only in track 1 'All').
    if (Prefs.get("clip_tr_game", true) === true)
      a.push("-a", knownGame ? "app:" + knownGame : voiceApps.concat(["easyeffects", "EasyEffects", "Spotify", "spotify"]).map(x => "app-inverse:" + x).join("|"));
    // friends: every Discord client we know the PipeWire app name of (official = "WEBRTC VoiceEngine")
    if (Prefs.get("clip_tr_voice", true) === true) a.push("-a", voiceApps.map(x => "app:" + x).join("|"));
    if (Prefs.get("clip_tr_mic", true) === true) a.push("-a", mic);
    return ["gpu-screen-recorder", "-w", mon, "-c", "mp4", "-k", codec,
            "-bm", "cbr", "-q", String(kbps(outH)), "-f", String(Prefs.get("clip_fps", defFps)), "-r", String(Prefs.get("clip_len", 30)),
            "-ac", "aac", "-ab", "160", "-cursor", "no", "-v", "no"].concat(scale).concat(a).concat(["-o", dir + "/.buffer"]);
  }

  Process {
    id: gsr
    command: root.args()
    stdout: SplitParser { onRead: line => { if (/\.mp4$/.test(line.trim())) root.store(line.trim()) } }
    onExited: (code, status) => { if (root.want) retryT.restart() }   // died (monitor gone, kms error): try again later
  }
  Timer { id: retryT; interval: 5000; onTriggered: if (root.want && !gsr.running) root.start() }
  function start() {
    if (gsr.running) return;
    monitor = targetOutput;
    Quickshell.execDetached(["mkdir", "-p", dir + "/.buffer"]);
    recGame = knownGame;
    startedAt = Date.now();
    gsr.command = args();
    gsr.running = true;
  }
  function stop() { if (gsr.running) gsr.signal(2) }   // SIGINT: clean exit, nothing saved
  onWantChanged: want ? start() : stop()
  Component.onCompleted: { gsiState.running = true; if (want) start() }
  // settings change: restart with the new command (debounced; only clip_* keys that shape the recording)
  readonly property string shape: [Prefs.get("clip_len", 30), Prefs.get("clip_quality", defQuality), codec, Prefs.get("clip_res", defRes),
    Prefs.get("clip_fps", defFps), Prefs.get("clip_mic", "default"), Prefs.get("clip_tr_mix", true), Prefs.get("clip_tr_game", true),
    Prefs.get("clip_tr_voice", true), Prefs.get("clip_tr_mic", true), Prefs.get("clip_clean", true), knownGame, targetOutput, sereinAudio].join("|")
  onShapeChanged: if (gsr.running) restartT.restart()
  Timer { id: restartT; interval: 1200; onTriggered: { root.stop(); startT.restart() } }
  Timer { id: startT; interval: 800; onTriggered: if (root.want) root.start() }

  property string titleOverride: ""
  property real lastTail: 0
  property string metaNote: ""
  property string metaWho: ""
  // folder for a manual clip (privacy: never the window title of a chat/browser/video app; games keep their title)
  function appName() {
    const w = Compositor.focusedWindow, id = w ? String(w.app_id || "").toLowerCase() : "";
    if (id.indexOf("steam_app_") === 0) return w.title ? String(w.title).replace(/[\/\\:*?"<>|]/g, "").trim().slice(0, 40) : "Game";
    if (/discord|vesktop|webcord|serein/.test(id)) return "Discord";
    if (/firefox|zen|chromium|brave/.test(id)) return "Browser";
    if (/mpv|vlc|celluloid/.test(id)) return "Video";
    return "Desktop";
  }
  function save(why, fullTitle, game) {   // game: the folder for auto clips (the event names its game; focus may be elsewhere)
    if (!gsr.running) { if (!game) toggled(false); return }   // auto events while not recording: silent (no popup)
    gameName = game || appName();
    reason = why || "Clip";
    titleOverride = fullTitle || "";
    lastManual = !game;
    lastWho = game === "Dota 2" && dota.hero ? dota.hero + " · " + dota.kda : "";
    lastLen = Math.min(Number(Prefs.get("clip_len", 30)), Math.round((Date.now() - startedAt) / 1000));
    lastTail = game ? Number(Prefs.get("clip_tail", 4)) : 0;   // auto clip: the moment is clip_tail before the end; Alt+F10 = the end
    // file properties (user 2026-12-01): what / who / score / time / match, readable in any player's "properties"
    if (game === "Dota 2") {
      const c = Math.max(0, dota.clock), mm = Math.floor(c / 60), ss = String(c % 60).padStart(2, "0");
      metaNote = ["Dota 2", dota.hero, reason, "K/D/A " + dota.kda, "Radiant " + dota.rad + " : " + dota.dire + " Dire" + (dota.team ? " (you: " + dota.team[0].toUpperCase() + dota.team.slice(1) + ")" : ""),
                  mm + ":" + ss + " game time", dota.match ? "match " + dota.match : ""].filter(x => x).join(" · ");
      metaWho = dota.hero;
    } else { metaNote = gameName + " · " + (game ? reason : "saved by Alt+F10"); metaWho = ""; }
    gsr.signal(10);   // SIGUSR1: save the replay
  }
  function toggle() { Prefs.set("clip_on", !enabled); toggled(!enabled) }

  // ---- Dota 2 auto clips (Valve Game State Integration; user ok 2026-12-01). <dota>/game/dota/cfg/gamestate_integration/
  // gamestate_integration_lwts.cfg makes the game POST its state to 127.0.0.1:3157 (token); ~/.local/bin/lwts-highlights
  // (Rust, std only) prints each accepted body as "GSI <json>". Needs the Steam launch option -gamestateintegration.
  readonly property string tokenFile: home + "/.local/state/lwts/gsi-token"
  // the Dota switch (Settings -> Roman clip that shi -> Auto clips): ~/.local/bin/lwts-gsi on|off|status dota
  property string dotaGsi: "?"   // on | off | partial | nogame
  Process { id: gsiState; command: [root.home + "/.local/bin/lwts-gsi", "status", "dota"]; stdout: StdioCollector { onStreamFinished: root.dotaGsi = this.text.trim() || "?" } }
  Process { id: gsiSet; onExited: gsiState.running = true }
  function setDotaGsi(on) { gsiSet.command = [home + "/.local/bin/lwts-gsi", on ? "on" : "off", "dota"]; gsiSet.running = true }
  Process {
    id: gsi
    running: root.enabled && Prefs.get("clip_auto", true) === true
    command: [root.home + "/.local/bin/lwts-highlights", "gsi", "3157", root.tokenFile]
    stdout: SplitParser { onRead: line => { if (line.startsWith("GSI ")) { try { root.onGsi(JSON.parse(line.slice(4))) } catch (e) { console.warn("clips gsi:", e) } } } }
  }
  property var dota: ({ match: "", kills: -1, deaths: -1, hero: "", hp: 100, kda: "", diff: 0 })
  // event logic is pure JS in ClipEvents.js (CE); here: one pending window per clip (score, best name, clutch suffix)
  property var evState: CE.newState()
  property int pendingScore: 0
  property int pendingCount: 0
  property int pendingBest: -1
  property string pendingName: ""
  property string pendingClutch: ""
  readonly property var heroNames: ({ nevermore: "Shadow Fiend", zuus: "Zeus", obsidian_destroyer: "Outworld Destroyer", wisp: "Io",
    skeleton_king: "Wraith King", rattletrap: "Clockwerk", furion: "Nature's Prophet", magnataur: "Magnus", treant: "Treant Protector",
    centaur: "Centaur Warrunner", shredder: "Timbersaw", life_stealer: "Lifestealer", doom_bringer: "Doom", windrunner: "Windranger",
    queenofpain: "Queen of Pain", necrolyte: "Necrophos", abyssal_underlord: "Underlord", vengefulspirit: "Vengeful Spirit",
    antimage: "Anti-Mage", keeper_of_the_light: "Keeper of the Light", drow_ranger: "Drow Ranger", night_stalker: "Night Stalker" })
  function heroName(n) {
    const k = String(n || "").replace(/^npc_dota_hero_/, "");
    return heroNames[k] || k.split("_").map(w => w ? w[0].toUpperCase() + w.slice(1) : w).join(" ");
  }
  property double gsiAt: 0   // last accepted game state (ms), for `ipc clips status`
  property string gsiWhat: ""
  // picky: low 15 / normal 30 / strict 50; a stomp (score gap >= 15) adds 25 (small moments are skipped)
  function pickThreshold() {
    const base = ({ low: 15, normal: 30, strict: 50 })[String(Prefs.get("clip_picky", "normal"))] || 30;
    return base + (Math.abs(dota.diff) >= 15 ? 25 : 0);
  }
  function groupOpts() {
    return { fight: Prefs.get("clip_ev_fight", true) === true, survive: Prefs.get("clip_ev_survive", true) === true,
             fails: Prefs.get("clip_ev_fails", true) === true, items: Prefs.get("clip_ev_items", true) === true,
             match: Prefs.get("clip_ev_match", true) === true };
  }
  function onGsi(j) {
    const pl = j.player || {}, he = j.hero || {}, mp = j.map || {};
    gsiAt = Date.now(); gsiWhat = (mp.game_state || "menu") + " " + (he.name || "-") + " k" + (pl.kills !== undefined ? pl.kills : "-");
    const gs = String(mp.game_state || "");
    dotaInMatch = gs !== "" && gs !== "DOTA_GAMERULES_STATE_POST_GAME" && gs !== "DOTA_GAMERULES_STATE_DISCONNECT";
    if (!pl || pl.kills === undefined) return;
    if (Prefs.get("clip_auto", true) !== true) return;
    const r = CE.step(evState, j, Date.now(), groupOpts());
    evState = r.state;
    let win = false;
    for (const e of r.events) {
      if (e.id === "clutch") pendingClutch = e.name;
      if (e.id === "victory") win = true;
      pendingScore = Math.max(pendingScore, e.score) + (pendingCount ? 10 : 0);
      pendingCount++;
      if (e.id !== "clutch" && e.score >= pendingBest) { pendingBest = e.score; pendingName = e.name; }
    }
    const match = String(mp.matchid || "");
    const kda = pl.kills + "-" + pl.deaths + "-" + pl.assists;
    const hero = heroName(he.name), hp = he.health_percent !== undefined ? he.health_percent : 100;
    dota = { match, kills: pl.kills, deaths: pl.deaths, hero, hp, kda, diff: Number(mp.radiant_score || 0) - Number(mp.dire_score || 0),
             rad: Number(mp.radiant_score || 0), dire: Number(mp.dire_score || 0), clock: Number(mp.clock_time || 0), team: String(pl.team_name || "") };
    if (r.events.length) tailT.restart();   // wait the tail; another event restarts it
    if (win) flush(true);                   // victory: save at once
  }
  function flush(force) {
    if (pendingCount === 0) return;
    const ev = pendingName + (pendingClutch ? " " + pendingClutch : ""), sc = pendingScore;
    pendingScore = 0; pendingCount = 0; pendingBest = -1; pendingName = ""; pendingClutch = "";
    if (!force && sc < pickThreshold()) return;
    save(ev, (dota.hero || "Dota 2") + " · " + ev + " · " + dota.kda, "Dota 2");
  }
  Timer {
    id: tailT
    interval: Number(Prefs.get("clip_tail", 4)) * 1000
    onTriggered: root.flush(false)
  }
  // the saved file -> ~/Videos/Highlights/<game>/<YYYY-MM>/<game> · <reason> (<len> s).mp4 (user 2026-12-01: names must say what
  // the clip is), remuxed with a title + track names (All / Game / Discord / Microphone, user) and faststart; then the folder is
  // trimmed to clip_limit GB, oldest first (lwts-clip-store)
  // ---- "Name by your voice" (user 2026-12-01): whisper.cpp hears track 4 around the moment after the match / game, never during one
  readonly property bool voiceOn: Prefs.get("clip_voice_names", false) === true
  readonly property string voiceQueue: home + "/.local/state/lwts/clip-voice-queue"
  property bool dotaInMatch: false
  onDotaInMatchChanged: if (!dotaInMatch) voiceT.restart()
  Timer {
    id: voiceT; interval: 20000
    onTriggered: {
      const free = !root.gameUp || (!root.dotaInMatch && Date.now() - root.gsiAt < 120000);
      if (free && !voiceP.running) voiceP.running = true;
    }
  }
  Process { id: voiceP; command: ["nice", "-n", "19", "ionice", "-c", "3", "flock", "-n", root.home + "/.local/state/lwts/clip-voice.lock", root.home + "/.local/bin/lwts-clip-voice"] }   // background: lowest priority, 2 threads (user: slower is fine)
  function store(path) {
    // names (user 2026-12-01): games without integration = "<game> · Clip <n> (<len> s)", n counts up inside the month folder;
    // Dota 2 (GSI, next step) = "<hero> · <event> · <K-D-A> (<len> s)", CS2 = "<map> · <event> · <weapon> · R<round> <score>"
    const game = gameName || "Desktop", why = reason === "Clip" || !reason ? "Clip {n}" : reason;
    const title = (titleOverride || (game + " · " + why)) + " ({len} s)";
    titleOverride = "";   // {len} = the real length, {n} = first free number (lwts-clip-store)
    // month folders inside the game's folder (user 2026-12-01: no date in the name, sort by month instead); a taken name gets " 2", " 3"...
    const d = new Date(), month = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0");
    const dest = dir + "/" + game + "/" + month + "/" + title + ".mp4";
    const labels = [["clip_tr_mix", "All"], ["clip_tr_game", recGame ? "Game" : "Desktop"], ["clip_tr_voice", "Discord"], ["clip_tr_mic", "Microphone"]]
      .filter(t => Prefs.get(t[0], true) === true).map(t => t[1]);
    // "Name by your voice": lwts-clip-store queues the clip, lwts-clip-voice renames it after the match / game (needs track 4)
    const mic = labels.indexOf("Microphone");
    const voice = voiceOn && mic >= 0 ? ["LWTS_VOICE_Q=" + voiceQueue, "LWTS_VOICE_MIC=" + mic, "LWTS_VOICE_TAIL=" + lastTail, "LWTS_VOICE_WHY=" + why] : [];
    const env = ["env", "LWTS_META_COMMENT=" + metaNote, "LWTS_META_ALBUM=" + game, "LWTS_META_ARTIST=" + metaWho, "LWTS_META_DATE=" + d.toISOString()].concat(voice);
    Quickshell.execDetached(env.concat([home + "/.local/bin/lwts-clip-store", path, dest, String(Number(Prefs.get("clip_limit", "10")) || 0), dir, title]).concat(labels));
    if (voice.length) voiceT.restart();
    saved(dest, why);
  }
}

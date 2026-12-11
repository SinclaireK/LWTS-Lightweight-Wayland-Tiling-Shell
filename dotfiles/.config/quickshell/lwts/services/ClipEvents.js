.pragma library
// Dota 2 clip events from Game State Integration packets (pure logic, no QML). Time is passed in (ms).
// step(state, pkt, now, opt) -> { state, events: [{ id, name, score, group }] }. Missing fields never throw.
// Plain deaths are never events (user 2026-12-01: only funny fails).

var GROUP = {
  multi: "fight", clutch: "fight", teamfight: "fight", firstblood: "fight", streak: "fight", cc_kill: "fight",
  escape: "survive", cc_escape: "survive", smoke: "survive",
  oneshot: "fails", shutdown: "fails", redeath: "fails", greedy: "fails",
  aegis: "items", buyback: "items", ult: "items",
  victory: "match", comeback: "match"
};

var MULTI = [["Kill", 15], ["Double kill", 35], ["Triple kill", 60], ["Ultra kill", 80], ["Rampage", 100]];
var STREAKS = [[10, "Beyond godlike", 80], [7, "Wicked sick", 60], [5, "Mega kill", 40], [3, "Killing spree", 20]];
var ITEM_EVENTS = { item_aegis: ["Aegis", 30], item_cheese: ["Cheese", 25], item_refresher_shard: ["Refresher shard", 25] };
var FAR_PAST = -1e15;

function num(x, d) {
  var v = Number(x);
  return (x === undefined || x === null || x === "" || !isFinite(v)) ? (d || 0) : v;
}

function newState() {
  return {
    match: null, kills: 0, deaths: 0, ks: 0, radS: 0, dirS: 0, alive: true, aliveSince: FAR_PAST,
    stunned: false, hexed: false, smoked: false, streak: 0, buyback: 0, team: "radiant",
    items: {}, ult: {}, ultAt: {}, chain: [], lastKill: FAR_PAST, ksLog: [], streakDone: {},
    lowOn: false, lowAt: 0, lowMin: 100, ccLow: false, ccAt: 0, smokeOff: FAR_PAST,
    highHpAt: FAR_PAST, buybackAt: FAR_PAST, enemyLead: 0, victory: false, deathNo: 0, deathAt: FAR_PAST
  };
}

function step(state, pkt, now, opt) {
  var p = pkt || {}, pl = p.player || {}, he = p.hero || {}, mp = p.map || {};
  var its = p.items || {}, abil = p.abilities || {};
  if (pl.kills === undefined || pl.kills === null) return { state: state, events: [] };

  var match = String(mp.matchid || "");
  var fresh = !state || state.match !== match;
  var s = fresh ? newState() : state;
  s.match = match;

  var kills = num(pl.kills), deaths = num(pl.deaths), assists = num(pl.assists);
  var alive = he.alive === undefined ? true : !!he.alive;
  var hp = num(he.health_percent, 100);
  var stunned = !!he.stunned, hexed = !!he.hexed, smoked = !!he.smoked;
  var streak = num(pl.kill_streak), buyback = num(he.buyback_cooldown);
  var radS = num(mp.radiant_score), dirS = num(mp.dire_score);
  var team = pl.team_name === "dire" ? "dire" : pl.team_name === "radiant" ? "radiant" : s.team;
  var ks = kills + assists;

  var items = {};
  Object.keys(its).forEach(function (k) {
    var it = its[k];
    if (/^(slot|stash)\d+$/.test(k) && it && it.name && it.name !== "empty") items[it.name] = true;
  });
  var ult = {};
  Object.keys(abil).forEach(function (k) {
    var a = abil[k];
    if (a && a.ultimate) ult[a.name] = num(a.cooldown);
  });

  var ours = team === "dire" ? dirS : radS, theirs = team === "dire" ? radS : dirS;
  var lead = theirs - ours;

  var ev = [];
  function add(id, name, score) { ev.push({ id: id, name: name, score: score, group: GROUP[id] }); }

  if (!fresh) {
    var kd = kills - s.kills;
    var killed = kd > 0;
    // one death often arrives as two packets (alive false, then deaths + 1, either order): count it once
    var died = false;
    if (deaths > s.deathNo) { died = now - s.deathAt > 3000 || deaths > s.deathNo + 1; s.deathNo = deaths; }
    else if (s.alive && !alive && now - s.deathAt > 3000) { died = true; s.deathNo = deaths + 1; }
    if (died) s.deathAt = now;
    var scoreBefore = s.radS + s.dirS;

    // cooldown / buyback / smoke transitions first, so the same packet can count
    Object.keys(ult).forEach(function (n) {
      if ((s.ult[n] || 0) === 0 && ult[n] > 0) s.ultAt[n] = now;
    });
    if (s.buyback === 0 && buyback > 0) s.buybackAt = now;
    if (s.smoked && !smoked) s.smokeOff = now;

    // new items (aegis / cheese / shard)
    Object.keys(items).forEach(function (n) {
      if (!s.items[n] && ITEM_EVENTS[n]) add("aegis", ITEM_EVENTS[n][0], ITEM_EVENTS[n][1]);
    });

    // kills: chain, clutch, first blood, cc, smoke gank, buyback, ultimate
    if (killed) {
      for (var i = 0; i < kd; i++) {
        s.chain = (s.chain.length && now - s.lastKill <= 18000) ? s.chain.concat([now]) : [now];
        s.lastKill = now;
      }
      var n = s.chain.length;
      var m = MULTI[Math.min(n, 5) - 1];
      add("multi", m[0], m[1]);
      if (hp > 0 && hp < 25) add("clutch", "at " + hp + "% HP", 25);
      if (scoreBefore === 0) add("firstblood", "First blood", 30);
      if (stunned || hexed) add("cc_kill", "Kill while stunned", 45);
      if (now - s.smokeOff <= 15000) { add("smoke", "Smoke gank", 35); s.smokeOff = FAR_PAST; }
      if (now - s.buybackAt <= 30000) { add("buyback", "Buyback and kill", 45); s.buybackAt = FAR_PAST; }
      Object.keys(s.ultAt).forEach(function (un) {
        if (now - s.ultAt[un] <= 5000) {
          add("ult", "Ultimate and kill", n >= 2 ? 55 : 35);
          delete s.ultAt[un];
        }
      });
    }

    // teamfight: 3+ kills+assists within 10 s
    if (ks > s.ks) s.ksLog.push({ t: now, n: ks - s.ks });
    s.ksLog = s.ksLog.filter(function (e) { return now - e.t <= 10000; });
    var tot = 0;
    s.ksLog.forEach(function (e) { tot += e.n; });
    if (tot >= 3) { add("teamfight", "Teamfight", 40); s.ksLog = []; }

    // kill streak: highest newly reached threshold, each once per life
    for (var j = 0; j < STREAKS.length; j++) {
      var st = STREAKS[j];
      if (streak >= st[0]) {
        if (!s.streakDone[st[0]]) add("streak", st[1], st[2]);
        for (var q = j; q < STREAKS.length; q++) s.streakDone[STREAKS[q][0]] = true;
        break;
      }
    }

    // deaths: only funny fails
    if (died) {
      if (now - s.highHpAt <= 2000) add("oneshot", "One-shot", 45);
      if (s.streak >= 5) add("shutdown", "Shut down on a " + s.streak + "-kill streak", 40);
      if (now - s.aliveSince < 20000) add("redeath", "Died again", 35);
      if (s.chain.length >= 2 && now - s.lastKill < 10000) add("greedy", "Multi-kill and died", 50);
      s.streakDone = {}; s.lowOn = false; s.ccLow = false; s.chain = []; s.ksLog = [];
    }

    // survival
    if (!alive) {
      s.lowOn = false; s.ccLow = false;
    } else {
      if (!s.alive) s.aliveSince = now;
      if (!s.lowOn && hp < 10) {
        s.lowOn = true; s.lowAt = now; s.lowMin = hp;
      } else if (s.lowOn) {
        if (now - s.lowAt > 20000) s.lowOn = false;
        else if (hp >= 35) { add("escape", "Escaped at " + s.lowMin + "% HP", 50); s.lowOn = false; }
        else if (hp < s.lowMin) s.lowMin = hp;
      }
      if (!s.ccLow && (stunned || hexed) && hp < 30) {
        s.ccLow = true; s.ccAt = now;
      } else if (s.ccLow) {
        if (now - s.ccAt > 15000) s.ccLow = false;
        else if (hp >= 35) { add("cc_escape", "Escaped the stun", 55); s.ccLow = false; }
      }
    }

    // victory and comeback (enemy led by 15+ at some point)
    if (lead > s.enemyLead) s.enemyLead = lead;
    if (!s.victory && team && mp.win_team === team) {
      s.victory = true;
      add("victory", "Victory", 60);
      if (s.enemyLead >= 15) add("comeback", "Comeback victory", 90);
    }
  }

  if (fresh) {   // seed: a reload mid-match must not replay the current streak / deaths
    s.deathNo = deaths;
    for (var f = 0; f < STREAKS.length; f++) if (streak >= STREAKS[f][0]) s.streakDone[STREAKS[f][0]] = true;
  }
  // store the previous values for the next packet
  if (alive && hp >= 80) s.highHpAt = now;
  s.kills = kills; s.deaths = deaths; s.ks = ks; s.radS = radS; s.dirS = dirS;
  s.alive = alive; s.stunned = stunned; s.hexed = hexed; s.smoked = smoked;
  s.streak = streak; s.buyback = buyback; s.team = team; s.items = items; s.ult = ult;

  var out = ev.filter(function (e) { return !opt || opt[e.group] !== false; });
  return { state: s, events: out };
}

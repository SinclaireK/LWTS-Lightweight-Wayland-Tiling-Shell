// The Style tab of the personalization drawer (launcher/Picker.qml): four sections in two columns (Colour + Wallpaper | Shape + Glass).
// Every change is live and saved at once (like Settings). Keys come from the picker (`key(e)`): up / down walk the rows in reading order,
// left / right change the value of the row. Row types: seg (segmented), time (HH:MM stepper), sld (slider), tog (On/Off + strength slider below).
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: pr
  property var host: null   // the picker (Dots: its setDots writes then re-renders)
  property int sel: 0
  // Settings > Wallpaper > Style uses the same rows: `single` = one column, `skip` = section titles left out (Wallpaper: its rows are on the
  // page above), `cursorOn` = the row highlight follows the keys only while the Settings cursor is on this view, `edgeOut` = Up on the first /
  // Down on the last row is not taken (the window moves on)
  property bool single: false
  property var skip: []
  property bool cursorOn: true
  property bool edgeOut: false

  readonly property var onOff: [["on", "On"], ["off", "Off"]]
  readonly property var tones: [["-0.24", "Muted"], ["0", "Normal"], ["0.15", "Vivid"]]
  function near(list, v) { let b = list[0][0], d = 1e9; for (const o of list) { const x = Math.abs(Number(o[0]) - Number(v)); if (x < d) { d = x; b = o[0] } } return b }
  function pad(n) { return (n < 10 ? "0" : "") + n }
  function minutes(t) { const m = /^(\d+):(\d+)$/.exec(String(t)); return m ? Number(m[1]) * 60 + Number(m[2]) : 0 }
  function stepTime(key, def, d) { const m = (minutes(Prefs.get(key, def)) + d * 30 + 1440) % 1440; Look.oldSet(key, pad(Math.floor(m / 60)) + ":" + pad(m % 60)) }

  // Glass: ONE knob for transparency + blur. On/Off switches it, the strength (0-100) moves the panels' opacity and the blur level together.
  function glassOn() { return Prefs.transparency !== "solid" && Prefs.get("blur", "normal") !== "off" }
  function applyGlass(p) {
    const f = p / 100, mix = (a, b) => Math.round((a + (b - a) * f) * 100) / 100;
    Prefs.setMany({ transparency: "glass", glass_pct: p, blur: p < 34 ? "light" : p < 67 ? "normal" : "strong",
                    opacity_l0: mix(0.92, 0.60), opacity_l1: mix(0.78, 0.35), opacity_l2: mix(0.90, 0.55) });
    NiriConf.apply();
  }
  function setGlassOn(on) {
    if (on) applyGlass(Number(Prefs.get("glass_pct", 100)));
    else { Prefs.setMany({ transparency: "solid", blur: "off", opacity_l0: 1, opacity_l1: 1, opacity_l2: 1 }); NiriConf.apply() }
  }

  readonly property var sections: [
    { title: "Colour", col: 0, rows: [
      { t: "seg", label: "Mode", opts: [["dark", "Dark"], ["light", "Light"]], get: () => Session.dark ? "dark" : "light",
        set: v => { if ((v === "dark") !== Session.dark) Session.toggleDark() } },
      { t: "seg", label: "Schedule", opts: [["manual", "Manual"], ["sun", "Sunset"], ["time", "Own time"]], get: () => Prefs.get("darkmode_mode", "manual"),
        set: v => Look.oldSet("darkmode_mode", v) },
      { t: "time", label: "Dark at", key: "darkmode_night", def: "20:00", live: () => Prefs.get("darkmode_mode", "manual") === "time" },
      { t: "time", label: "Light at", key: "darkmode_day", def: "07:00", live: () => Prefs.get("darkmode_mode", "manual") === "time" }
    ] },
    { title: "Wallpaper", col: 0, rows: [
      { t: "seg", label: "Tint", opts: [["off", "Off"], ["soft", "Soft"], ["full", "Full"]], get: () => Prefs.get("recolor", "off"), set: v => Look.setRecolor(v) },
      { t: "seg", label: "Dim", opts: [["off", "Off"], ["light", "Low"], ["strong", "High"]], get: () => Prefs.get("wall_dim", "off"), set: v => Look.setDim(v) },
      { t: "seg", label: "Dots", opts: onOff, get: () => Prefs.get("wallpaper_dots", true) !== false ? "on" : "off",   // baked into the picture by theme.py: setDim re-renders it
        set: v => host.setDots(v) }
    ] },
    { title: "Shape", col: 1, rows: [
      { t: "seg", label: "Rounding", opts: onOff, get: () => Prefs.roundingPreset === "square" ? "off" : "on",
        set: v => { Prefs.set("rounding_preset", v === "on" ? "soft" : "square"); NiriConf.apply() } },
      { t: "sld", label: "Window gaps", from: 0, to: 24, unit: "px", val: () => Prefs.gapsPx[0], move: v => { Prefs.set("gap_px", Math.round(v)); NiriConf.apply() } },
      { t: "sld", label: "Bar gap", from: 0, to: 24, unit: "px", val: () => Prefs.gapsPx[1], move: v => Prefs.set("bar_gap_px", Math.round(v)) },
      { t: "seg", label: "Border", opts: [["1", "1 px"], ["2", "2 px"], ["3", "3 px"], ["4", "4 px"]], get: () => String(Math.max(1, Math.min(4, Number(Prefs.get("border_width", 2))))),
        set: v => { Prefs.set("border_width", Number(v)); NiriConf.apply() } }
    ] },
    { title: "Glass", col: 1, rows: [
      { t: "tog", label: "Glass", on: () => glassOn(), setOn: v => setGlassOn(v), from: 0, to: 100, unit: "%",
        val: () => Number(Prefs.get("glass_pct", 100)), move: v => applyGlass(Math.round(v)) },
      { t: "seg", label: "Tone", opts: tones, get: () => near(tones, Prefs.get("blur_vibrancy", 0)), set: v => { Prefs.set("blur_vibrancy", Number(v)); NiriConf.apply() } },
      { t: "tog", label: "Shadows", on: () => Prefs.get("win_shadow", "on") !== "off", setOn: v => { Prefs.set("win_shadow", v ? "on" : "off"); NiriConf.apply() },
        from: 0, to: 100, unit: "%", val: () => Number(Prefs.get("shadow_pct", 65)), move: v => { Prefs.set("shadow_pct", Math.round(v)); NiriConf.apply() } }
    ] }
  ]
  // reading order: the left column first, then the right one
  readonly property var secs: sections.filter(s => skip.indexOf(s.title) < 0)
  readonly property var flat: [].concat(...secs.filter(s => s.col === 0).map(s => s.rows), ...secs.filter(s => s.col === 1).map(s => s.rows))
  implicitHeight: cols.implicitHeight + Math.round(12 * Theme.geo)

  function change(r, d) {
    if (r.t === "seg") {
      const i = Math.max(0, r.opts.findIndex(o => String(o[0]) === String(r.get())));
      const n = Math.max(0, Math.min(r.opts.length - 1, i + d));
      if (n !== i) r.set(r.opts[n][0]);
    } else if (r.t === "time") stepTime(r.key, r.def, d);
    else if (r.t === "sld") r.move(Math.max(r.from, Math.min(r.to, r.val() + d)));
    else if (r.t === "tog") { if (r.on()) r.move(Math.max(r.from, Math.min(r.to, r.val() + d * 5))) }
  }
  function key(e) {
    const r = flat[sel], k = e.key;
    if (edgeOut && ((k === Qt.Key_Up && sel === 0) || (k === Qt.Key_Down && sel === flat.length - 1))) return false;
    if (k === Qt.Key_Down) sel = Math.min(flat.length - 1, sel + 1);
    else if (k === Qt.Key_Up) sel = Math.max(0, sel - 1);
    else if (k === Qt.Key_Left) change(r, -1);
    else if (k === Qt.Key_Right) change(r, 1);
    else if ((k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) {
      if (r.t === "tog") r.setOn(!r.on());
      else if (r.t === "seg") r.set(r.opts[(Math.max(0, r.opts.findIndex(o => String(o[0]) === String(r.get()))) + 1) % r.opts.length][0]);
    }
    else return false;
    return true;
  }

  Row {
    id: cols
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Math.round(24 * Theme.geo)
    width: Math.min(parent.width, Math.round(960 * Theme.geo))
    Repeater {
      model: pr.single ? [0] : [0, 1]
      Column {
        id: colm
        required property int modelData
        readonly property int column: modelData
        width: pr.single ? Math.min(pr.width, Math.round(960 * Theme.geo)) : (Math.min(pr.width, Math.round(960 * Theme.geo)) - Math.round(24 * Theme.geo)) / 2
        spacing: 2
        Repeater {
          model: pr.single ? pr.secs.filter(s => s.col === 0).concat(pr.secs.filter(s => s.col === 1)) : pr.secs.filter(s => s.col === colm.column)
          Column {
            id: sec
            required property var modelData
            width: colm.width
            spacing: 2
            Item {
              width: parent.width; height: Math.round(24 * Theme.geo)
              UiCaption { id: cap; x: 14; anchors.verticalCenter: parent.verticalCenter; text: sec.modelData.title }
              UiDotLine { anchors.verticalCenter: parent.verticalCenter; x: cap.x + cap.width + 8; width: Math.max(0, parent.width - x - Math.round(6 * Theme.geo)) }
            }
            Repeater {
              model: sec.modelData.rows
              Item {
                id: line
                required property var modelData
                readonly property var r: modelData
                readonly property int i: pr.flat.indexOf(r)
                readonly property bool live: r.live ? r.live() : true
                readonly property bool isTog: r.t === "tog"
                width: sec.width; height: Math.round(36 * Theme.geo)
                opacity: live ? 1 : 0.4
                Rectangle { anchors.fill: parent; radius: Theme.radiusInner; color: Theme.fillHover; opacity: pr.cursorOn && pr.sel === line.i ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: pr.sel = line.i }
                Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: line.r.label; color: Theme.dim
                       font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }
                UiSegmented {   // seg: the options; tog: On / Off
                  id: tseg
                  visible: line.r.t === "seg" || line.isTog
                  anchors.right: parent.right; anchors.rightMargin: Math.round(12 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                  options: line.isTog ? pr.onOff : (line.r.opts || []); current: line.isTog ? (line.r.on() ? "on" : "off") : (line.r.get ? line.r.get() : "")
                  onPicked: id => { pr.sel = line.i; if (line.isTog) line.r.setOn(id === "on"); else line.r.set(id) }
                }
                Row {   // time: ‹ 20:00 ›
                  visible: line.r.t === "time"
                  anchors.right: parent.right; anchors.rightMargin: Math.round(12 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                  spacing: Math.round(6 * Theme.geo)
                  Text { text: "‹"; color: Theme.dim; font.pixelSize: Theme.tTitle2; anchors.verticalCenter: parent.verticalCenter
                         MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: line.live; onClicked: { pr.sel = line.i; pr.stepTime(line.r.key, line.r.def, -1) } } }
                  Text { text: String(Prefs.get(line.r.key || "darkmode_night", line.r.def || "00:00")); color: Theme.text; width: Math.round(52 * Theme.geo); horizontalAlignment: Text.AlignHCenter
                         font.family: Theme.label; font.pixelSize: Theme.tBody; anchors.verticalCenter: parent.verticalCenter }
                  Text { text: "›"; color: Theme.dim; font.pixelSize: Theme.tTitle2; anchors.verticalCenter: parent.verticalCenter
                         MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: line.live; onClicked: { pr.sel = line.i; pr.stepTime(line.r.key, line.r.def, 1) } } }
                }
                KnoblessSlider {   // sld / tog: right of the label, same start in every row; a toggle row ends it before the On / Off, dimmed while Off
                  visible: line.r.t === "sld" || line.isTog
                  x: 100; width: parent.width - Math.round(200 * Theme.geo)   // the same track in every row (a toggle row ends it before the On / Off), so the numbers line up
                  anchors.verticalCenter: parent.verticalCenter
                  opacity: line.isTog && !line.r.on() ? 0.35 : 1
                  enabled: !line.isTog || line.r.on()
                  from: line.r.from || 0; to: line.r.to || 1; stepSize: 1; unit: line.r.unit || ""
                  value: line.r.val ? line.r.val() : 0
                  onMoved: v => { pr.sel = line.i; line.r.move(v) }
                }
              }
            }
          }
        }
      }
    }
  }
}

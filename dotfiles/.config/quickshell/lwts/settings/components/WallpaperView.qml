// Wallpaper page, the live parts (Settings window, Mac Wallpaper pane x Nothing look). One file, three parts (`part`):
//   "hero"   ONE card (DeskMock.qml per monitor): the drawn wallpaper, the bar, the drawer holding the theme family card (dark | light, the mode
//            on screen framed), names + Dark | Light on a strip; with Separate displays every monitor in its real place, the picked one has the drawer
//   "tools"  launcher/WallTools.qml: monitor (All | DP-2 | ...), Reel | Grid, Add…, Folder (shared with the desktop drawer)
//   "style"  launcher/PersonalRows.qml (the drawer's Style tab) in one column, without its Wallpaper section: sub-page Wallpaper > Style
//   "pick"   launcher/Picker.qml itself (`inWindow`): Wallpapers | Themes, the reel; one click / Enter applies (user 2026-12-08: "only adapt
//            the drawer", no second implementation). The theme chips and the paged grid that were here (2026-12-08 noon) are gone.
// Previews decode only while this page is open (the Loader of the row dies with the page) at thumbnail size (sourceSize).
// Keys (Settings key cursor -> key(k)): tools / pick: Left / Right move, Enter / Space act.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
import qs.widgets
import "../../launcher"

Item {
  id: v
  property string part: "grid"
  property bool keyOn: false            // the Settings key cursor is on this row
  property int cur: -1                  // key cursor inside (theme / thumbnail index)
  readonly property real sc: Theme.scale
  implicitHeight: part === "stylehero" ? stScr.height + 4 : part === "hero" ? heroBox.height : part === "tools" ? (toolsL.item ? toolsL.item.implicitHeight : 24) : part === "style" ? (styleL.item ? styleL.item.implicitHeight : 200) : pickL.item ? pickL.item.implicitHeight : 160

  function key(k) {
    if (part === "hero") {   // Left / Right / Enter: dark <-> light
      const go = k === Qt.Key_Left ? "dark" : k === Qt.Key_Right ? "light" : (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) ? (Session.dark ? "light" : "dark") : "";
      if (!go) return false; setMode(go); return true;
    }
    if (part === "tools") return toolsL.item ? toolsL.item.key(k) : false;
    if (part === "pick") return pickL.item ? pickL.item.handleKey({ key: k, modifiers: 0 }) : false;
    if (part === "style") return styleL.item ? styleL.item.key({ key: k, modifiers: 0 }) : false;
    return false;
  }
  readonly property string tgt: Wallpaper.targetOk
  Loader { id: toolsL; active: v.part === "tools"; width: v.width; sourceComponent: WallTools { keyOn: v.keyOn } }
  HoverHandler { id: hov }
  Loader { id: styleL; active: v.part === "style"; width: v.width
           sourceComponent: PersonalRows { single: v.width < 760; skip: ["Wallpaper"]; edgeOut: true; cursorOn: v.keyOn || hov.hovered } }
  Loader { id: pickL; active: v.part === "pick"; width: v.width
           sourceComponent: Picker { inWindow: true; Component.onCompleted: start("wallpaper") } }

  // ---- hero: the monitor in miniature ----
  readonly property var outInfo: { const o = v.tgt ? Compositor.outputs[v.tgt] : Compositor.outputs[Wallpaper.outputNames[0] || ""]; return o && o.logical ? o.logical : null }
  readonly property real aspect: outInfo && outInfo.width > 0 ? outInfo.height / outInfo.width : 9 / 16
  function setMode(m) { if ((m === "dark") !== Session.dark) Session.toggleDark() }   // as the Style tab's Mode row (PersonalRows)
  readonly property var pal: Look.palettes.find(p => p.id === Look.currentPalette) || null
  readonly property var fam: {   // the family of the current theme: [dark, light] (one theme when it has no pair)
    if (!pal) return null;
    const pr = Look.pairs.find(x => x.includes(pal.id)), mate = pr ? Look.palettes.find(q => q.id === (pr[0] === pal.id ? pr[1] : pr[0])) : null;
    const pals = mate ? (Look.isDark(pal) ? [pal, mate] : [mate, pal]) : [pal];
    return { label: pal.label.replace(/ (Dark|Light)$/, ""), pals: pals };
  }
  // ONE card (user 2026-12-08 "everything in one card"): the monitor in its aspect with the drawn wallpaper, the bar, and the drawer hanging
  // from it holding the theme family card (dark | light, the mode on screen framed); the names on a glass strip at the bottom
  Item {
    id: heroBox
    visible: v.part === "hero"; width: v.width; height: visible ? card.height + Math.round(4 * Theme.geo) : 0
    // Separate displays on: every monitor in the card, laid out as niri places them (logical x / y), each with its own wallpaper; the
    // picked one carries the drawer with the theme and the white outline + red dot; a click picks a monitor. Off: one monitor, full card.
    readonly property var mons: Wallpaper.perOutput ? Wallpaper.outputNames.map(n => ({ n: n, l: (Compositor.outputs[n] || {}).logical || { x: 0, y: 0, width: 1920, height: Math.round(1080 * Theme.geo) } })) : []
    readonly property var box: { if (!mons.length) return null; let a = 1e9, b = 1e9, c = -1e9, d = -1e9;
                                 for (const m of mons) { a = Math.min(a, m.l.x); b = Math.min(b, m.l.y); c = Math.max(c, m.l.x + m.l.width); d = Math.max(d, m.l.y + m.l.height) }
                                 return { x: a, y: b, w: c - a, h: d - b } }
    readonly property real cw: Math.round(Math.min(v.width, 560 * v.sc))
    readonly property real k: box ? Math.min((cw - 24) / box.w, cw * 0.42 / box.h) : 1
    Rectangle {
      id: card
      anchors.horizontalCenter: parent.horizontalCenter
      width: heroBox.cw; height: heroBox.box ? heroBox.box.h * heroBox.k + Math.round(24 * Theme.geo) + Math.round(42 * Theme.geo) : Math.round(width * v.aspect)
      radius: Theme.radiusCard; color: heroBox.box ? Theme.fill : "transparent"; border.width: heroBox.box ? 1 : 0; border.color: Theme.edge
      DeskMock {   // one monitor = the whole card
        visible: !heroBox.box; anchors.fill: parent
        src: Wallpaper.shownFor(v.tgt); outW: (v.outInfo && v.outInfo.width) || 2560; fam: v.fam
        border.width: 1; onMode: m => v.setMode(m)
      }
      Repeater {
        model: heroBox.mons
        DeskMock {
          required property var modelData
          multi: true
          readonly property real ox: (card.width - heroBox.box.w * heroBox.k) / 2
          x: ox + (modelData.l.x - heroBox.box.x) * heroBox.k + 3; y: 12 + (modelData.l.y - heroBox.box.y) * heroBox.k + 3
          width: modelData.l.width * heroBox.k - Math.round(6 * Theme.geo); height: modelData.l.height * heroBox.k - Math.round(6 * Theme.geo)
          src: Wallpaper.shownFor(modelData.n); outW: modelData.l.width; fam: v.fam
          picked: Wallpaper.targetOk === modelData.n; drawer: picked
          onPick: Wallpaper.target = modelData.n
          onMode: m => v.setMode(m)
          UiCaption { anchors { left: parent.left; bottom: parent.bottom; margins: Math.round(6 * Theme.geo) } text: parent.modelData.n; color: parent.picked ? Theme.text : Theme.dim }
        }
      }
      Rectangle {   // the names: over the picture (one monitor) or under the monitors
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Math.round(6 * Theme.geo) }
        height: Math.round(34 * Theme.geo); radius: Theme.radiusInner
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.min(1, Theme.opacityL1 + 0.25)); border.width: 1; border.color: Theme.line
        Row {
          anchors { left: parent.left; leftMargin: Math.round(10 * Theme.geo); verticalCenter: parent.verticalCenter }
          spacing: Math.round(8 * Theme.geo)
          UiCaption { text: v.tgt === "" ? "Wallpaper" : v.tgt; anchors.verticalCenter: parent.verticalCenter }
          Text { text: (Wallpaper.origFor(v.tgt) || "").split("/").pop().replace(/\.[^.]+$/, "").toUpperCase() || "NONE"; elide: Text.ElideMiddle; width: Math.min(implicitWidth, card.width * 0.3)
                 color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tSecond; anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
          anchors { right: parent.right; rightMargin: Math.round(10 * Theme.geo); verticalCenter: parent.verticalCenter }
          spacing: Math.round(8 * Theme.geo)
          UiCaption { text: "Theme"; anchors.verticalCenter: parent.verticalCenter }
          Text { text: (v.fam ? v.fam.label : "").toUpperCase(); color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tSecond; anchors.verticalCenter: parent.verticalCenter }
          UiSegmented {   // dark / light (Settings key cursor on this row: Left / Right; ring around it)
            anchors.verticalCenter: parent.verticalCenter
            options: [["dark", "Dark"], ["light", "Light"]]; current: Session.dark ? "dark" : "light"
            onPicked: id => v.setMode(id)
            Rectangle { anchors { fill: parent; margins: -3 } radius: Theme.radiusCtl + Math.round(3 * Theme.geo); color: "transparent"; border.width: 2; border.color: Theme.ring; visible: v.keyOn }
          }
        }
      }
    }
  }

  // ---- stylehero: the Style sub-page's own preview (user 2026-12-08). The picked monitor in miniature at 2x the real proportions (gaps,
  // rounding and borders would be sub-pixel otherwise): the bar with its gap, a drop plate with the glass, two tiled windows with the window
  // gap, the window rounding, the focus border (border width, accent) and the shadow. Everything follows Prefs live while you change it.
  readonly property real sk: stScr.width / 960
  Item {
    visible: v.part === "stylehero"; width: v.width; height: visible ? stScr.height + Math.round(4 * Theme.geo) : 0
    Rectangle {
      id: stScr
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.round(Math.min(v.width, 520 * v.sc)); height: Math.round(width * v.aspect)
      radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.edge; clip: true
      Image {
        anchors { fill: parent; margins: 1 }
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 1040
        visible: v.part === "stylehero" && !Wallpaper.isVideo && Wallpaper.shownFor(v.tgt) !== ""
        source: visible ? "file://" + Wallpaper.shownFor(v.tgt) + (Wallpaper.rev ? "?r=" + Wallpaper.rev : "") : ""
      }
      readonly property real gw: Math.max(1, Prefs.gapsPx[0] * v.sk)          // window gap
      readonly property real gb: Math.max(0, Prefs.gapsPx[1] * v.sk)          // bar gap
      readonly property real rw: (Prefs.radii[3] || 0) * v.sk                 // window rounding
      readonly property real bw: Math.max(1, Number(Prefs.get("border_width", 2)) * v.sk)
      readonly property bool shadow: Prefs.get("win_shadow", "on") !== "off"
      readonly property real glassA: Theme.opacityL0
      Rectangle {   // the bar
        id: sBar
        x: stScr.gb + 2; y: stScr.gb + 2; width: parent.width - 2 * x; height: Math.round(30 * v.sk) + Math.round(4 * Theme.geo); radius: Theme.radius * v.sk + 2
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, stScr.glassA); border.width: 1; border.color: Theme.line
        Row { anchors { left: parent.left; leftMargin: Math.round(6 * Theme.geo); verticalCenter: parent.verticalCenter } spacing: Math.round(3 * Theme.geo)
              Repeater { model: 3; Rectangle { width: Math.round(3 * Theme.geo); height: Math.round(3 * Theme.geo); radius: 1.5; color: Theme.dim } } }
        Text { anchors { right: parent.right; rightMargin: Math.round(6 * Theme.geo); verticalCenter: parent.verticalCenter } text: "12:00"; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tCaption }
      }
      Item {   // the tiled windows under the bar
        id: sArea
        x: stScr.gw; y: sBar.y + sBar.height + stScr.gw; width: parent.width - 2 * stScr.gw; height: parent.height - y - stScr.gw
        Repeater {
          model: 2
          Item {
            id: sw
            required property int index
            readonly property bool foc: index === 0
            x: index === 0 ? 0 : sArea.width * 0.58 + stScr.gw / 2; width: index === 0 ? sArea.width * 0.58 - stScr.gw / 2 : sArea.width - x; height: sArea.height
            Rectangle {   // shadow
              visible: stScr.shadow; x: 2; y: 4; width: parent.width; height: parent.height; radius: stScr.rw + 2
              color: Qt.rgba(0, 0, 0, 0.35)
            }
            Rectangle {
              anchors.fill: parent; radius: stScr.rw; color: Theme.surface; clip: true
              border.width: stScr.bw; border.color: sw.foc ? Theme.accent : Theme.line
              Column {
                x: 8; y: 8; spacing: Math.round(5 * Theme.geo)
                Repeater { model: sw.foc ? [0.5, 0.34, 0.42, 0.22] : [0.6, 0.3]
                  Rectangle { required property real modelData; width: sw.width * modelData; height: Math.round(4 * Theme.geo); radius: 2; color: Theme.text; opacity: 0.35 } }
              }
            }
          }
        }
      }
      Rectangle {   // a drop out of the bar: the glass
        anchors.right: sBar.right; anchors.rightMargin: Math.round(10 * Theme.geo); y: sBar.y + sBar.height
        width: Math.round(parent.width * 0.3); height: Math.round(parent.height * 0.36); radius: Theme.radius * v.sk + 2
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.opacityL1); border.width: 1; border.color: Theme.line
        Column {
          x: 8; y: 8; spacing: Math.round(6 * Theme.geo)
          readonly property bool glass: Prefs.transparency !== "solid" && Prefs.get("blur", "normal") !== "off"
          readonly property int pct: Number(Prefs.get("glass_pct", 100))
          UiCaption { text: parent.glass ? "Glass " + parent.pct + "%" : "Solid" }
          Row { spacing: Math.round(3 * Theme.geo); Repeater { model: 10; Rectangle { required property int index; width: Math.round(4 * Theme.geo); height: Math.round(4 * Theme.geo); radius: 2
                color: parent.parent.glass && index < Math.round(parent.parent.pct / 10) ? Theme.accent : Theme.edge } } }
        }
      }
    }
  }
}

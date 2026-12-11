// Settings -> Keyboard -> Keyboard Shortcuts, Mac layout (user 2026-11-29: the old list was overloaded).
// Left: groups with counts. Right: one line per shortcut: accent dot = on, empty = off (off keeps the line in binds.kdl behind //off),
// name, key caps (click = press the new keys; MacSettings catches them), Reset when moved from the factory keys.
// Numbered families (Go to workspace 1..9) fold into one row "1–9" (user 2026-11-29): its caps record new modifiers for all,
// the dot switches all, ⌄ opens the members to change one alone.
// "+ Add shortcut" at the end of a group opens a form in place: a niri action (search, best 6) or a command (+ name), keys, Add;
// the line gets "// group: <this group>" so it stays here. Shortcuts added here can be deleted, the others only switched off.
// Bottom: Restore defaults (all groups, one validated write). Data: SettingsNew hkBy / hkOrder / setRebind / restoreBind.
import QtQuick
import qs.core
import qs.widgets

Item {
  id: hk
  property var eng: null
  property string group: ""
  signal capture(string keys)

  readonly property int rowH: Math.round(32 * Theme.geo)
  readonly property int sideW: Math.round(220 * Theme.geo)
  readonly property var order: eng ? eng.hkOrder.filter(g => (eng.hkBy[g] || []).length) : []
  readonly property string cur: order.indexOf(group) >= 0 ? group : (order[0] || "")
  readonly property var items: eng && cur ? (eng.hkBy[cur] || []) : []
  readonly property bool changed: !!eng && eng.binds.some(b => b.removed || (eng.defaultKeys[b.what] && eng.defaultKeys[b.what] !== b.keys))
  property var open: ({})   // family name -> unfolded
  // display rows: { kind: one | fam | child, label, caps, on, def, id (what the caps record), keys, members, fam }
  readonly property int shownRows: rows.filter(r => r.kind !== "child" || !!open[r.fam]).length
  // recording: the held combo already belongs to another shortcut -> its name (conflict state of the caps); "" = free
  function takenBy(id, preview) {
    if (!eng || !preview || /…$/.test(preview) || /^fam:/.test(id)) return "";
    const norm = k => (k || "").split("+").map(x => x.trim().toLowerCase()).sort().join("+"), p = norm(preview);
    for (const g of eng.hkOrder) for (const e of (eng.hkBy[g] || [])) if (!e.removed && e.keys !== id && norm(e.keys) === p) return e.label;
    return "";
  }
  readonly property var rows: {
    const famOf = e => { const m = e.label.match(/^(.*\S) (\d+)$/), k = (e.keys || "").split("+"); return m && k[k.length - 1] === m[2] ? m[1] : "" };
    const fams = {}, done = {}, out = [];
    for (const e of items) { const f = famOf(e); if (f) (fams[f] = fams[f] || []).push(e) }
    const one = (e, kind, label, fam) => ({ kind, label, fam: fam || "", caps: (e.keys || "").split(/\s*\+\s*/).filter(x => x), on: !e.removed, def: !!e.def, id: e.keys, keys: e.keys, e });
    for (const e of items) {
      const f = famOf(e);
      if (!f || fams[f].length < 3) { out.push(one(e, "one", e.label)); continue }
      if (done[f]) continue; done[f] = true;
      const ms = fams[f], nums = ms.map(x => Number(x.label.match(/(\d+)$/)[1])), rng = Math.min(...nums) + "–" + Math.max(...nums);
      out.push({ kind: "fam", fam: f, label: f + " " + rng, caps: (ms[0].keys || "").split("+").slice(0, -1).concat([rng]), on: ms.every(x => !x.removed),
                 def: ms.some(x => !!x.def), id: "fam:" + ms.map(x => x.keys).join(","), members: ms });
      for (const x of ms) out.push(one(x, "child", x.label.match(/(\d+)$/)[1], f));   // folded unless open[f] (delegate height)
    }
    return out;
  }
  function toggle(r) {
    if (!eng) return;
    if (r.kind === "fam") eng.famSet(r.members.map(x => x.keys), !r.on);
    else if (r.on) eng.setRebind(r.keys, ""); else eng.restoreBind(r.keys);
  }
  function reset(r) { if (!eng) return; if (r.kind === "fam") eng.famReset(r.members); else eng.setRebind(r.keys, r.e.def) }
  // ---- add form
  property bool adding: false
  property string addMode: "action"   // action | cmd
  property string q: ""
  property string pick: ""
  property string cmdText: ""
  property string titleText: ""
  onCurChanged: adding = false
  readonly property var results: {
    if (!eng || !adding || addMode !== "action") return [];
    const bound = eng.binds.map(b => b.what), ql = q.trim().toLowerCase();
    const inG = a => eng.hkGroup(eng.nice(a[0], ""), a[0]) === cur ? 1 : 0;
    const all = eng.niriActions.filter(a => bound.indexOf(a[0]) < 0 && !/^debug-/.test(a[0]));   // compositor debug toggles are not shortcuts
    const l = ql ? all.filter(a => a[0].indexOf(ql) >= 0 || a[1].toLowerCase().indexOf(ql) >= 0) : all.filter(a => inG(a));
    return l.slice().sort((x, y) => inG(y) - inG(x));   // all matches; the list shows 6 rows and scrolls (user 2026-11-29)
  }
  readonly property int formRows: 4 + (addMode === "action" ? 1 + Math.max(1, Math.min(6, results.length)) : 2)   // head, type, (find + list | name + command), keys, buttons
  function startAdd() { adding = true; addMode = "action"; q = ""; pick = ""; cmdText = ""; titleText = ""; if (eng) { eng.newKeys = ""; eng.loadNiriActions() } }
  readonly property bool canAdd: !!eng && eng.newKeys !== "" && (addMode === "action" ? pick !== "" : cmdText.trim() !== "")
  function commit() {
    if (!canAdd) return;
    if (addMode === "action") eng.addBind(eng.newKeys, pick, "", cur);
    else eng.addBind(eng.newKeys, "spawn-sh " + eng.kdlStr(cmdText.trim()), titleText.trim() || cmdText.trim().split(/\s+/)[0], cur);
    adding = false;
  }
  component Field: Rectangle {
    id: fl
    property alias text: fin.text
    property string hint: ""
    width: Math.round(360 * Theme.geo); height: Math.round(24 * Theme.geo); radius: Theme.radiusInner; color: "transparent"
    border.width: 1; border.color: fin.activeFocus ? Theme.accent : Theme.line
    TextInput {
      id: fin
      anchors { fill: parent; leftMargin: Math.round(8 * Theme.geo); rightMargin: Math.round(8 * Theme.geo) }
      verticalAlignment: TextInput.AlignVCenter; clip: true
      color: Theme.text; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: Theme.tBody
      Text { visible: !fin.text; anchors.verticalCenter: parent.verticalCenter; text: fl.hint.toUpperCase(); color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
    }
  }
  component Lbl: Text { color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
  // one key / value line of the sheet: dotted rule on top, label left, control right
  component KvRow: Item {
    property string label: ""
    property bool rule: true
    default property alias content: slot.data
    width: list.width; height: hk.rowH
    UiDotLine { visible: parent.rule; strength: 0.4; anchors { left: parent.left; right: parent.right; leftMargin: Math.round(12 * Theme.geo); rightMargin: Math.round(12 * Theme.geo); top: parent.top } }
    Lbl { x: 16; anchors.verticalCenter: parent.verticalCenter; text: parent.label }
    Item { id: slot; anchors { right: parent.right; rightMargin: Math.round(12 * Theme.geo); top: parent.top; bottom: parent.bottom } width: childrenRect.width }
  }
  // the list's height follows folds, the sheet and group changes (Motion.fast, drop curve: same as UiDrawer)
  readonly property int listTarget: Math.max(order.length, adding ? formRows : shownRows + 1) * rowH + 8
  property int listH: listTarget
  Behavior on listH { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
  implicitHeight: listH + Math.round(48 * Theme.geo)

  // ---- groups
  Rectangle {   // the picked group: one plate that glides to it
    readonly property int idx: hk.order.indexOf(hk.cur)
    visible: idx >= 0
    x: side.x; y: side.y + Math.max(0, idx) * hk.rowH; width: side.width; height: hk.rowH; radius: Theme.radiusCtl; color: Theme.fill
    Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
  }
  Column {
    id: side
    x: 4; y: 4; width: hk.sideW - Math.round(8 * Theme.geo)
    Repeater {
      model: hk.order
      Rectangle {
        required property string modelData
        width: side.width; height: hk.rowH; radius: Theme.radiusCtl
        color: modelData === hk.cur ? "transparent" : gMa.pressed ? Theme.fill : gMa.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04) : "transparent"
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Text { anchors { left: parent.left; leftMargin: Math.round(10 * Theme.geo); verticalCenter: parent.verticalCenter }
               text: parent.modelData.toUpperCase(); color: parent.modelData === hk.cur || gMa.containsMouse ? Theme.text : Theme.dim
               font.family: Theme.label; font.pixelSize: Theme.tBody
               Behavior on color { ColorAnimation { duration: Motion.fast } } }
        Text { anchors { right: parent.right; rightMargin: Math.round(10 * Theme.geo); verticalCenter: parent.verticalCenter }
               text: hk.eng ? String((hk.eng.hkBy[parent.modelData] || []).length) : ""; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
        MouseArea { id: gMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hk.group = parent.modelData }
      }
    }
  }
  Rectangle { x: hk.sideW; y: 0; width: 1; height: hk.listH; color: Theme.edge }

  // ---- shortcuts of the group
  Column {
    id: list
    x: hk.sideW + 1; y: 4; width: hk.width - hk.sideW - 1
    Column {   // the list; the sheet takes its place (it unfolds first; on close the list fades back once the sheet has folded)
      id: rowsBox
      width: list.width
      visible: !hk.adding && !sheet.visible
      opacity: visible ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.fadeCurve } }
    Repeater {
      model: hk.rows
      Item {
        id: it
        required property var modelData
        required property int index
        readonly property var r: modelData
        readonly property bool on: r.on
        readonly property bool capt: !!hk.eng && hk.eng.capturing === r.id
        readonly property string taken: capt && hk.eng ? hk.takenBy(r.id, hk.eng.capPreview) : ""
        readonly property int indent: r.kind === "child" ? 26 : 0
        readonly property bool folded: r.kind === "child" && !hk.open[r.fam]
        width: list.width; height: folded ? 0 : hk.rowH
        visible: height > 0; clip: true
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
        Rectangle {   // hover / press on the line (no fill at rest)
          anchors { fill: parent; leftMargin: Math.round(4 * Theme.geo); rightMargin: Math.round(4 * Theme.geo); topMargin: 1 }
          radius: Theme.radiusInner
          color: rowMa.pressed ? Theme.fillHover : rowMa.containsMouse || it.capt ? Theme.fill : "transparent"
          Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
        UiDotLine { visible: it.index > 0; strength: 0.4; anchors { left: parent.left; right: parent.right; leftMargin: 12 + it.indent; rightMargin: Math.round(12 * Theme.geo); top: parent.top } }
        // on / off (user: dot indicator): accent dot = on, empty ring = off; click the dot or the name to switch
        Rectangle {
          id: box
          x: 16 + it.indent; anchors.verticalCenter: parent.verticalCenter
          width: Math.round(8 * Theme.geo); height: Math.round(8 * Theme.geo); radius: Math.round(4 * Theme.geo)
          color: it.on ? Theme.accent : "transparent"; border.width: it.on ? 0 : 1; border.color: Theme.dim
          Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
        Text {
          id: nameT
          anchors { left: box.right; leftMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter }
          width: Math.min(implicitWidth, caps.x - x - Math.round(60 * Theme.geo))
          elide: Text.ElideRight; text: it.r.label.toUpperCase(); color: it.on ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody
          Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
        MouseArea {
          id: rowMa
          anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: fold.visible ? fold.left : caps.left; rightMargin: Math.round(8 * Theme.geo) }
          hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: hk.toggle(it.r)
        }
        // family: the caret opens the members (same caret and turn as UiDrawer)
        Icon {
          id: fold
          visible: it.r.kind === "fam"
          anchors { left: nameT.right; leftMargin: Math.round(10 * Theme.geo); verticalCenter: parent.verticalCenter }
          name: "caret-right"; font.pixelSize: Theme.tTitle3
          color: foldMa.containsMouse || hk.open[it.r.fam] ? Theme.text : Theme.dim
          rotation: hk.open[it.r.fam] ? 90 : 0
          Behavior on rotation { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
          MouseArea { id: foldMa; anchors { fill: parent; margins: -8 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                      onClicked: { const o = Object.assign({}, hk.open); o[it.r.fam] = !o[it.r.fam]; hk.open = o } }
        }
        Row {
          id: caps
          anchors { right: parent.right; rightMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter }
          spacing: Math.round(8 * Theme.geo)
          Text { visible: it.taken !== ""; anchors.verticalCenter: parent.verticalCenter
                 text: "IN USE · " + it.taken.toUpperCase(); color: Theme.red; font.family: Theme.label; font.pixelSize: Theme.tSecond }
          UiButton { visible: !!it.r.e && !!it.r.e.custom && !it.capt; flat: true; padX: 12; text: "Delete"; anchors.verticalCenter: parent.verticalCenter
                     onClicked: if (hk.eng) hk.eng.deleteBind(it.r.keys) }
          UiButton { visible: it.r.def && !it.capt; flat: true; padX: 12; text: "Reset"; anchors.verticalCenter: parent.verticalCenter
                     onClicked: hk.reset(it.r) }
          UiKeyCombo {
            anchors.verticalCenter: parent.verticalCenter
            enabled: it.on; off: !it.on
            recording: it.capt; conflict: it.taken !== ""
            keys: it.capt ? (hk.eng.capPreview ? hk.eng.capPreview.split("+") : [it.r.kind === "fam" ? "PRESS MODIFIERS + ANY KEY…" : "PRESS KEYS…"]) : it.r.caps
            onClicked: hk.capture(it.r.id)
          }
        }
      }
    }
    // + Add shortcut
    Item {
      width: list.width; height: hk.rowH
      UiDotLine { visible: hk.rows.length > 0; strength: 0.4; anchors { left: parent.left; right: parent.right; leftMargin: Math.round(12 * Theme.geo); rightMargin: Math.round(12 * Theme.geo); top: parent.top } }
      Rectangle { anchors { fill: parent; leftMargin: Math.round(4 * Theme.geo); rightMargin: Math.round(4 * Theme.geo); topMargin: 1 } radius: Theme.radiusInner
                  color: addMa.pressed ? Theme.fillHover : addMa.containsMouse ? Theme.fill : "transparent"
                  Behavior on color { ColorAnimation { duration: Motion.fast } } }
      Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "+  ADD SHORTCUT"; color: addMa.containsMouse ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tBody }
      MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hk.startAdd() }
    }
    }
    // the sheet: key / value rows in place of the list
    Item {   // unfolds by height in place of the list (UiDrawer motion); folded = visible: false, keys never reach it
      id: sheet
      width: list.width; height: hk.adding ? sheetCol.implicitHeight : 0
      visible: height > 0; clip: true
      Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.type; easing.bezierCurve: Motion.dropCurve } }
    Column {
      id: sheetCol
      width: list.width
      Item {   // head: ‹ back + what and where
        width: parent.width; height: hk.rowH
        Text { id: backT; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "‹"; color: backMa.containsMouse ? Theme.text : Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tTitle3
               MouseArea { id: backMa; anchors { fill: parent; margins: -8 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hk.adding = false } }
        Text { anchors { left: backT.right; leftMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter }
               text: "NEW SHORTCUT"; color: Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody }
        Lbl { anchors { right: parent.right; rightMargin: Math.round(12 * Theme.geo); verticalCenter: parent.verticalCenter } text: "IN " + hk.cur.toUpperCase() }
      }
      KvRow {
        label: "TYPE"
        UiSegmented { anchors.verticalCenter: parent.verticalCenter; options: [["action", "Niri action"], ["cmd", "Command"]]; current: hk.addMode; onPicked: id => hk.addMode = id }
      }
      KvRow {
        visible: hk.addMode === "action"; label: "FIND"
        Field { anchors.verticalCenter: parent.verticalCenter; hint: hk.eng && !hk.eng.niriActions.length ? "Loading niri actions…" : "Type to search"; text: hk.q; onTextChanged: hk.q = text }
      }
      // matches: 6 lines, wheel scrolls the rest; accent dot = picked
      Item {
        visible: hk.addMode === "action"
        width: list.width; height: Math.max(1, Math.min(Math.round(6 * Theme.geo), resL.count)) * hk.rowH
        UiDotLine { strength: 0.4; anchors { left: parent.left; right: parent.right; leftMargin: Math.round(12 * Theme.geo); rightMargin: Math.round(12 * Theme.geo); top: parent.top } }
        Lbl { visible: resL.count === 0; x: 16; anchors.verticalCenter: parent.verticalCenter; text: hk.eng && hk.eng.niriActions.length ? "NOTHING FOUND" : "LOADING…" }
        Rectangle {
          z: 1; visible: resL.contentHeight > resL.height; x: parent.width - 6; width: 2; radius: 1; color: Theme.dim
          y: resL.visibleArea.yPosition * resL.height; height: Math.max(Math.round(12 * Theme.geo), resL.visibleArea.heightRatio * resL.height)
        }
        ListView {
          id: resL
          anchors.fill: parent; anchors.rightMargin: Math.round(10 * Theme.geo)
          clip: true; boundsBehavior: Flickable.StopAtBounds
          model: hk.addMode === "action" ? hk.results : []
          delegate: Item {
            id: ra
            required property var modelData
            readonly property bool picked: hk.pick === modelData[0]
            width: resL.width; height: hk.rowH
            Rectangle { anchors { fill: parent; leftMargin: Math.round(6 * Theme.geo); topMargin: 2; bottomMargin: 2 } radius: Theme.radiusCtl; color: raMa.containsMouse ? Theme.fill : "transparent" }
            Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: Math.round(8 * Theme.geo); height: Math.round(8 * Theme.geo); radius: Math.round(4 * Theme.geo)
                        color: ra.picked ? Theme.accent : "transparent"; border.width: ra.picked ? 0 : 1; border.color: Theme.dim }
            Text { id: aN; anchors { left: parent.left; leftMargin: Math.round(36 * Theme.geo); verticalCenter: parent.verticalCenter }
                   text: ra.modelData[0].replace(/-/g, " ").toUpperCase(); color: ra.picked ? Theme.text : Theme.text; font.family: Theme.label; font.pixelSize: Theme.tBody }
            Text { anchors { left: aN.right; leftMargin: Math.round(16 * Theme.geo); right: parent.right; rightMargin: Math.round(4 * Theme.geo); verticalCenter: parent.verticalCenter }
                   horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                   text: ra.modelData[1].toUpperCase(); color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond }
            MouseArea { id: raMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hk.pick = ra.modelData[0] }
          }
        }
      }
      KvRow {
        visible: hk.addMode === "cmd"; label: "NAME"
        Field { anchors.verticalCenter: parent.verticalCenter; hint: "My script"; text: hk.titleText; onTextChanged: hk.titleText = text }
      }
      KvRow {
        visible: hk.addMode === "cmd"; label: "COMMAND"
        Field { anchors.verticalCenter: parent.verticalCenter; hint: "pavucontrol, or any shell line"; text: hk.cmdText; onTextChanged: hk.cmdText = text }
      }
      KvRow {
        label: "KEYS"
        UiKeyCombo {
          readonly property bool capt: !!hk.eng && hk.eng.capturing === "new:"
          readonly property string taken: capt && hk.eng ? hk.takenBy("new:", hk.eng.capPreview) : ""
          anchors.verticalCenter: parent.verticalCenter
          recording: capt; conflict: taken !== ""
          keys: capt ? (hk.eng.capPreview ? hk.eng.capPreview.split("+") : ["PRESS KEYS…"]) : hk.eng && hk.eng.newKeys ? hk.eng.newKeys.split("+") : ["CLICK TO RECORD"]
          onClicked: hk.capture("new:")
          Text { visible: parent.taken !== ""; anchors { right: parent.left; rightMargin: Math.round(8 * Theme.geo); verticalCenter: parent.verticalCenter }
                 text: "IN USE · " + parent.taken.toUpperCase(); color: Theme.red; font.family: Theme.label; font.pixelSize: Theme.tSecond }
        }
      }
      KvRow {
        Row {
          anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(8 * Theme.geo)
          UiButton { text: "Cancel"; onClicked: hk.adding = false }
          UiButton { text: "Add"; enabled: hk.canAdd; opacity: enabled ? 1 : 0.4; onClicked: hk.commit() }
        }
      }
    }
    }
  }

  // ---- bottom bar
  Rectangle { x: 0; y: hk.listH; width: hk.width; height: 1; color: Theme.edge }
  UiButton {
    anchors { right: parent.right; rightMargin: Math.round(12 * Theme.geo); bottom: parent.bottom; bottomMargin: Math.round(10 * Theme.geo) }
    text: "Restore defaults"; enabled: hk.changed; opacity: enabled ? 1 : 0.4
    onClicked: if (hk.eng) hk.eng.restoreAllBinds()
  }
  Text {
    anchors { left: parent.left; leftMargin: Math.round(14 * Theme.geo); verticalCenter: parent.bottom; verticalCenterOffset: -24 }
    text: "SAVED TO ~/.CONFIG/NIRI/BINDS.KDL"; color: Theme.dim; font.family: Theme.label; font.pixelSize: Theme.tSecond
  }
}

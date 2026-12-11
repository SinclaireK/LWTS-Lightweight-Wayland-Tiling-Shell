// Tray app menu as a bar drop (right click on a tray icon): the app's own menu via QsMenuOpener, in the bar's
// font and size - rows, check marks, separators, submenus with "Back". Closes like every drop (click outside,
// Esc, workspace switch). Keys: ↑ ↓, Enter / → run or enter a submenu, ← back, Esc back / close.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.widgets

ColumnLayout {
  id: p
  spacing: 0
  focus: true
  readonly property bool wantsKeys: true
  signal closeMe()
  signal done()   // an entry was run (Quick settings closes the launcher)
  property var menu: null          // set by Popups.qml
  property var stack: menu ? [menu] : []
  property int hot: -1
  readonly property var current: stack.length ? stack[stack.length - 1] : null
  readonly property var items: current ? opener.children.values : []
  readonly property bool checks: items.some(e => e && !e.isSeparator && e.buttonType !== QsMenuButtonType.None)
  readonly property int rowH: Math.round(Theme.barPx * 1.2)

  QsMenuOpener { id: opener; menu: p.current }

  function back() { if (stack.length > 1) { stack = stack.slice(0, -1); hot = -1 } else closeMe() }
  function run(e) {
    if (!e || e.isSeparator || !e.enabled) return;
    if (e.hasChildren) { stack = stack.concat([e]); hot = -1 }
    else { e.triggered(); done(); closeMe() }
  }
  function step(d) {   // next enabled row, skipping separators
    for (let i = 1; i <= items.length; i++) {
      const k = ((hot < 0 && d < 0 ? 0 : hot) + d * i + items.length) % items.length;
      if (!items[k].isSeparator && items[k].enabled) { hot = k; return }
    }
  }
  function handleKey(e) {   // true = used
    if (e.key === Qt.Key_Down) step(1)
    else if (e.key === Qt.Key_Up) step(-1)
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Right) run(items[hot])
    else if (e.key === Qt.Key_Left || e.key === Qt.Key_Escape) back()
    else return false
    return true
  }
  Keys.onPressed: e => { if (handleKey(e)) e.accepted = true }

  // rows = the Mac x Nothing dropdown rows (UiMacRow), like every bar menu (user 2026-11-26); separators = dotted rules
  UiMacRow {   // back out of a submenu
    visible: p.stack.length > 1
    Layout.fillWidth: true
    icon: "caret-left"; title: "Back"
    onAct: p.back()
  }
  Repeater {
    model: p.items
    Item {
      id: it
      required property var modelData
      required property int index
      readonly property var e: modelData
      Layout.fillWidth: true
      implicitHeight: e.isSeparator ? Math.round(7 * Theme.geo) : row.implicitHeight
      implicitWidth: e.isSeparator ? 0 : Math.min(Math.round(320 * Theme.geo), label.implicitWidth + Math.round(40 * Theme.geo))
      UiDotLine { visible: it.e.isSeparator; anchors.verticalCenter: parent.verticalCenter; width: parent.width }
      UiMacRow {
        id: row
        visible: !it.e.isSeparator
        anchors.fill: parent
        enabled: it.e.enabled
        title: (it.e.text || "").replace(/&(?!&)/g, "")
        checked: it.e.buttonType !== QsMenuButtonType.None && it.e.checkState === Qt.Checked
        trail: it.e.hasChildren ? "›" : ""
        focused: p.hot === it.index
        onContainsMouseChanged: if (containsMouse) p.hot = it.index
        onAct: p.run(it.e)
      }
      Text { id: label; visible: false; text: row.title; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond }   // width probe (= UiMacRow title)
    }
  }
}

// Clipboard history panel (Super+V): search, ↑/↓ choose, Enter copies it back, Delete removes, Esc closes.
// Opens on the focused monitor, centred in the upper third (same place as the launcher plate).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services

Scope {
  id: root
  property bool shown: false
  function toggle() { shown = !shown }
  Component.onCompleted: Clip.ready   // touching the singleton starts its wl-paste watcher at shell start
  IpcHandler { target: "clip"; function toggle(): void { root.toggle() } function clear(): void { Clip.clear() } }

  Variants {
    model: root.shown ? Quickshell.screens.filter(s => s.name === Compositor.focusedOutput).concat(Quickshell.screens).slice(0, 1) : []
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "lwts-osd"
      BackgroundEffect.blurRegion: Prefs.blurOn ? blurRgn : null   // glass only behind the plate
      Region { id: blurRgn; item: blurPlate; radius: Theme.radius }
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }
      color: Qt.rgba(0, 0, 0, 0.25)
      MouseArea { anchors.fill: parent; onClicked: root.shown = false }

      property int sel: 0
      property string kind: "all"   // all | text | image | fav (Tab cycles)
      readonly property var kinds: [["all", "All"], ["text", "Text"], ["image", "Images"], ["fav", "★"]]
      readonly property var shownItems: {
        const q = search.text.toLowerCase();
        const l = [];
        for (let i = 0; i < Clip.items.length; i++) {
          const x = Clip.items[i];
          if (kind === "fav" ? !x.fav : kind !== "all" && x.t !== kind) continue;
          if (q === "" || (x.t === "text" && x.s.toLowerCase().indexOf(q) >= 0) || (x.t === "image" && "image".indexOf(q) >= 0)) l.push({ i, x });
        }
        return l;
      }
      Rectangle {
        id: blurPlate
        width: Math.round(520 * Theme.geo); height: Math.min(win.height * 0.6, Math.round(86 * Theme.geo) + Math.max(1, win.shownItems.length) * 34 + Math.round(16 * Theme.geo))
        x: (parent.width - width) / 2; y: parent.height / 4
        radius: Theme.radius
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.max(Theme.opacityL0, 0.92))
        border.width: 1; border.color: Theme.glassLine   // glass plate: frame as opaque as the fill (Theme.glassLine)
        MouseArea { anchors.fill: parent }   // clicks inside do not reach the closer behind
        ColumnLayout {
          anchors { fill: parent; margins: Math.round(8 * Theme.geo) }
          spacing: Math.round(8 * Theme.geo)
          TextInput {
            id: search
            Layout.fillWidth: true; Layout.preferredHeight: Math.round(40 * Theme.geo); Layout.leftMargin: Math.round(10 * Theme.geo)
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.tTitle2
            focus: true
            onVisibleChanged: if (visible) forceActiveFocus()
            onTextChanged: win.sel = 0
            Keys.onTabPressed: { const k = win.kinds.map(x => x[0]); win.kind = k[(k.indexOf(win.kind) + 1) % k.length]; win.sel = 0 }
            Keys.onPressed: e => { if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_D) { const it = win.shownItems[win.sel]; if (it) Clip.toggleFav(it.i); e.accepted = true } }
            Keys.onEscapePressed: root.shown = false
            Keys.onUpPressed: win.sel = Math.max(0, win.sel - 1)
            Keys.onDownPressed: win.sel = Math.min(win.shownItems.length - 1, win.sel + 1)
            Keys.onReturnPressed: { const it = win.shownItems[win.sel]; if (it) { Clip.copy(it.i); root.shown = false } }
            Keys.onDeletePressed: { const it = win.shownItems[win.sel]; if (it) Clip.remove(it.i) }
            Text { visible: search.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Clipboard history"; color: Theme.dim; font: search.font }
          }
          Row {
            Layout.leftMargin: Math.round(10 * Theme.geo); spacing: Math.round(6 * Theme.geo)
            Repeater {
              model: win.kinds
              Rectangle {
                required property var modelData
                width: chip.implicitWidth + Math.round(16 * Theme.geo); height: Math.round(22 * Theme.geo); radius: Theme.radiusCtl
                color: win.kind === modelData[0] ? Theme.accent : "transparent"; border.width: win.kind === modelData[0] ? 0 : 1; border.color: Theme.edge
                Text { id: chip; anchors.centerIn: parent; text: modelData[0] === "fav" ? "★ " + Clip.favCount : modelData[1]; color: win.kind === modelData[0] ? Theme.accentInk : Theme.text
                       font.family: Theme.font; font.pixelSize: Theme.tCallout }
                MouseArea { anchors.fill: parent; onClicked: { win.kind = modelData[0]; win.sel = 0; search.forceActiveFocus() } }
              }
            }
          }
          ListView {
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 2
            model: win.shownItems
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: ListView.view.width; height: Math.round(32 * Theme.geo); radius: Theme.radiusCtl
              color: win.sel === index ? Theme.fillHover : "transparent"; border.width: win.sel === index ? 1 : 0; border.color: Theme.text   // Nothing: the pick = a white outline
              Row {
                anchors { fill: parent; leftMargin: Math.round(10 * Theme.geo); rightMargin: Math.round(10 * Theme.geo) }
                spacing: Math.round(10 * Theme.geo)
                Image {
                  visible: modelData.x.t === "image"; width: visible ? Math.round(30 * Theme.geo) : 0; height: Math.round(30 * Theme.geo); anchors.verticalCenter: parent.verticalCenter
                  source: visible ? "file://" + modelData.x.f : ""; sourceSize: Qt.size(60, 60); fillMode: Image.PreserveAspectCrop; asynchronous: true
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter; width: parent.width - Math.round(52 * Theme.geo)
                  elide: Text.ElideRight; maximumLineCount: 1
                  text: modelData.x.t === "text" ? modelData.x.s.replace(/\s+/g, " ").trim() : "Image"
                  color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.tTitle3
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter; width: Math.round(22 * Theme.geo); horizontalAlignment: Text.AlignHCenter
                  text: modelData.x.fav ? "★" : "☆"; visible: modelData.x.fav || win.sel === index
                  color: modelData.x.fav ? Theme.accent : Theme.dim; font.pixelSize: Theme.tTitle3
                  MouseArea { anchors.fill: parent; onClicked: Clip.toggleFav(modelData.i) }
                }
              }
              MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: win.sel = index; onClicked: { Clip.copy(modelData.i); root.shown = false } }
            }
            Text { visible: parent.count === 0; anchors.centerIn: parent; text: Clip.ready ? "Nothing here yet" : "…"; color: Theme.dim; font.family: Theme.font; font.pixelSize: Theme.tTitle3 }
          }
        }
      }
    }
  }
}

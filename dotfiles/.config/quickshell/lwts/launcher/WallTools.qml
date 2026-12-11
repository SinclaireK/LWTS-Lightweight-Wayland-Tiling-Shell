// Wallpaper tools, one line, shared by the drawer (launcher/Picker.qml) and Settings > Wallpaper (WallpaperView part "tools"):
// left  "Separate displays" switch (only with two or more monitors); when on, the monitor chips (DP-2 | HDMI-A-1). The previews of the
//       monitors live in the Settings hero card (WallpaperView "hero"), not here (user 2026-12-08: a thumbnail line here looked bolted on)
// right Reel | Grid (how the pickers show the wallpapers, Prefs `wall_view`), Add… (file chooser, copies into ~/Pictures/Wallpapers), Folder
// Keys: the owner sets `keyOn` and forwards keys to key(k): Left / Right move the cursor over the chips, Enter / Space acts.
import QtQuick
import qs.core
import qs.services
import qs.widgets

Item {
  id: t
  property bool keyOn: false
  property int cur: 0
  signal opened()                      // Folder: the file manager takes the screen, the drawer may close
  property bool lite: false                       // Themes in the drawer: only Reel | Grid
  readonly property bool multi: Wallpaper.outputNames.length > 1 && !lite
  readonly property int sw: multi ? 1 : 0        // index 0 = the switch (when there are monitors to separate)
  readonly property var mons: Wallpaper.perOutput && !lite ? Wallpaper.outputNames : []
  readonly property var views: [["reel", "Reel"], ["grid", "Grid"]]
  readonly property int nv: sw + mons.length     // first index of the view chips
  readonly property int na: nv + 2               // Add…; Folder = na + 1
  readonly property int n: lite ? na : na + 2
  implicitHeight: 24
  function act(i) {
    if (i < sw) Wallpaper.setPerOutput(!Wallpaper.perOutput);
    else if (i < nv) Wallpaper.target = mons[i - sw];
    else if (i < na) Prefs.set("wall_view", views[i - nv][0]);
    else if (i === na) Wallpaper.addFiles();
    else { Wallpaper.openFolder(); opened() }
  }
  function key(k) {
    if (k === Qt.Key_Left || k === Qt.Key_Right) { cur = Math.max(0, Math.min(n - 1, cur + (k === Qt.Key_Left ? -1 : 1))); return true }
    if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { act(cur); return true }
    return false;
  }
  onKeyOnChanged: if (keyOn) cur = 0
  onNChanged: cur = Math.min(cur, n - 1)

  Row {
    visible: t.multi
    y: 0; height: 24
    spacing: 4
    UiCaption { text: "Separate displays"; anchors.verticalCenter: parent.verticalCenter; rightPadding: 4 }
    UiToggle { anchors.verticalCenter: parent.verticalCenter; on: Wallpaper.perOutput; focusedChip: t.keyOn && t.cur === 0; onClicked: t.act(0) }
    Item { width: 8; height: 1; visible: t.mons.length > 0 }
    Repeater {   // which monitor (the Settings card shows them all; a click there picks too)
      model: t.mons
      UiButton {
        required property string modelData
        required property int index
        anchors.verticalCenter: parent.verticalCenter
        text: modelData; on: Wallpaper.targetOk === modelData
        focusedChip: t.keyOn && t.cur === t.sw + index
        onClicked: t.act(t.sw + index)
      }
    }
  }
  Row {
    anchors.right: parent.right; y: 0; height: 24
    spacing: 4
    Repeater {
      model: t.views
      UiButton {
        required property var modelData
        required property int index
        text: modelData[1]; on: Prefs.get("wall_view", "reel") === modelData[0]
        focusedChip: t.keyOn && t.cur === t.nv + index
        onClicked: t.act(t.nv + index)
      }
    }
    Item { width: 12; height: 1 }
    UiButton { visible: !t.lite; text: Wallpaper.adding ? "Adding…" : "Add…"; focusedChip: t.keyOn && t.cur === t.na; onClicked: t.act(t.na) }
    UiButton { visible: !t.lite; text: "Folder"; focusedChip: t.keyOn && t.cur === t.na + 1; onClicked: t.act(t.na + 1) }
  }
}

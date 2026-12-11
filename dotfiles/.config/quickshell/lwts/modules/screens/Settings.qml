// Settings -> Displays: "Use as" of the selected monitor (macOS wording), backed by the display modes of Screens.qml.
import QtQuick
import qs.core
import qs.services

QtObject {
  property string section: "appearance"
  readonly property string sel: Look.displaySel || Screens.main
  readonly property bool isMain: sel === Screens.main
  property var rows: !Screens.hasSecond ? [] : [
    { type: "tab", label: "Displays" },
    { type: "cycle", label: "Use as", desc: isMain ? "Off turns this display off (only the other one stays) · reverts in 12 s unless kept"
                  : "Mirror shows " + Screens.main + " here; best fit = both at " + (Screens.common ? Screens.common.w + "×" + Screens.common.h : "a common size") + ", native = each its own",
      options: isMain ? [["extend", "Main display"], ["main", "Only display"], ["second", "Off"]]
                      : [["extend", "Extended display"], ["duplicate", "Mirror · best fit"], ["duplicate-native", "Mirror · native"], ["second", "Only display"], ["main", "Off"]],
      get: () => isMain && Screens.mode.indexOf("duplicate") === 0 ? "extend" : Screens.mode,
      set: v => Screens.set(v) }
  ]
}

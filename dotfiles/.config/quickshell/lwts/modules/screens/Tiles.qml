import QtQuick
import qs.services
QtObject {
  property var defs: ({
    screens: { icon: "monitor", label: () => "Screen Mirroring",
               status: () => Screens.hasSecond ? Screens.label(Screens.mode) : "One display",
               on: () => Screens.hasSecond && Screens.mode !== "extend", act: () => { Screens.picker = true },   // like macOS Screen Mirroring: the tile opens the mode picker
               face: () => ({ status: Screens.hasSecond ? Screens.label(Screens.mode) : "One display" }) }
  })
}

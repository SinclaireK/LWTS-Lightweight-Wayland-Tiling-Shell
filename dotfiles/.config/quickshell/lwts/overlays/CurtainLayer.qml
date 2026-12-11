// The curtain's veil (services/Curtain.qml): plain black over each screen, Overlay layer (above fullscreen games), click-through.
// While locked the compositor hides this: overlays/LockScreen.qml draws the same veil on the lock surfaces.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

Variants {
  model: Quickshell.screens
  PanelWindow {
    required property var modelData
    screen: modelData
    visible: Curtain.k > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lwts-curtain"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    implicitWidth: screen.width; implicitHeight: screen.height
    mask: Region {}
    Rectangle { anchors.fill: parent; color: "black"; opacity: Curtain.k }
  }
}

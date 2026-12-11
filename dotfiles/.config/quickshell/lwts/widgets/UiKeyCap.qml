// A dim keycap: shows the key that does what its row does (Settings -> Layout inspector). `k` = the key text. Mono 10, surface1, overlay0 border, check radius.
import QtQuick
import qs.core

Rectangle {
  property string k: ""
  implicitWidth: Math.max(Theme.hXs, label.implicitWidth + Theme.sp8); implicitHeight: Theme.hXs
  radius: Theme.radiusCheck; color: Theme.surface1; border.width: Theme.borderW; border.color: Theme.overlay0
  UiCaption { id: label; anchors.centerIn: parent; text: parent.k; font.capitalization: Font.MixedCase }
}

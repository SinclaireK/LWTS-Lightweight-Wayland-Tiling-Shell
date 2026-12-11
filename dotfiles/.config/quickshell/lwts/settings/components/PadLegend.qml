// Legend for GamepadView: hollow dot = the hand, solid dot = what games get.
import QtQuick
import qs.core

Row {
  spacing: Math.round(6 * Theme.geo)
  Rectangle { width: Math.round(8 * Theme.geo); height: Math.round(8 * Theme.geo); radius: Math.round(4 * Theme.geo); color: "transparent"; border.width: 1.5; border.color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
  Text { color: Theme.dim; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond; text: "Hand"; anchors.verticalCenter: parent.verticalCenter }
  Item { width: Math.round(6 * Theme.geo); height: 1 }
  Rectangle { width: Math.round(6 * Theme.geo); height: Math.round(6 * Theme.geo); radius: Math.round(3 * Theme.geo); color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
  Text { color: Theme.dim; font.family: Theme.label; font.capitalization: Font.AllUppercase; font.pixelSize: Theme.tSecond; text: "Game"; anchors.verticalCenter: parent.verticalCenter }
}

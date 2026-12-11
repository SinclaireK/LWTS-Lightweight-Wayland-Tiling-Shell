// Alt-letter badge (inverted small square + letter, mono 10). Hidden while `letter` is empty.
import QtQuick
import qs.core

Rectangle {
  property string letter: ""
  visible: letter !== ""
  implicitWidth: Theme.hXs; implicitHeight: Theme.hXs; radius: Theme.radiusCheck; color: Theme.text
  UiCaption { anchors.centerIn: parent; text: parent.letter; color: Theme.base }
}

// Caption (spec 5): Martian Mono 10, UPPERCASE, tracking 0.06 em, subtext0. Group headers, small labels, tech info. One definition for all of them.
import QtQuick
import qs.core

Text {
  color: Theme.subtext0
  font.family: Theme.fontMono; font.capitalization: Font.AllUppercase
  font.weight: Theme.wMono; font.variableAxes: Theme.ax(Theme.wMono); font.pixelSize: Theme.tCaption
  font.letterSpacing: Theme.monoTracking * Theme.tCaption
}

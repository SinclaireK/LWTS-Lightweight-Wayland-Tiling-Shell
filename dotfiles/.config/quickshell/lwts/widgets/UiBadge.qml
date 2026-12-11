// Badge / tag (spec 3, .ui-badge): pill, height 20, surface1 + overlay0 border, mono 10 UPPERCASE subtext1, optional status dot.
// `text`, `tone`: "" (no dot) | "neutral" | "success" | "warning" | "error" | "alert" (= error). The dot carries the meaning, the badge stays grey.
import QtQuick
import qs.core

Rectangle {
  id: b
  property string text: ""
  property string tone: ""
  readonly property color dotColor: tone === "success" ? Theme.success : tone === "warning" ? Theme.warning
                                   : tone === "error" || tone === "alert" ? Theme.error : tone === "neutral" ? Theme.text : Theme.overlay2
  implicitWidth: row.implicitWidth + Theme.sp8 * 2; implicitHeight: Theme.hXs
  radius: Math.min(Theme.radiusPill, height / 2); color: Theme.surface1
  border.width: Theme.borderW; border.color: Theme.overlay0
  Row {
    id: row; anchors.centerIn: parent; spacing: Theme.sp6
    Rectangle { visible: b.tone !== ""; anchors.verticalCenter: parent.verticalCenter; width: Theme.dotSm; height: width; radius: width / 2; color: b.dotColor }
    UiCaption { anchors.verticalCenter: parent.verticalCenter; text: b.text; color: Theme.subtext1 }
  }
}

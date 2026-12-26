pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// One shared marker per icon group. Its position follows the source icon,
// including layout changes while the cursor is already inside the flyout.
StyledRect {
    id: root

    property bool rightSide
    required property Item target
    required property Item column
    readonly property bool selected: !!target && target.parent === column && target.visible && target.enabled
        && target.height > 0 && target.present !== false

    objectName: "barHighlight"
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.max(0, parent.width - 4)
    radius: Math.min(width, height) / 2
    color: Qt.alpha(Colours.palette.m3primary, 0.16)
    opacity: selected ? 1 : 0
    visible: opacity > 0

    // Keep the last geometry while fading out instead of travelling back to y=0.
    Binding on y {
        when: root.selected
        value: root.target ? root.column.y + root.target.y - 1 : 0
        restoreMode: Binding.RestoreNone
    }

    Binding on height {
        when: root.selected
        value: root.target ? root.target.height + 2 : 0
        restoreMode: Binding.RestoreNone
    }

    StyledRect {
        x: root.rightSide ? 1 : parent.width - width - 1
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: Math.min(14, parent.height * 0.5)
        radius: width / 2
        color: Colours.palette.m3primary
    }

    Behavior on opacity {
        enabled: Motion.transition !== "none"
        NumberAnimation { duration: Motion.ms(90); easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: root.selected && root.opacity > 0.05 && !Motion.reduced
        NumberAnimation { duration: Motion.ms(130); easing.type: Easing.OutCubic }
    }
    Behavior on height {
        enabled: root.selected && root.opacity > 0.05 && !Motion.reduced
        NumberAnimation { duration: Motion.ms(115); easing.type: Easing.OutCubic }
    }
}

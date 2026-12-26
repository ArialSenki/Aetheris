import QtQuick
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

WallItem {
    id: root
    Accessible.name: text
    Accessible.role: Accessible.Button
    Accessible.onPressAction: clicked()
    activeFocusOnTab: true
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked(); }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: root.radius
        visible: root.activeFocus
        border.width: 2
        border.color: Colours.palette.m3primary
    }
}

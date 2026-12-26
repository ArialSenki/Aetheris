pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import qs.utils

MouseArea {
    id: root

    required property SystemTrayItem modelData

    signal menuRequested()

    function activate(button: int): void {
        if (modelData.hasMenu && (button === Qt.RightButton || (button === Qt.LeftButton && modelData.onlyMenu)))
            menuRequested();
        else if (button === Qt.LeftButton)
            modelData.activate();
        else
            modelData.secondaryActivate();
    }

    Accessible.role: Accessible.Button
    Accessible.name: modelData.tooltipTitle || modelData.title || modelData.id
    Accessible.onPressAction: activate(Qt.LeftButton)

    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    implicitWidth: Tokens.sizes.bar.innerWidth
    implicitHeight: Tokens.font.body.small.pointSize * 2 + Tokens.padding.extraSmall

    onClicked: event => activate(event.button)

    ColouredIcon {
        id: icon

        anchors.centerIn: parent
        width: Math.max(1, Math.min(root.width - Tokens.padding.medium, root.height - Tokens.padding.extraSmall))
        height: width
        scale: 1 + Motion.distance(root.pressed ? -0.10 : root.containsMouse ? 0.08 : 0)
        Behavior on scale { Anim { type: Anim.FastSpatial } }
        source: Icons.getTrayIcon(root.modelData.id, root.modelData.icon)
        colour: Colours.palette.m3secondary
        layer.enabled: Config.bar.tray.recolour
    }
}

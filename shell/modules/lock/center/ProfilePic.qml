pragma ComponentBehavior: Bound

import QtQuick
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property int centerWidth
    readonly property color bgColour: Colours.tPalette.m3secondaryContainer

    implicitWidth: Math.round(centerWidth * 0.7)
    implicitHeight: implicitWidth

    MaterialShape {
        id: shape

        anchors.centerIn: parent
        implicitSize: root.implicitWidth

        shape: MaterialShape.Circle
        color: Qt.alpha(root.bgColour, 1)
        opacity: root.bgColour.a
        layer.enabled: pfp.ready && GraphicsInfo.api !== GraphicsInfo.Software
    }

    ProfilePortrait {
        id: pfp
        anchors.fill: shape
        source: `${Paths.home}/.face`
        layer.enabled: ready && GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: Mask {
            maskSource: shape
        }
    }
}

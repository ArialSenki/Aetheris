pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Caelestia.Config
import qs.components
import qs.services

// The two orbits are static paths. No perpetual animation while locked.
Item {
    id: root
    readonly property real diameter: Math.min(width, height)
    readonly property real portraitSize: Math.floor(diameter * 0.59)

    StyledRect {
        anchors.centerIn: parent
        width: root.diameter * 0.72
        height: width
        radius: width / 2
        color: Qt.alpha(Colours.palette.m3primary, 0.045)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3primary, 0.23)
    }

    Shape {
        id: orbit
        width: 240
        height: width
        anchors.centerIn: parent
        scale: root.diameter / width
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(Colours.palette.m3secondary, 0.48)
            strokeWidth: 1.4
            PathSvg { path: "M 22 161 C -16 83, 242 6, 219 76 C 200 140, 39 212, 22 161 Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(Colours.palette.m3primary, 0.34)
            strokeWidth: 1.2
            PathSvg { path: "M 26 85 C 48 32, 235 123, 212 158 C 179 208, 6 136, 26 85 Z" }
        }
        StyledRect {
            x: 43; y: 80
            width: 9; height: width; radius: width / 2
            color: Colours.palette.m3secondary
        }
        StyledRect {
            x: 180; y: 165
            width: 6; height: width; radius: width / 2
            color: Colours.palette.m3primary
        }
        MaterialIcon {
            x: 173; y: 34
            text: "auto_awesome"
            color: Colours.palette.m3tertiary
            fontStyle: Tokens.font.icon.medium
            fill: 1
        }
    }
    Loader {
        id: avatar
        anchors.centerIn: parent
        active: LockStyle.writable && LockStyle.showProfile
        sourceComponent: ProfilePic {
            centerWidth: Math.round(root.portraitSize / 0.7)
        }
    }
    Logo {
        visible: !avatar.active
        anchors.centerIn: parent
        width: root.portraitSize
        height: width
    }
}

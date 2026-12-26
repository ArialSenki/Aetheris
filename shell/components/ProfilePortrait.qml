pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Caelestia.Config
import Caelestia.Multimedia
import qs.services

Item {
    id: root

    required property string source
    property string account: Quickshell.env("USER") || ""
    property color ink: Colours.palette.m3onSecondaryContainer
    readonly property bool available: !!source && !!StandardPaths.locate(StandardPaths.HomeLocation, ".face").toString()
    readonly property bool ready: !!picture.item?.ready
    readonly property string initials: {
        const words = account.trim().replace(/([a-záéíóúüñ0-9])([A-ZÁÉÍÓÚÜÑ])/g, "$1 $2")
            .split(/[\s._-]+/).filter(Boolean);
        if (!words.length)
            return "";
        return (Array.from(words[0])[0] + (words.length > 1 ? Array.from(words[words.length - 1])[0] : "")).toUpperCase();
    }

    // Avoid starting the multimedia backend for accounts with no profile photo.
    Loader {
        id: picture
        anchors.fill: parent
        asynchronous: true
        active: root.available
        sourceComponent: Visual {
            source: root.source
            playing: root.visible
        }
    }

    // Qt's software renderer cannot paint the surrounding shader-based mask.
    StyledRect {
        anchors.centerIn: parent
        visible: GraphicsInfo.api === GraphicsInfo.Software && !root.ready
        width: Math.min(root.width, root.height)
        height: width
        radius: width / 2
        color: Colours.tPalette.m3secondaryContainer
    }

    StyledText {
        anchors.centerIn: parent
        visible: !!text && opacity > 0
        text: root.initials
        color: root.ink
        font.pixelSize: Math.max(1, Math.round(Math.min(root.width, root.height) * 0.34))
        font.weight: Font.DemiBold
        opacity: root.ready ? 0 : 1
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }
    }

    MaterialIcon {
        anchors.centerIn: parent
        visible: !root.initials && !root.ready
        text: "person"
        color: root.ink
        fontStyle: Tokens.font.icon.size(Math.max(1, Math.min(root.width, root.height) * 0.36)).build()
    }
}

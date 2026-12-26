pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var lock
    // LockSurface sizes its frame from the output's height. Keep the primary
    // column inside the visible width even on portrait and scaled outputs.
    readonly property real available: Math.max(0, Math.min(width, (lock.screen?.width ?? width) - 48))
    readonly property real gap: Math.min(42, Math.round(available * 0.025))
    readonly property real sideWidth: (available - middle.width) / 2 - gap
    readonly property bool wide: sideWidth >= 228 && height >= 410
    readonly property bool privateNotifs: !LockStyle.writable || Config.lock.hideNotifs || LockStyle.notifications === "hidden"
    readonly property real inset: Math.min(Tokens.padding.extraLarge, Math.max(0, (height - 490) / 8))

    Center {
        id: middle
        objectName: "lockCenter"
        anchors.centerIn: parent
        width: Math.min(root.available, Math.max(334, Math.min(Tokens.sizes.lock.centerWidth, root.height * 0.645)))
        height: parent.height
        lock: root.lock
    }

    // Keep both side columns independent of the authentication column. No
    // clock, placeholder or prompt may move when a player or widget changes.
    ColumnLayout {
        id: left
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: middle.left
        anchors.rightMargin: root.gap
        width: Math.max(0, root.sideWidth)
        height: Math.max(0, Math.min(root.height - root.inset * 2, implicitHeight))
        spacing: Tokens.spacing.medium

        Tile {
            active: root.wide && LockStyle.writable && LockStyle.showWeather
            sourceComponent: WeatherInfo { rootHeight: root.height }
        }
        Tile {
            active: root.wide && LockStyle.writable && LockStyle.showSystem
            sourceComponent: Fetch { rootHeight: root.height }
        }
        Tile {
            active: root.wide && LockStyle.writable && LockStyle.showMedia
            sourceComponent: Media { lock: root.lock; compact: root.height < 550 }
        }
    }

    ColumnLayout {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: middle.right
        anchors.leftMargin: root.gap
        width: Math.max(0, root.sideWidth)
        height: Math.max(0, Math.min(root.height - root.inset * 2, Math.max(implicitHeight, left.height)))
        spacing: Tokens.spacing.medium

        Tile {
            active: root.wide && ((LockStyle.writable && LockStyle.showResources) || GlobalConfig.lock.enableSessionControls)
            sourceComponent: Resources {}
        }
        Tile {
            objectName: "lockNotifications"
            active: root.wide && !root.privateNotifs
            Layout.fillHeight: true
            Layout.maximumHeight: LockStyle.notifications === "full" ? root.height * 0.68 : Math.max(248, root.height * 0.55)
            sourceComponent: StyledRect {
                implicitHeight: LockStyle.notifications === "full" ? root.height * 0.56 : Math.min(290, root.height * 0.4)
                radius: Tokens.rounding.extraLarge
                color: Colours.tPalette.m3surfaceContainer
                NotifDock { lock: root.lock }
            }
        }
    }

    component Tile: Loader {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumHeight: 0
        visible: active
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.modules.launcher.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property var panels

    readonly property bool shouldBeActive: !!screen && !!screenState?.launcher && Config.launcher.enabled

    readonly property real maxHeight: {
        if (!screen || !screenState || !panels)
            return 0;
        let max = screen.height - Config.border.thickness * 2 + Tokens.padding.extraLarge;
        if (screenState.dashboard)
            max -= panels.dashboard?.nonAnimHeight ?? 0;
        return Math.max(0, max);
    }

    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive)
            implicitHeight = Qt.binding(() => content.implicitHeight);
        else
            implicitHeight = implicitHeight; // Break binding during close anim
    }

    visible: !!screen && !!screenState && offsetScale < 1
    anchors.bottomMargin: (-implicitHeight - 5) * offsetScale
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Component.onCompleted: Qt.callLater(() => Apps) // Load apps on init

    Behavior on offsetScale {
        enabled: !!root.screenState
        Anim { type: root.shouldBeActive ? Anim.DefaultSpatial : Anim.DefaultEffects }
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        enabled: root.shouldBeActive
        active: !!root.screen && !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight
            maxWidth: Math.max(1, (root.screen?.width ?? 0) - (root.panels?.bar?.implicitWidth ?? 0) - Config.border.thickness - Tokens.padding.large * 2)
        }
    }
}

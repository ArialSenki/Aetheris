pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState
    required property bool sidebarVisible
    readonly property real nonAnimWidth: content.implicitWidth

    readonly property bool shouldBeActive: !!screenState?.session && Config.session.enabled
    property real reveal: shouldBeActive ? 1 : 0
    // Keep the grab region closed when hidden, even in fade-only profiles.
    readonly property real offsetScale: opacity <= 0 ? 1 : Motion.distance(1 - opacity)
    property real sidebarOffset: sidebarVisible ? 14 : 0

    visible: !!screenState && reveal > 0
    anchors.rightMargin: (-implicitWidth - 5 - sidebarOffset) * offsetScale
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight || 510 // Hard coded fallback for first open
    opacity: Math.max(0, Math.min(1, reveal))

    Behavior on reveal {
        enabled: !!root.screenState && Motion.transition !== "none"
        Anim { type: root.shouldBeActive && !Motion.reduced ? Anim.DefaultSpatial : Anim.FastEffects }
    }

    Loader {
        id: content

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left

        enabled: root.shouldBeActive
        active: !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            screenState: root.screenState
        }
    }
}

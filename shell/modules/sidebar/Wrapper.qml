pragma ComponentBehavior: Bound

import QtQuick
import Caelestia
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState
    readonly property Props props: Props {}

    readonly property bool shouldBeActive: !!screenState?.sidebar && Config.sidebar.enabled
    property real reveal: shouldBeActive ? 1 : 0
    // Keep the grab region closed when hidden, even in fade-only profiles.
    readonly property real offsetScale: opacity <= 0 ? 1 : Motion.distance(1 - opacity)

    visible: !!screenState && reveal > 0
    anchors.rightMargin: (-implicitWidth - 5) * offsetScale
    implicitWidth: Tokens.sizes.sidebar.width
    opacity: Math.max(0, Math.min(1, reveal))

    Behavior on reveal {
        enabled: !!root.screenState && Motion.transition !== "none"
        Anim { type: root.shouldBeActive && !Motion.reduced ? Anim.DefaultSpatial : Anim.FastEffects }
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padding.large
        anchors.margins: CUtils.clamp(anchors.leftMargin - Config.border.thickness, 0, anchors.leftMargin)
        anchors.bottomMargin: 0

        enabled: root.shouldBeActive
        active: !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            implicitWidth: Tokens.sizes.sidebar.width - content.anchors.leftMargin - content.anchors.margins
            props: root.props
            screenState: root.screenState
        }
    }
}

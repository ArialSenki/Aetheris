pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.sidebar as Sidebar
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property ScreenState screenState
    required property Sidebar.Wrapper sidebar
    required property BarPopouts.Wrapper popouts
    property real horizontalStretch
    property matrix4x4 deformMatrix

    readonly property PersistentProperties preferences: PersistentProperties {
        id: saved
        property bool recordingListExpanded: false
        property string recordingMode
        property bool videoSelected: false
        property bool captureRegion: true
        property bool captureEdit: false
        property bool captureFreeze: false
        property int captureDelay: 0
        reloadableId: "utilities-" + (root.screenState?.modelData?.name ?? "default")
    }
    readonly property QtObject props: QtObject {
        property alias recordingListExpanded: saved.recordingListExpanded
        property alias recordingMode: saved.recordingMode
        property alias videoSelected: saved.videoSelected
        property alias captureRegion: saved.captureRegion
        property alias captureEdit: saved.captureEdit
        property alias captureFreeze: saved.captureFreeze
        property alias captureDelay: saved.captureDelay
        // Never restore a pending destructive action after a shell reload.
        property string recordingConfirmDelete
    }
    readonly property bool hasCards: Config.utilities.enabled && (Config.utilities.cards.keepAwake || Config.utilities.cards.recorder || Config.utilities.cards.quickToggles)
    readonly property bool showUtils: !!screenState?.utilities && hasCards && !(screenState.session && Config.session.enabled)
    readonly property bool shouldBeActive: !!screenState && hasCards && (!!sidebar?.shouldBeActive || showUtils)
    readonly property bool canConfirm: shouldBeActive && Config.utilities.cards.recorder
    onCanConfirmChanged: if (!canConfirm) props.recordingConfirmDelete = ""
    readonly property real totalPadding: content.anchors.margins + CUtils.clamp(content.anchors.margins - Config.border.thickness, 0, content.anchors.margins)
    readonly property real nonAnimHeight: ((content.item as Content)?.nonAnimHeight ?? 0) + totalPadding
    property real reveal: shouldBeActive ? 1 : 0
    readonly property real offsetScale: opacity <= 0 ? 1 : Motion.distance(1 - opacity)
    property real utilLerp: showUtils ? 0 : 1
    property real sidebarLerp

    visible: !!screenState && reveal > 0
    anchors.bottomMargin: (-implicitHeight - 5) * offsetScale
    implicitHeight: content.implicitHeight + totalPadding
    implicitWidth: {
        const a = (sidebar?.width ?? 0) * (1 - (sidebar?.offsetScale ?? 1)) * horizontalStretch;
        const b = Tokens.sizes.utilities.width;
        const t = Math.min(sidebarLerp, Math.max(0, utilLerp));
        return a * t + b * (1 - t);
    }
    opacity: Math.max(0, Math.min(1, reveal))

    states: State {
        name: "attachedToSidebar"
        when: !!root.sidebar?.shouldBeActive

        PropertyChanges {
            root.sidebarLerp: 1
        }
    }

    transitions: [
        Transition {
            enabled: Motion.transition === "slide"
            from: ""

            Anim {
                property: "sidebarLerp"
                duration: Motion.duration(Tokens.anim.durations.expressiveDefaultSpatial / 2)
                easing: Tokens.anim.standardAccel
            }
        },
        Transition {
            enabled: Motion.transition === "slide"
            to: ""

            Anim {
                property: "sidebarLerp"
                duration: Motion.duration(Tokens.anim.durations.expressiveDefaultSpatial / 2)
                easing: Tokens.anim.standardDecel
            }
        }
    ]

    Behavior on reveal {
        enabled: !!root.screenState && Motion.transition !== "none"
        NumberAnimation { duration: Motion.ms(root.shouldBeActive ? 190 : 130); easing.type: Easing.OutCubic }
    }

    Behavior on utilLerp {
        enabled: Motion.transition === "slide"
        Anim { type: Anim.DefaultEffects }
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Tokens.padding.large

        asynchronous: true
        enabled: root.shouldBeActive
        active: !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            implicitWidth: Math.max(0, root.implicitWidth - root.totalPadding)
            props: root.props
            screenState: root.screenState
            popouts: root.popouts
            deformMatrix: root.deformMatrix
        }
    }
}

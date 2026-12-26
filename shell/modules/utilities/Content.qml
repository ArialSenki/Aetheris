pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.modules.bar.popouts as BarPopouts
import qs.modules.utilities.cards

Item {
    id: root

    required property var props
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property matrix4x4 deformMatrix

    readonly property int enabledCards: (idleInhibit.active ? 1 : 0) + (record.active ? 1 : 0) + (toggles.active ? 1 : 0)
    readonly property real maxHeight: Math.max(220, (screenState?.modelData?.height ?? 1080) * 0.79)
    readonly property real nonAnimHeight: Math.min(maxHeight, preferredHeight)
    readonly property real preferredHeight: ((idleInhibit.item as IdleInhibit)?.nonAnimHeight ?? 0) + ((record.item as Record)?.nonAnimHeight ?? 0) + ((toggles.item as Toggles)?.implicitHeight ?? 0) + layout.spacing * Math.max(0, enabledCards - 1)

    implicitWidth: layout.implicitWidth
    implicitHeight: Math.min(maxHeight, layout.implicitHeight)

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: layout.implicitHeight
        interactive: contentHeight > height && layout.enabled
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        clip: true

        ColumnLayout {
            id: layout
            // Block taps throughout asynchronous creation and dismissal.
            enabled: !root.props.recordingConfirmDelete && !dialog.active

            width: parent.width
            spacing: Tokens.spacing.medium

            Loader {
                id: idleInhibit

                Layout.fillWidth: true
                active: Config.utilities.cards.keepAwake
                visible: active

                sourceComponent: IdleInhibit {
                    objectName: "utilitiesKeepAwake"
                }
            }

            Loader {
                id: record

                Layout.fillWidth: true
                active: Config.utilities.cards.recorder
                visible: active
                z: 1

                sourceComponent: Record {
                    objectName: "utilitiesScreenRecorder"

                    props: root.props
                    screenState: root.screenState
                }
            }

            Loader {
                id: toggles

                Layout.fillWidth: true
                active: Config.utilities.cards.quickToggles
                visible: active

                sourceComponent: Toggles {
                    objectName: "utilitiesQuickToggles"

                    screenState: root.screenState
                    popouts: root.popouts
                }
            }
        }
    }

    RecordingDeleteModal {
        id: dialog
        props: root.props
        deformMatrix: root.deformMatrix
    }
}

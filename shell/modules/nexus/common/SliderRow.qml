pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

ConnectedRect {
    id: root

    property alias icon: icon.text
    property alias label: label.text
    property alias valueLabel: valueLabel.text
    property real value
    // StyledSlider emits normalized positions, including pointer drags.
    readonly property bool brightness: icon === "brightness_6"
    property real maximum: brightness ? 1 : Math.max(0.5, Math.min(2, GlobalConfig.services.maxVolume))
    property real increment: brightness ? GlobalConfig.services.brightnessIncrement : GlobalConfig.services.audioIncrement

    function adjust(direction: int): void {
        if (enabled && !muted)
            moved(Math.max(0, Math.min(maximum, value + direction * increment)));
    }

    property bool canMute: false
    property string muteLabel: root.label
    property bool muted: false
    signal muteRequested(bool mute)
    signal moved(value: real)

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight + rowLayout.anchors.margins + rowLayout.anchors.topMargin

    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.margins: Tokens.padding.largeIncreased
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.medium

        MaterialIcon {
            id: icon

            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.medium
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                StyledText {
                    id: label

                    Layout.fillWidth: true
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }

                StyledText {
                    id: valueLabel

                    color: slider.activeFocus ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }

            CustomMouseArea {
                enabled: !root.muted
                function onWheel(event: WheelEvent): void {
                    if (event.angleDelta.y > 0)
                        root.adjust(1);
                    else if (event.angleDelta.y < 0)
                        root.adjust(-1);
                }

                Layout.fillWidth: true
                implicitHeight: Tokens.padding.medium * 2

                StyledSlider {
                    id: slider
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: parent.implicitHeight

                    radius: Tokens.rounding.small
                    value: Math.max(0, Math.min(1, root.value / root.maximum))
                    enabled: root.enabled && !root.muted
                    Accessible.name: root.label
                    Accessible.description: root.valueLabel
                    activeFocusOnTab: enabled
                    Keys.onLeftPressed: root.adjust(-1)
                    Keys.onRightPressed: root.adjust(1)
                    Keys.onDownPressed: root.adjust(-1)
                    Keys.onUpPressed: root.adjust(1)
                    onInteraction: v => root.moved(v * root.maximum)
                }
            }
        }
        IconButton {
            visible: root.canMute
            disabled: !root.enabled
            checked: root.muted
            type: IconButton.Tonal
            isRound: true
            icon: root.muted ? "volume_off" : "volume_up"
            Accessible.role: Accessible.Button
            Accessible.name: (root.muted ? "Activar sonido de " : "Silenciar ") + root.muteLabel
            Accessible.onPressAction: if (enabled && visible) root.muteRequested(!root.muted)
            activeFocusOnTab: visible && enabled
            border.width: activeFocus ? 2 : 0
            border.color: Colours.palette.m3primary
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.muteRequested(!root.muted); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.muteRequested(!root.muted); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.muteRequested(!root.muted); }
            onClicked: root.muteRequested(!root.muted)
        }
    }
}

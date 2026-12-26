pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property PopoutState popouts
    property Item expandedSelector: null

    implicitWidth: Tokens.sizes.bar.audioWidth
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.spacing.medium

        QuickHeader {
            title: "Sonido"
            icon: "graphic_eq"
            description: "Salida y entrada de audio"
            settingsLabel: "Ajustes de sonido"
            onSettingsRequested: root.popouts.detachRequested("audio")
        }

        LevelControl {
            node: Audio.sink
            devices: Audio.sinks
            label: "Volumen"
            level: Audio.volume
            muted: Audio.muted
            onAdjust: value => Audio.setVolume(value)
            onSelected: device => Audio.setAudioSink(device)
        }

        LevelControl {
            node: Audio.source
            devices: Audio.sources
            label: "Micrófono"
            level: Audio.sourceVolume
            muted: Audio.sourceMuted
            micro: true
            onAdjust: value => Audio.setSourceVolume(value)
            onSelected: device => Audio.setAudioSource(device)
        }

        StreamMixer {
            id: mixer
            streams: Audio.streams ?? []
            Layout.fillWidth: true
            expanded: root.expandedSelector === mixer
            onToggle: root.expandedSelector = expanded ? null : mixer
        }
    }

    component LevelControl: StyledRect {
        id: levelControl
        required property PwNode node
        required property var devices
        required property string label
        required property real level
        required property bool muted
        property bool micro: false
        readonly property bool expanded: root.expandedSelector === this
        objectName: micro ? "audio-input" : "audio-output"
        function toggleDevices(): void {
            if (canSelect && enabled)
                root.expandedSelector = expanded ? null : levelControl;
        }
        onCanSelectChanged: if (!canSelect && expanded) root.expandedSelector = null
        readonly property bool available: !!node?.ready && !!node?.audio
        readonly property bool adjustable: available && !(micro && muted)
        readonly property bool canSelect: devices.length > 1 || (!available && devices.length > 0)
        signal adjust(value: real)
        signal selected(device: PwNode)

        Layout.fillWidth: true
        implicitHeight: controls.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        // The volume and microphone icons share this panel. Moving between
        // them should identify the corresponding section without reloading it.
        readonly property bool highlighted: root.expandedSelector ? expanded
            : root.popouts.audioControl === (micro ? "microphone" : "audio")
        color: highlighted ? Colours.tPalette.m3surfaceContainerHigh : Colours.tPalette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3primary, highlighted ? 0.38 : 0)
        Behavior on border.color { CAnim {} }
        ButtonGroup { id: choices }

        ColumnLayout {
            id: controls

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Tokens.padding.medium
            anchors.rightMargin: Tokens.padding.medium
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: levelControl.label
                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                }
                StyledText {
                    text: !levelControl.available ? "Sin dispositivo" : levelControl.muted ? "Silenciado" : Math.round(levelControl.level * 100) + " %"
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                }
                IconButton {
                    id: muteButton
                    icon: levelControl.micro ? (levelControl.muted ? "mic_off" : "mic") : (levelControl.muted ? "volume_off" : "volume_up")
                    disabled: !levelControl.available
                    type: IconButton.Tonal
                    isRound: true
                    checked: levelControl.muted
                    Accessible.role: Accessible.Button
                    Accessible.name: (levelControl.muted ? "Activar " : "Silenciar ") + levelControl.label.toLowerCase()
                    Accessible.onPressAction: if (!disabled) clicked()
                    onClicked: Audio.setStreamMuted(levelControl.node, !levelControl.muted)
                }
            }

            CustomMouseArea {
                Layout.fillWidth: true
                implicitHeight: Tokens.padding.medium * 2
                visible: levelControl.available
                enabled: levelControl.adjustable
                onWheel: event => {
                    if (event.angleDelta.y)
                        levelControl.adjust(levelControl.level + Math.sign(event.angleDelta.y) * GlobalConfig.services.audioIncrement);
                }
                StyledSlider {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    implicitHeight: parent.implicitHeight
                    objectName: levelControl.objectName + "-slider"
                    to: Math.max(0.5, Math.min(2, GlobalConfig.services.maxVolume))
                    value: levelControl.level
                    Accessible.name: levelControl.label
                    activeFocusOnTab: enabled
                    Keys.onLeftPressed: levelControl.adjust(levelControl.level - GlobalConfig.services.audioIncrement)
                    Keys.onRightPressed: levelControl.adjust(levelControl.level + GlobalConfig.services.audioIncrement)
                    // StyledSlider emits normalized positions, even above 100 %.
                    onInteraction: value => levelControl.adjust(value * to)
                }
            }

            StyledRect {
                id: selector
                visible: levelControl.available || levelControl.canSelect
                Layout.fillWidth: true
                implicitHeight: currentDevice.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.medium
                color: levelControl.canSelect ? Colours.tPalette.m3surfaceContainerHighest : "transparent"

                StateLayer {
                    disabled: !levelControl.canSelect
                    Accessible.role: Accessible.Button
                    Accessible.expandable: levelControl.canSelect
                    Accessible.expanded: levelControl.expanded
                    Accessible.name: (levelControl.micro ? "Entrada" : "Salida") + " · " + currentDevice.text
                    Accessible.onPressAction: if (!disabled) levelControl.toggleDevices()
                    onClicked: levelControl.toggleDevices()
                }

                StyledText {
                    id: currentDevice
                    anchors.left: parent.left
                    anchors.right: chevron.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Tokens.padding.small
                    anchors.rightMargin: Tokens.spacing.small
                    text: levelControl.node?.description || (levelControl.canSelect ? "Seleccionar dispositivo" : "Sin dispositivo disponible")
                    textFormat: Text.PlainText
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
                MaterialIcon {
                    id: chevron
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padding.small
                    anchors.verticalCenter: parent.verticalCenter
                    visible: levelControl.canSelect
                    text: "expand_more"
                    rotation: levelControl.expanded ? 180 : 0
                    Behavior on rotation {
                        enabled: !Motion.reduced
                        Anim { type: Anim.FastSpatial }
                    }
                }
            }

            ListView {
                id: chooser

                objectName: levelControl.objectName + "-choices"
                readonly property bool revealed: levelControl.canSelect && levelControl.expanded
                readonly property int rowHeight: Math.max(36, currentDevice.implicitHeight + Tokens.padding.medium * 2)
                property real reveal: revealed ? 1 : 0
                Layout.fillWidth: true
                Layout.topMargin: -controls.spacing * (1 - reveal)
                Layout.preferredHeight: reveal * Math.min(4, count) * rowHeight
                clip: true
                enabled: revealed
                opacity: reveal
                boundsBehavior: Flickable.StopAtBounds
                StyledScrollBar.vertical: StyledScrollBar { flickable: chooser }

                // Keep only visible rows alive. Always open at the active node,
                // including when it is below the first four devices.
                model: revealed || reveal > 0 ? levelControl.devices : null
                currentIndex: count > 0 ? levelControl.devices.findIndex(d => d?.id === levelControl.node?.id) : -1
                highlightMoveDuration: 0
                onRevealChanged: if (reveal === 1) Qt.callLater(alignCurrent)
                function alignCurrent(): void {
                    if (revealed && currentIndex >= 0)
                        positionViewAtIndex(currentIndex, ListView.Contain);
                }

                Behavior on reveal {
                    enabled: Motion.transition !== "none"
                    NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic }
                }

                delegate: StyledRadioButton {
                    required property PwNode modelData
                    x: Tokens.padding.small
                    width: Math.max(1, chooser.width - Tokens.padding.small - Tokens.padding.medium)
                    height: chooser.rowHeight
                    ButtonGroup.group: choices
                    checked: levelControl.node?.id === modelData.id
                    text: modelData.description || modelData.name
                    onClicked: {
                        if (!chooser.revealed || !modelData?.ready || !modelData?.audio)
                            return;
                        levelControl.selected(modelData);
                        root.expandedSelector = null;
                    }
                }
            }
        }
    }
}

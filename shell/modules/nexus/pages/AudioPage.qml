pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Audio")
    summary: Audio.sink ? "Salida · " + (Audio.sink.description || Audio.sink.name) : "Sin salida de audio"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.medium

        // Per-app volumes
        NavRow {
            first: true
            last: true

            icon: "tune"
            text: Tr.tr("App volumes")
            subtext: Audio.streams.length === 0 ? Tr.tr("No apps playing audio") : Tr.trN("%n app playing audio", "%n apps playing audio", Audio.streams.length)
            onClicked: root.nState.openSubPage(1)
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.cappedWidth >= 750 ? 2 : 1
            uniformCellWidths: true
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 1
                spacing: Tokens.spacing.extraSmall / 2
                // Output
                SliderRow {
                    first: true
                    icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                    label: Tr.trCtx("Output", "audio output")
                    valueLabel: !Audio.sink?.audio ? "—" : Strings.percentOne(value)
                    value: Audio.volume
                    enabled: !!Audio.sink?.ready && !!Audio.sink?.audio && !Audio.muted
                    onMoved: v => Audio.setVolume(v)
                }

                ToggleRow {
                    text: "Silenciar salida"
                    disabled: !Audio.sink?.ready || !Audio.sink?.audio
                    subtext: disabled ? "Sin dispositivo de salida" : ""
                    checked: Audio.muted
                    onToggled: Audio.setStreamMuted(Audio.sink, checked)
                }

                AudioDeviceList {
                    nodes: Audio.sinks
                    currentId: Audio.sink?.id ?? -1
                    iconName: "speaker"
                    placeholderIcon: "speaker"
                    placeholderText: Tr.trCtx("No output devices", "no audio outputs")
                    onSelected: node => Audio.setAudioSink(node)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 1
                spacing: Tokens.spacing.extraSmall / 2
                // Input
                SliderRow {
                    first: true
                    icon: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
                    label: Tr.trCtx("Input", "audio input")
                    valueLabel: !Audio.source?.audio ? "—" : Strings.percentOne(value)
                    value: Audio.sourceVolume
                    enabled: !!Audio.source?.ready && !!Audio.source?.audio && !Audio.sourceMuted
                    onMoved: v => Audio.setSourceVolume(v)
                }

                ToggleRow {
                    text: "Silenciar micrófono"
                    disabled: !Audio.source?.ready || !Audio.source?.audio
                    subtext: disabled ? "Sin dispositivo de entrada" : ""
                    checked: Audio.sourceMuted
                    onToggled: Audio.setStreamMuted(Audio.source, checked)
                }

                AudioDeviceList {
                    nodes: Audio.sources
                    currentId: Audio.source?.id ?? -1
                    iconName: "mic"
                    placeholderIcon: "mic_off"
                    placeholderText: Tr.trCtx("No input devices", "no audio inputs")
                    onSelected: node => Audio.setAudioSource(node)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall / 2

            SectionHeader {
                text: "Control de volumen"
            }
            StepperRow {
                first: true
                label: "Paso de volumen (%)"
                subtext: "Rueda y flechas del teclado"
                value: Math.round(GlobalConfig.services.audioIncrement * 100)
                from: 1
                to: 50
                onMoved: v => GlobalConfig.services.audioIncrement = v / 100
            }
            StepperRow {
                last: true
                label: "Volumen máximo (%)"
                subtext: "Por encima del 100 % puede distorsionar"
                value: Math.round(GlobalConfig.services.maxVolume * 100)
                from: 50
                to: 200
                stepSize: 5
                onMoved: v => GlobalConfig.services.maxVolume = v / 100
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.images
import qs.services

StyledRect {
    id: root

    required property var lock
    property bool compact
    readonly property bool reveal: LockStyle.writable && LockStyle.showMedia && LockStyle.showTrack
    readonly property bool playing: !!Players.active?.isPlaying
    readonly property bool hasPlayer: !!Players.active

    implicitHeight: layout.implicitHeight + 2 * (compact ? Tokens.padding.medium : Tokens.padding.extraLarge)
    radius: Tokens.rounding.extraLarge
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.compact ? Tokens.padding.medium : Tokens.padding.extraLarge
        spacing: root.compact ? Tokens.spacing.small : Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium
            StyledRect {
                Layout.preferredWidth: root.compact ? 38 : 54
                Layout.preferredHeight: Layout.preferredWidth
                radius: Tokens.rounding.medium
                color: Colours.palette.m3secondaryContainer
                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.playing ? "graphic_eq" : "music_note"
                    color: Colours.palette.m3onSecondaryContainer
                    fontStyle: Tokens.font.icon.medium
                    fill: 1
                }
                // Do not request or animate old artwork after privacy changes.
                Loader {
                    anchors.fill: parent
                    active: root.reveal && root.hasPlayer
                    visible: active
                    sourceComponent: ClipRect {
                        radius: Tokens.rounding.medium
                        color: "transparent"
                        FadeImage {
                            anchors.fill: parent
                            source: Players.getArtUrl(Players.active)
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(120, 120)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall
                StyledText {
                    objectName: "lockTrack"
                    Layout.fillWidth: true
                    text: (root.reveal && Players.active?.trackTitle) || "Multimedia"
                    color: Colours.palette.m3onSurface
                    font: root.compact ? Tokens.font.title.small : Tokens.font.title.medium
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                StyledText {
                    objectName: "lockArtist"
                    Layout.fillWidth: true
                    text: (root.reveal && Players.active?.trackArtist) || (!root.hasPlayer ? "Sin reproducción" : root.playing ? "Reproduciendo" : "En pausa")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.extraSmall
            visible: root.hasPlayer
            IconButton {
                type: IconButton.Tonal
                icon: "skip_previous"
                Accessible.name: "Anterior"
                isRound: true
                shapeMorph: true
                disabled: !Players.active?.canGoPrevious
                onClicked: Players.active?.previous()
            }
            IconButton {
                icon: root.playing ? "pause" : "play_arrow"
                Accessible.name: root.playing ? "Pausar" : "Reproducir"
                isRound: true
                shapeMorph: true
                checked: root.playing
                disabled: !Players.active?.canTogglePlaying
                onClicked: Players.active?.togglePlaying()
                implicitWidth: implicitHeight + (root.compact ? Tokens.padding.large : Tokens.padding.largeIncreased * 2)
            }
            IconButton {
                type: IconButton.Tonal
                icon: "skip_next"
                Accessible.name: "Siguiente"
                isRound: true
                shapeMorph: true
                disabled: !Players.active?.canGoNext
                onClicked: Players.active?.next()
            }
        }
    }
}

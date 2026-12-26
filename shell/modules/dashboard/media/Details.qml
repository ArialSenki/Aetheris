pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell.Services.Mpris
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    property bool selected: true
    readonly property var player: Players.active
    readonly property bool controllable: !!player && player.canControl !== false && selected
    readonly property real playhead: player?.positionSupported ? player.position : -1
    readonly property real trackLength: player && player.lengthSupported !== false ? player.length : -1
    readonly property real levelValue: player?.volumeSupported ? player.volume : -1
    readonly property bool positionAvailable: Number.isFinite(playhead) && playhead >= 0
    readonly property bool hasUnknownLength: !Number.isFinite(trackLength) || trackLength <= 0 || trackLength > 2147483647
    readonly property bool seekable: controllable && !!player?.canSeek && positionAvailable && !hasUnknownLength
    readonly property bool canAdjustVolume: controllable && Number.isFinite(levelValue) && levelValue >= 0
    readonly property bool compact: width < 325
    property real previousVolume: 0.35

    onPlayerChanged: previousVolume = 0.35

    function jump(seconds: real): void {
        if (seekable && Number.isFinite(seconds))
            player.position = Math.min(player.length, Math.max(0, player.position + seconds));
    }

    function setVolume(value: real): void {
        if (!canAdjustVolume || !Number.isFinite(value)) return;
        const level = Math.min(1, Math.max(0, value));
        if (level === 0 && player.volume > 0) previousVolume = Math.min(1, player.volume);
        player.volume = level;
    }

    function lengthStr(length: real): string {
        if (!Number.isFinite(length) || length < 0 || length > 2147483647)
            return "--:--";

        const hours = Math.floor(length / 3600);
        const mins = Math.floor((length % 3600) / 60);
        const secs = Math.floor(length % 60).toString().padStart(2, "0");

        if (hours > 0)
            return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
        return `${mins}:${secs}`;
    }

    spacing: Tokens.spacing.extraSmall

    StyledText {
        Layout.fillWidth: true
        text: root.player?.trackTitle || Tr.tr("Unknown track")
        font: Tokens.font.title.large
        elide: Text.ElideRight
        animate: root.selected && Motion.transition !== "none"
    }

    StyledText {
        Layout.fillWidth: true
        text: root.player?.trackArtist || Tr.tr("Unknown artist")
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.title.medium
        elide: Text.ElideRight
        animate: root.selected && Motion.transition !== "none"
    }

    StyledText {
        Layout.fillWidth: true
        text: root.player?.trackAlbum || Tr.tr("Unknown album")
        color: Colours.palette.m3secondary
        font: Tokens.font.body.medium
        elide: Text.ElideRight
        animate: root.selected && Motion.transition !== "none"
    }

    RowLayout {
        Layout.topMargin: Tokens.spacing.large
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        TextMetrics {
            id: timeMetrics
            text: root.lengthStr(Math.max(root.positionAvailable ? root.playhead : 0, root.hasUnknownLength ? 0 : root.trackLength))
                .replace(/[1-9]/g, "0")
            font: Tokens.font.label.medium
        }

        StyledText {
            id: positionLabel
            Layout.preferredWidth: Math.max(44,timeMetrics.width)
            text: !root.positionAvailable ? "--:--" : root.lengthStr(positionSlider.dragging && positionSlider.sameTrack ?
                positionSlider.pos * root.trackLength : root.playhead)
            color: Colours.palette.m3onSurfaceVariant
            font: timeMetrics.font
            horizontalAlignment: Text.AlignHCenter
        }

        StyledSlider {
            id: positionSlider
            objectName: "mediaPosition"

            property var owner
            property var track
            readonly property bool sameTrack: !!owner && owner === root.player && owner.uniqueId === track
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            value: root.positionAvailable && !root.hasUnknownLength ? Math.min(1, root.playhead / root.trackLength) : 0
            Accessible.name: "Posición de reproducción"
            Accessible.description: positionLabel.text
            enabled: root.seekable
            activeFocusOnTab: enabled
            wavy: !Motion.reduced
            animateWave: enabled && !Motion.reduced && !!root.player?.isPlaying
            waveFrequency: 5
            waveDuration: 2000
            interactionOnMove: false
            // A new track or player may appear between press and release.
            onDraggingChanged: if (dragging) {
                owner = root.player;
                track = owner?.uniqueId;
            }
            onInteraction: value => {
                if (sameTrack && root.seekable && Number.isFinite(value))
                    root.player.position = Math.min(1, Math.max(0,value)) * root.trackLength;
                owner = null;
            }
            Keys.onLeftPressed: root.jump(-10)
            Keys.onRightPressed: root.jump(10)
            Keys.onUpPressed: root.jump(10)
            Keys.onDownPressed: root.jump(-10)
        }

        StyledText {
            Layout.preferredWidth: Math.max(44,timeMetrics.width)
            text: root.hasUnknownLength ? "--:--" : root.lengthStr(root.trackLength)
            color: Colours.palette.m3onSurfaceVariant
            font: timeMetrics.font
            horizontalAlignment: Text.AlignHCenter
        }
    }

    ButtonRow {
        Layout.topMargin: Tokens.spacing.large
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        Action {
            objectName: "mediaPrevious"
            icon: "skip_previous"
            labelText: "Anterior"
            disabled: !root.controllable || !root.player?.canGoPrevious
            onClicked: if (!disabled) root.player?.previous()
        }
        Action {
            objectName: "mediaRewind"
            icon: "replay_10"
            labelText: "Retroceder 10 segundos"
            disabled: !root.seekable || root.playhead <= 0
            onClicked: if (!disabled) root.jump(-10)
        }
        Action {
            objectName: "mediaPlay"
            type: IconButton.Filled
            icon: root.player?.isPlaying ? "pause" : "play_arrow"
            labelText: root.player?.isPlaying ? "Pausar" : "Reproducir"
            disabled: !root.controllable || !root.player?.canTogglePlaying
            fillWidth: true
            checked: !!root.player?.isPlaying
            onClicked: if (!disabled) root.player?.togglePlaying()
        }
        Action {
            objectName: "mediaForward"
            icon: "forward_10"
            labelText: "Avanzar 10 segundos"
            disabled: !root.seekable || root.playhead >= root.trackLength
            onClicked: if (!disabled) root.jump(10)
        }
        Action {
            objectName: "mediaNext"
            icon: "skip_next"
            labelText: "Siguiente"
            disabled: !root.controllable || !root.player?.canGoNext
            onClicked: if (!disabled) root.player?.next()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        spacing: Tokens.spacing.extraSmall

        Action {
            objectName: "mediaMute"
            type: IconButton.Text
            compact: true
            icon: !root.canAdjustVolume ? "volume_off" : root.levelValue <= 0 ? "volume_mute" :
                root.levelValue <= 0.5 ? "volume_down" : "volume_up"
            labelText: !root.canAdjustVolume ? "Volumen no disponible" : root.levelValue <= 0 ? "Activar sonido" : "Silenciar reproductor"
            disabled: !root.canAdjustVolume
            onClicked: if (!disabled) root.setVolume(root.levelValue > 0 ? 0 : root.previousVolume)
        }

        StyledSlider {
            id: volume
            objectName: "mediaVolume"
            property var owner
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            enabled: root.canAdjustVolume
            activeFocusOnTab: enabled
            value: enabled ? Math.min(1,root.levelValue) : 0
            Accessible.name: "Volumen del reproductor"
            Accessible.description: level.text
            interactionOnMove: false
            onDraggingChanged: if (dragging) owner = root.player
            onInteraction: value => {
                if (owner && owner === root.player) root.setVolume(value);
                owner = null;
            }
            Keys.onLeftPressed: root.setVolume(root.levelValue - 0.05)
            Keys.onRightPressed: root.setVolume(root.levelValue + 0.05)
            Keys.onUpPressed: root.setVolume(root.levelValue + 0.05)
            Keys.onDownPressed: root.setVolume(root.levelValue - 0.05)
        }

        StyledText {
            id: level
            Layout.preferredWidth: 55
            horizontalAlignment: Text.AlignHCenter
            font: Tokens.font.label.medium
            color: Colours.palette.m3onSurfaceVariant
            text: root.canAdjustVolume ? Math.round((volume.dragging && volume.owner === root.player ? volume.pos : root.levelValue) * 100) + " %" : "—"
        }

        Action {
            objectName: "mediaShuffle"
            type: IconButton.Text
            compact: true
            icon: "shuffle"
            labelText: checked ? "Desactivar reproducción aleatoria" : "Reproducción aleatoria"
            disabled: !root.controllable || !root.player?.shuffleSupported
            checked: !disabled && !!root.player?.shuffle
            onClicked: if (!disabled && root.player) root.player.shuffle = !root.player.shuffle
        }
        Action {
            objectName: "mediaLoop"
            type: IconButton.Text
            compact: true
            disabled: !root.controllable || !root.player?.loopSupported
            icon: !disabled && root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
            labelText: disabled ? "Repetición no disponible" : root.player?.loopState === MprisLoopState.Track ?
                "Repetir lista" : root.player?.loopState === MprisLoopState.Playlist ? "Desactivar repetición" : "Repetir pista"
            checked: !disabled && (root.player?.loopState === MprisLoopState.Track || root.player?.loopState === MprisLoopState.Playlist)
            onClicked: {
                if (disabled || !root.player) return;
                const current = root.player?.loopState;
                root.player.loopState = current === MprisLoopState.None ? MprisLoopState.Track :
                    current === MprisLoopState.Track ? MprisLoopState.Playlist : MprisLoopState.None;
            }
        }
    }

    component Action: IconButton {
        required property string labelText
        property bool compact: root.compact
        type: IconButton.Tonal
        isRound: true
        activeFocusOnTab: !disabled
        shapeMorph: !compact && !Motion.reduced
        radiusMorph: !Motion.reduced
        stateLayer.manualHoverOverride: activeFocus
        Accessible.role: Accessible.Button
        Accessible.name: labelText
        Accessible.onPressAction: if (!disabled) clicked()
        font: compact ? Tokens.font.icon.medium : Tokens.font.icon.large
        QQC.ToolTip.visible: hovered && !disabled
        QQC.ToolTip.text: labelText
        QQC.ToolTip.delay: 400
        Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
    }
}

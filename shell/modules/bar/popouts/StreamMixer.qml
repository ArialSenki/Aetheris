pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property var streams
    required property bool expanded
    signal toggle()
    property real reveal: expanded && keys.length ? 1 : 0
    readonly property var groups: {
        const playback = Object.create(null);
        for (const stream of root.streams) {
            if (!stream?.ready || !stream.audio || stream.audio.channels?.length === 0)
                continue;
            const props = stream.properties ?? {};
            // A capture stream must never be enabled from a playback slider.
            if (props["media.class"] !== "Stream/Output/Audio")
                continue;
            const key = String(props["application.id"] || props["application.process.binary"] || props["application.name"] || stream.id);
            if (!playback[key]) playback[key] = [];
            playback[key].push(stream);
        }
        return playback;
    }
    readonly property var keys: Object.keys(groups)
    onKeysChanged: if (!keys.length && expanded) toggle()
    spacing: 0

    Behavior on reveal {
        enabled: Motion.transition !== "none"
        NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic }
    }

    StyledRect {
        id: header
        objectName: "audio-mixer-toggle"
        Layout.fillWidth: true
        implicitHeight: Math.max(42, row.implicitHeight + 2 * Tokens.padding.small)
        radius: Tokens.rounding.large
        color: root.expanded ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        readonly property color ink: root.expanded ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
        enabled: !!root.keys.length
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.expandable: enabled
        Accessible.expanded: root.expanded
        Accessible.name: "Volumen por aplicación · " + summary.text
        Accessible.onPressAction: if (enabled) root.toggle()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.toggle(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.toggle(); }
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary

        StateLayer {
            disabled: !header.enabled
            onClicked: root.toggle()
        }
        RowLayout {
            id: row
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Tokens.padding.medium
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.small
            MaterialIcon {
                text: "tune"
                color: header.ink
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font: Tokens.font.label.large
                text: "Mezclador"
                color: header.ink
            }
            StyledText {
                id: summary
                Layout.maximumWidth: header.width * .46
                elide: Text.ElideRight
                font: Tokens.font.body.small
                color: header.ink
                text: !root.keys.length ? "Sin reproducción" : root.keys.length === 1 ? "1 aplicación" : root.keys.length + " aplicaciones"
            }
            MaterialIcon {
                visible: header.enabled
                text: "expand_more"
                rotation: Motion.reduced ? (root.expanded ? 180 : 0) : 180 * root.reveal
                color: header.ink
            }
        }
    }

    ListView {
        id: list
        objectName: "audio-mixer-list"
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.extraSmall * root.reveal
        Layout.preferredHeight: root.reveal * Math.max(0, Math.min(contentHeight, 266, Math.max(96, Screen.height - 485)))
        spacing: Tokens.spacing.extraSmall
        clip: true
        opacity: root.reveal
        enabled: root.expanded && count > 0
        boundsBehavior: Flickable.StopAtBounds
        StyledScrollBar.vertical: StyledScrollBar { flickable: list }

        model: ScriptModel {
            values: root.expanded || root.reveal > 0 ? root.keys : []
        }

        delegate: SliderRow {
            id: app
            required property string modelData
            required property int index
            readonly property var streams: root.groups[modelData] ?? []
            readonly property var playing: streams.filter(s => s?.ready && s.audio && !s.audio.muted)
            width: Math.max(1, list.width - (list.contentHeight > list.height ? Tokens.padding.medium : 0))
            objectName: "audio-group-" + modelData
            first: index === 0
            last: index === list.count - 1
            label: streams.length ? Audio.getStreamName(streams[0]) : ""
            muted: !playing.length
            value: (muted ? streams : playing).reduce((max, s) => Math.max(max, s?.audio?.volume ?? 0), 0)
            valueLabel: muted ? "Silencio" : Math.round(value * 100) + " %"
            icon: Icons.getVolumeIcon(value, muted)
            enabled: streams.length > 0
            canMute: true
            onMuteRequested: mute => {
                if (!enabled) return;
                for (const stream of streams)
                    Audio.setStreamMuted(stream, mute);
            }
            onMoved: level => {
                if (!enabled) return;
                for (const stream of playing)
                    Audio.setStreamVolume(stream, level);
            }
        }
    }
}

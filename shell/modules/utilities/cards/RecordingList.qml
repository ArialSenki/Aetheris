pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Models
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property var props
    required property ScreenState screenState

    function playbackCommand(path: string): var {
        const player = GlobalConfig.general.apps.playback;
        // An explicitly configured player takes precedence over the local fallback.
        if (player.length && (player.length !== 1 || player[0] !== "mpv"))
            return [...player, path];
        return ["/usr/bin/sh", "-c", 'if command -v mpv >/dev/null; then exec mpv -- "$1"; elif command -v ffplay >/dev/null; then exec ffplay -autoexit -loglevel error "$1"; else exec xdg-open "$1"; fi', "aetheris", path];
    }

    spacing: 0

    WrapperMouseArea {
        Layout.fillWidth: true

        cursorShape: Qt.PointingHandCursor
        onClicked: root.props.recordingListExpanded = !root.props.recordingListExpanded

        RowLayout {
            spacing: Tokens.spacing.medium

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                text: "list"
                fontStyle: Tokens.font.icon.large
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                text: list.count ? "Historial · " + list.count : "Historial"
                font: Tokens.font.body.medium
            }

            RecordingButton {
                actionLabel: root.props.recordingListExpanded ? "Contraer grabaciones" : "Expandir grabaciones"
                icon: root.props.recordingListExpanded ? "unfold_less" : "unfold_more"
                type: IconButton.Text
                label.animate: true
                onClicked: root.props.recordingListExpanded = !root.props.recordingListExpanded
            }
        }
    }

    StyledListView {
        id: list

        model: root.props.recordingListExpanded ? history.item : null
        Loader {
            id: history
            active: root.props.recordingListExpanded
            asynchronous: true
            sourceComponent: FileSystemModel {
                path: Paths.recsdir
                nameFilters: ["recording_*.mp4"]
                sortReverse: true
            }
        }

        Layout.fillWidth: true
        Layout.rightMargin: -Tokens.spacing.small
        enabled: root.props.recordingListExpanded
        implicitHeight: enabled ? Math.min((Tokens.font.body.large.pointSize + Tokens.padding.small) * 10, (root.screenState?.modelData?.height ?? 1080) * 0.19) : 0
        clip: true

        StyledScrollBar.vertical: StyledScrollBar {
            flickable: list
        }

        delegate: RowLayout {
            id: recording

            required property FileSystemEntry modelData
            readonly property string baseName: modelData.baseName

            anchors.left: list.contentItem.left
            anchors.right: list.contentItem.right
            anchors.rightMargin: Tokens.spacing.small
            spacing: Tokens.spacing.extraSmall

            StyledText {
                Layout.fillWidth: true
                Layout.rightMargin: Tokens.spacing.extraSmall
                id: recordedAt
                textFormat: Text.PlainText
                text: {
                    const time = recording.baseName;
                    const matches = time.match(/^recording_(\d{4})(\d{2})(\d{2})_(\d{2})-(\d{2})-(\d{2})/);
                    if (!matches)
                        return time;
                    const [year, month, day, hour, minute, second] = matches.slice(1).map(Number);
                    const date = new Date(year, month - 1, day, hour, minute, second);
                    const dateStr = date.toLocaleDateString(Qt.locale(), Locale.ShortFormat);
                    const timeStr = Tr.formatDateTime(date, Units.twelveHourClock ? "h:mm a" : "hh:mm");
                    return dateStr + " · " + timeStr;
                }
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }

            RecordingButton {
                actionLabel: "Reproducir grabación"
                Accessible.description: recordedAt.text
                icon: "play_arrow"
                type: IconButton.Text
                onClicked: {
                    if (!root.screenState || !root.enabled) return;
                    root.screenState.utilities = false;
                    root.screenState.sidebar = false;
                    Quickshell.execDetached(root.playbackCommand(recording.modelData.path));
                }
            }

            RecordingButton {
                actionLabel: "Abrir carpeta de grabaciones"
                Accessible.description: recordedAt.text
                icon: "folder"
                type: IconButton.Text
                onClicked: {
                    if (!root.screenState || !root.enabled) return;
                    root.screenState.utilities = false;
                    root.screenState.sidebar = false;
                    Quickshell.execDetached([...GlobalConfig.general.apps.explorer, recording.modelData.parentDir]);
                }
            }

            RecordingButton {
                actionLabel: "Eliminar grabación…"
                Accessible.description: recordedAt.text
                icon: "delete_forever"
                type: IconButton.Text
                label.color: Colours.palette.m3error
                stateLayer.color: Colours.palette.m3error
                onClicked: root.props.recordingConfirmDelete = recording.modelData.path
            }
        }

        add: Transition {
            Anim {
                type: Anim.DefaultEffects
                property: "opacity"
                from: 0
                to: 1
            }
        }

        remove: Transition {
            Anim {
                type: Anim.DefaultEffects
                property: "opacity"
                to: 0
            }
        }

        displaced: Transition {
            Anim {
                type: Anim.DefaultEffects
                property: "opacity"
                to: 1
            }
            Anim {
                property: "y"
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: list.enabled && list.count === 0
            text: history.status === Loader.Loading ? "Cargando…" : Tr.tr("No recordings found")
            color: Colours.palette.m3onSurfaceVariant
        }
    }

    component RecordingButton: IconButton {
        required property string actionLabel
        Accessible.name: actionLabel
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (enabled) clicked()
        activeFocusOnTab: true
        stateLayer.manualHoverOverride: activeFocus
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        QQC.ToolTip.text: actionLabel
        QQC.ToolTip.delay: 300
        QQC.ToolTip.visible: hovered && (root.screenState?.utilities || root.screenState?.sidebar)
    }
}

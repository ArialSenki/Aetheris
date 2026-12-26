pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.dashboard.dash as Dash
import qs.modules.launcher.services as Launcher

Loader {
    id: root

    required property bool sampling
    required property string kind
    required property var link
    required property ShellScreen screen

    sourceComponent: kind === "calendar" ? calendar : kind === "performance" ? performance :
        kind === "media" ? media : shortcut

    component Card: StyledRect {
        implicitWidth: 292
        radius: Tokens.rounding.extraLarge
        color: Qt.alpha(Colours.palette.m3surfaceContainer, .91)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, .58)
    }

    component Control: StyledRect {
        id: action
        required property string glyph
        required property string label
        property bool prominent: false
        signal triggered()
        implicitWidth: prominent ? 42 : 32
        implicitHeight: implicitWidth
        color: prominent ? Colours.palette.m3primaryContainer : "transparent"
        opacity: enabled ? 1 : .38
        radius: height / 2
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) triggered()
        StateLayer { onClicked: action.triggered() }
        MaterialIcon {
            anchors.centerIn: parent
            text: action.glyph
            fontStyle: action.prominent ? Tokens.font.icon.medium : Tokens.font.icon.small
            color: action.prominent ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
        }
    }

    Component {
        id: calendar
        Card {
            id: calendarCard
            implicitHeight: 278
            readonly property string today: Dash.LocalEvents.dateKey(Time.date)
            property int offset: 0
            readonly property date chosen: {
                const d = today.split("-");
                return new Date(Number(d[0]), Number(d[1]) - 1 + offset, 1);
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.formatDateTime(calendarCard.chosen, "MMMM yyyy")
                        font: Tokens.font.title.small
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 12
                        color: Colours.palette.m3primary
                        elide: Text.ElideRight
                    }
                    Control {
                        glyph: "chevron_left"
                        label: "Mes anterior"
                        enabled: calendarCard.chosen.getFullYear() > 100
                        onTriggered: calendarCard.offset--
                    }
                    Control {
                        glyph: "today"
                        label: "Volver al mes actual"
                        onTriggered: calendarCard.offset = 0
                    }
                    Control {
                        glyph: "chevron_right"
                        label: "Mes siguiente"
                        enabled: calendarCard.chosen.getFullYear() < 9999
                        onTriggered: calendarCard.offset++
                    }
                }
                Row {
                    id: week
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    Repeater {
                        model: 7
                        StyledText {
                            required property int index
                            width: week.width/7
                            horizontalAlignment: Text.AlignHCenter
                            text: Tr.locale.dayName((Tr.locale.firstDayOfWeek + index - 1) % 7 + 1, Locale.NarrowFormat)
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }
                }
                Grid {
                    id: grid
                    readonly property int firstDay: (calendarCard.chosen.getDay() + 7 - Tr.locale.firstDayOfWeek) % 7
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    Repeater {
                        model: 42
                        Item {
                            id: day
                            required property int index
                            readonly property date dayDate: new Date(calendarCard.chosen.getFullYear(),
                                calendarCard.chosen.getMonth(), 1 + index - grid.firstDay)
                            readonly property bool today: calendarCard.today === Dash.LocalEvents.dateKey(dayDate)
                            readonly property int entries: Dash.LocalEvents.events(dayDate).length
                            objectName: "desktopDay-" + Dash.LocalEvents.dateKey(dayDate)
                            width: grid.width / 7
                            height: grid.height / 6
                            Accessible.role: Accessible.StaticText
                            Accessible.name: Tr.formatDateTime(dayDate, "d MMMM yyyy") + (entries ? " · " + entries + " eventos" : "")
                            StyledRect {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height)
                                height: width
                                radius: height / 2
                                visible: day.today
                                color: Colours.palette.m3primaryContainer
                            }
                            StyledText {
                                anchors.centerIn: parent
                                text: day.dayDate.getDate()
                                font: Tokens.font.label.medium
                                color: day.today ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                opacity: day.dayDate.getMonth() === calendarCard.chosen.getMonth() ? 1 : .36
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: day.entries > 0
                                width: 4; height: 4; radius: 2
                                color: Colours.palette.m3tertiary
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: media
        Card {
            id: playback
            readonly property var player: Players.active
            implicitHeight: 152
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 4
                StyledText {
                    Layout.fillWidth: true
                    text: playback.player ? Players.getIdentity(playback.player) : "Multimedia"
                    textFormat: Text.PlainText
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3primary
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: playback.player?.trackTitle || (playback.player ? "Sin título" : "Nada en reproducción")
                    textFormat: Text.PlainText
                    font: Tokens.font.title.medium
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: playback.player?.trackArtist || playback.player?.trackAlbum || ""
                    textFormat: Text.PlainText
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Tokens.spacing.medium
                    Control {
                        glyph: "skip_previous"
                        label: "Anterior"
                        enabled: playback.player?.canGoPrevious ?? false
                        onTriggered: playback.player?.previous()
                    }
                    Control {
                        prominent: true
                        glyph: playback.player?.isPlaying ? "pause" : "play_arrow"
                        label: playback.player?.isPlaying ? "Pausar" : "Reproducir"
                        enabled: playback.player?.canTogglePlaying ?? false
                        onTriggered: playback.player?.togglePlaying()
                    }
                    Control {
                        glyph: "skip_next"
                        label: "Siguiente"
                        enabled: playback.player?.canGoNext ?? false
                        onTriggered: playback.player?.next()
                    }
                }
            }
        }
    }

    component Meter: RowLayout {
        id: meter
        required property string label
        required property real value
        required property color accent
        readonly property real fraction: Number.isFinite(value) ? Math.min(1, Math.max(0, value)) : 0
        Layout.fillWidth: true
        spacing: 12
        StyledText {
            Layout.preferredWidth: 62
            font: Tokens.font.label.medium
            text: meter.label
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 7
            radius: 4
            color: Colours.palette.m3surfaceContainerHighest
            Rectangle {
                height: parent.height
                width: parent.width * meter.fraction
                radius: 4
                color: meter.accent
                Behavior on width {
                    enabled: !Motion.reduced
                    NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic }
                }
            }
        }
        StyledText {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            font: Tokens.font.label.medium
            text: Number.isFinite(meter.value) ? Math.round(100 * meter.fraction) + " %" : "—"
            color: meter.accent
        }
    }

    Component {
        id: performance
        Card {
            implicitHeight: 152
            Loader {
                active: root.sampling
                sourceComponent: Item {
                    ServiceRef { service: Cpu }
                    ServiceRef { service: Memory }
                    ServiceRef { service: Storage }
                }
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                RowLayout {
                    spacing: 8
                    MaterialIcon {
                        text: "monitoring"
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.small
                    }
                    StyledText { text: "Rendimiento"; font: Tokens.font.title.medium }
                }
                Meter { label: "CPU"; value: Cpu.percentage; accent: Colours.palette.m3primary }
                Meter { label: "Memoria"; value: Memory.percentage; accent: Colours.palette.m3tertiary }
                Meter { label: "Disco"; value: Storage.primaryDisk?.perc ?? NaN; accent: Colours.palette.m3secondary }
            }
        }
    }

    Component {
        id: shortcut
        StyledRect {
            id: button
            readonly property string value: root.link?.value ?? ""
            readonly property string type: root.link?.type ?? ""
            readonly property var app: type === "app" ? StartMenu.visibleApps.find(row => row.app?.id === value)?.app ?? null : null
            readonly property string label: app?.name ?? (value === "/" ? "Sistema" : value.split("/").filter(Boolean).pop() || "")
            function open(): void {
                if (!DesktopSettings.validLink(type, value)) return;
                if (type === "app") {
                    if (app) Launcher.Apps.launch(app);
                } else {
                    Qt.openUrlExternally("file://" + value.split("/").map(encodeURIComponent).join("/"));
                }
            }
            implicitWidth: 100
            implicitHeight: 94
            radius: Tokens.rounding.large
            color: Qt.alpha(Colours.palette.m3surfaceContainer, hit.containsMouse ? .94 : .62)
            Accessible.role: Accessible.Button
            Accessible.name: label
            Accessible.onPressAction: open()
            StateLayer {
                id: hit
                disabled: button.type === "app" && !button.app
                onClicked: button.open()
            }
            Item {
                anchors.top: parent.top
                anchors.topMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                width: 38; height: 38
                scale: 1 + Motion.distance(hit.pressed ? -.07 : hit.containsMouse ? .07 : 0)
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                IconImage {
                    id: icon
                    anchors.fill: parent
                    asynchronous: true
                    source: Icons.entryIcon(button.app)
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: icon.status !== Image.Ready
                    text: button.type === "folder" ? "folder" : button.type === "file" ? "description" : "apps"
                    color: Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.builders.large.scale(1.25).build()
                }
            }
            StyledText {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 7
                width: parent.width - 8
                height: 36
                text: button.label
                textFormat: Text.PlainText
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                font: Tokens.font.label.medium
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}

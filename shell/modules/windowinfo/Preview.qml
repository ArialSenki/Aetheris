pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

StyledRect {
    id: root

    required property ShellScreen screen
    required property HyprlandToplevel client
    readonly property var info: client?.lastIpcObject
    readonly property var output: Quickshell.screens.find(s => s.name === client?.monitor?.name) ?? screen
    readonly property bool located: !!output && !!info?.at && info?.size?.[0] > 0 && info?.size?.[1] > 0
    readonly property rect geometry: located ? position(info.at, info.size, output) : Qt.rect(0, 0, 0, 0)

    // Hyprland window geometry and ShellScreen are both in logical coordinates.
    function position(at, size, monitor): rect {
        return Qt.rect(at[0] - monitor.x, at[1] - monitor.y, size[0], size[1]);
    }

    Layout.preferredWidth: Math.min(460, Math.max(210, (screen?.width ?? 0) - Tokens.sizes.winfo.detailsWidth - Tokens.padding.large * 8))
    Layout.fillHeight: true
    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.large
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            spacing: Tokens.spacing.medium
            MaterialIcon {
                text: "monitor"
                color: Colours.palette.m3primary
            }
            StyledText {
                Layout.fillWidth: true
                font: Tokens.font.title.medium
                text: root.output?.name || "Distribución"
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
            StyledText {
                visible: !!root.output
                text: root.output ? root.output.width + " × " + root.output.height : ""
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        Item {
            id: available
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property real ratio: root.output ? Math.max(0, Math.min(width / Math.max(1, root.output.width), height / Math.max(1, root.output.height))) : 0

            StyledRect {
                id: desktop
                anchors.centerIn: parent
                width: (root.output?.width ?? 0) * available.ratio
                height: (root.output?.height ?? 0) * available.ratio
                radius: Tokens.rounding.small
                color: Colours.tPalette.m3surfaceContainerLowest
                border.width: 1
                border.color: Colours.palette.m3outlineVariant
                clip: true

                StyledRect {
                    visible: root.located
                    x: root.geometry.x * available.ratio
                    y: root.geometry.y * available.ratio
                    width: root.geometry.width * available.ratio
                    height: root.geometry.height * available.ratio
                    radius: Math.min(width / 2, height / 2, Tokens.rounding.small)
                    color: Colours.palette.m3primaryContainer
                    border.width: 1
                    border.color: Colours.palette.m3primary

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: parent.width >= 48 && parent.height >= 48
                        text: "web_asset"
                        color: Colours.palette.m3onPrimaryContainer
                        fontStyle: Tokens.font.icon.large
                    }
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !root.located
                    text: "web_asset_off"
                    color: Colours.palette.m3outline
                    fontStyle: Tokens.font.icon.extraLarge
                }
            }
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.located ? root.geometry.width + " × " + root.geometry.height + "  ·  X " + root.geometry.x + "  ·  Y " + root.geometry.y : Tr.tr("No active client")
            font: Tokens.font.title.small
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Colours.palette.m3onSurfaceVariant
            text: root.located ? "Posición relativa a esta pantalla" : Tr.tr("Try switching to a window")
            font: Tokens.font.body.small
        }
    }
}

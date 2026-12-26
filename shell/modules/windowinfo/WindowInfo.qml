import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property HyprlandToplevel client

    readonly property int availableWidth: Math.max(0, (screen?.width ?? 0) - Tokens.padding.large * 4)
    visible: !SessionManager.locked
    enabled: visible
    implicitWidth: Math.min(availableWidth, child.implicitWidth + Tokens.padding.large * 2)
    implicitHeight: (screen?.height ?? 0) * Tokens.sizes.winfo.heightMult

    RowLayout {
        id: child

        anchors.fill: parent
        anchors.margins: Tokens.padding.large

        spacing: Tokens.spacing.medium

        Preview {
            visible: root.availableWidth >= Tokens.sizes.winfo.detailsWidth + 250
            screen: root.screen
            client: root.client
        }

        ColumnLayout {
            spacing: Tokens.spacing.medium

            Layout.preferredWidth: Math.min(Tokens.sizes.winfo.detailsWidth, root.availableWidth)
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledRect {
                Layout.fillWidth: true
                Layout.fillHeight: true

                color: Colours.tPalette.m3surfaceContainer
                radius: Tokens.rounding.large
                clip: true

                Details {
                    client: root.client
                }
            }

            StyledRect {
                Layout.fillWidth: true
                Layout.preferredHeight: buttons.implicitHeight

                color: Colours.tPalette.m3surfaceContainer
                radius: Tokens.rounding.large

                Buttons {
                    id: buttons

                    client: root.client
                }
            }
        }
    }
}

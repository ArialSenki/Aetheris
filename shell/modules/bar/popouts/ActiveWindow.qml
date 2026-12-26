import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property PopoutState popouts
    readonly property var client: popouts.client
    readonly property var info: client?.lastIpcObject
    readonly property string placement: !info ? "" : info.fullscreen === 2 ? "Pantalla completa"
        : info.fullscreen === 1 ? "Maximizada" : info.floating ? "Flotante" : "Mosaico"

    implicitWidth: root.client ? Math.max(248, Tokens.sizes.bar.windowPreviewSize) : 0
    implicitHeight: child.implicitHeight

    Column {
        id: child

        anchors.centerIn: parent
        width: parent.width
        spacing: Tokens.spacing.medium

        RowLayout {
            id: detailsRow

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Tokens.spacing.medium

            IconImage {
                id: icon

                asynchronous: true
                Layout.alignment: Qt.AlignVCenter
                implicitSize: details.implicitHeight
                source: Icons.getAppIcon(root.client?.lastIpcObject?.class ?? "", "image-missing")
            }

            ColumnLayout {
                id: details

                spacing: 0
                Layout.fillWidth: true

                StyledText {
                    Layout.fillWidth: true
                    text: root.client?.title || "Ventana activa"
                    font: Tokens.font.title.small
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.client?.lastIpcObject?.class ?? ""
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            Item {
                implicitWidth: expandIcon.implicitHeight + Tokens.padding.small
                implicitHeight: expandIcon.implicitHeight + Tokens.padding.small

                Layout.alignment: Qt.AlignVCenter

                StyledRect {
                    anchors.fill: parent
                    radius: Tokens.rounding.full
                    color: Colours.palette.m3secondaryContainer
                }

                StateLayer {
                    Accessible.name: "Detalles de la ventana"
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: root.popouts.detachRequested("winfo")
                    radius: Tokens.rounding.full
                    onClicked: root.popouts.detachRequested("winfo")
                }

                MaterialIcon {
                    id: expandIcon

                    anchors.centerIn: parent

                    text: "info"
                    color: Colours.palette.m3onSecondaryContainer

                    fontStyle: Tokens.font.icon.large
                }
            }
        }

        // A live screen capture here used to wake the GPU on every hover.
        // Reuse the compositor snapshot without requesting geometry updates.
        StyledRect {
            visible: !!root.info
            width: parent.width
            implicitHeight: summary.implicitHeight + 2 * Tokens.padding.small
            color: Colours.tPalette.m3surfaceContainerHigh
            radius: Tokens.rounding.medium

            RowLayout {
                id: summary
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small
                MaterialIcon {
                    text: root.info?.fullscreen ? "fullscreen" : root.info?.floating ? "filter_none" : "view_quilt"
                    color: Colours.palette.m3primary
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Tokens.font.label.medium
                    text: root.placement
                }
                StyledText {
                    text: root.info?.size?.length === 2 ? root.info.size.join(" × ") : ""
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }
        }
        StyledText {
            width: parent.width
            visible: !!text
            elide: Text.ElideRight
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
            text: [root.client?.workspace?.monitor?.name, root.client?.workspace?.name ? "Escritorio " + root.client.workspace.name : ""].filter(Boolean).join(" · ")
        }
    }
}

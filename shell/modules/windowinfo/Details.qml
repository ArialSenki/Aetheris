pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    required property HyprlandToplevel client
    readonly property var info: client?.lastIpcObject ?? ({})
    readonly property var monitor: client?.monitor
    readonly property string address: client?.address ? "0x" + String(client.address).replace(/^0x/i, "") : ""

    anchors.fill: parent
    anchors.margins: Tokens.padding.large
    spacing: Tokens.spacing.medium

    onClientChanged: {
        if (scroll)
            scroll.contentY = 0;
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        StyledRect {
            implicitWidth: implicitHeight
            implicitHeight: headingIcon.implicitHeight + Tokens.padding.large
            radius: Tokens.rounding.large
            color: Colours.palette.m3primaryContainer
            MaterialIcon {
                id: headingIcon
                anchors.centerIn: parent
                text: "web_asset"
                color: Colours.palette.m3onPrimaryContainer
                fontStyle: Tokens.font.icon.large
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                text: root.client?.title || root.info.class || Tr.tr("No active client")
                font: Tokens.font.title.medium
                maximumLineCount: 2
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                visible: !!root.client
                text: [root.info.class, root.info.xwayland ? "XWayland" : "Wayland"].filter(Boolean).join(" · ")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.client
        text: Tr.tr("Try switching to a window")
        color: Colours.palette.m3onSurfaceVariant
        wrapMode: Text.Wrap
    }

    Flickable {
        id: scroll
        visible: !!root.client
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: entries.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        StyledScrollBar.vertical: StyledScrollBar { flickable: scroll }

        Column {
            id: entries
            width: Math.max(0, scroll.width - Tokens.padding.medium)
            spacing: Tokens.spacing.extraSmall

            Heading { text: "Distribución" }
            Detail {
                icon: "desktop_windows"
                label: "Monitor"
                value: root.monitor ? `${root.monitor.name} (${root.monitor.id}) · ${root.monitor.x}, ${root.monitor.y}` : ""
            }
            Detail {
                icon: "speed"
                label: "Frecuencia"
                visible: root.monitor?.lastIpcObject?.refreshRate > 0
                value: Number(root.monitor?.lastIpcObject?.refreshRate ?? 0).toLocaleString(Qt.locale("es_ES"), "f", 2) + " Hz"
            }
            Detail {
                icon: "zoom_in"
                label: "Escala"
                visible: root.monitor?.lastIpcObject?.scale > 0
                value: Math.round((root.monitor?.lastIpcObject?.scale ?? 1) * 100) + " %"
            }
            Detail {
                icon: "workspaces"
                label: "Espacio"
                value: root.client?.workspace?.name ?? ""
            }
            Detail {
                icon: "resize"
                label: "Tamaño"
                value: root.info.size ? root.info.size.join(" × ") + " px" : ""
            }
            Detail {
                icon: "location_searching"
                label: "Posición"
                value: root.info.at?.join(", ") ?? ""
            }
            Detail {
                icon: "fullscreen"
                label: "Vista"
                value: {
                    const mode = root.info.floating ? "Flotante" : "Mosaico";
                    if (root.info.fullscreen === 1)
                        return mode + " · Maximizada";
                    if (root.info.fullscreen > 1)
                        return mode + " · Pantalla completa";
                    return mode;
                }
            }
            Detail {
                icon: "keep"
                label: "Fijada"
                value: root.info.pinned ? "Sí" : "No"
            }

            Heading { text: "Proceso" }
            Detail {
                icon: "account_tree"
                label: "PID"
                value: String(root.info.pid ?? "")
                copyable: true
            }
            Detail {
                icon: "location_on"
                label: "Dirección"
                value: root.address
                copyable: true
            }
            Detail {
                icon: "category"
                label: "Clase inicial"
                value: root.info.initialClass ?? ""
                copyable: true
            }
            Detail {
                icon: "page_header"
                label: "Título inicial"
                value: root.info.initialTitle ?? ""
                copyable: true
            }
        }
    }

    component Heading: StyledText {
        topPadding: Tokens.padding.small
        bottomPadding: Tokens.padding.extraSmall
        color: Colours.palette.m3primary
        font: Tokens.font.title.small
    }

    component Detail: RowLayout {
        id: detail
        required property string icon
        required property string label
        required property string value
        property bool copyable: false

        width: entries.width
        spacing: Tokens.spacing.small
        MaterialIcon {
            text: detail.icon
            fontStyle: Tokens.font.icon.medium
            color: Colours.palette.m3onSurfaceVariant
        }
        StyledText {
            Layout.preferredWidth: Math.min(120, detail.width * 0.32)
            text: detail.label
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
        }
        StyledText {
            Layout.fillWidth: true
            text: detail.value || "—"
            font: Tokens.font.body.small
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideMiddle
            HoverHandler { id: hover }
            QQC.ToolTip.visible: truncated && hover.hovered
            QQC.ToolTip.text: text
            QQC.ToolTip.delay: 300
        }
        IconButton {
            visible: detail.copyable
            disabled: !detail.value
            type: IconButton.Text
            icon: "content_copy"
            Accessible.name: "Copiar " + detail.label
            Accessible.role: Accessible.Button
            Accessible.onPressAction: if (visible && enabled && !disabled) clicked()
            QQC.ToolTip.visible: hovered && !disabled
            QQC.ToolTip.text: Accessible.name
            QQC.ToolTip.delay: 300
            onClicked: if (detail.value) Quickshell.execDetached(["wl-copy", "--", detail.value])
        }
    }
}

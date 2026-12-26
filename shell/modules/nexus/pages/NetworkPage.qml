pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    property bool changingWifi
    property string wifiError
    readonly property bool vpnBusy: VPN.connecting || VPN.disconnecting || !!VPN.pendingSwitchProvider

    title: Tr.tr("Network")
    summary: Nmcli.activeEthernet ? "Ethernet conectado" : Nmcli.active ? "Conectado a " + Nmcli.active.ssid : "Wi-Fi, Ethernet y VPN"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Timer {
            running: root.visible && !root.nState.subPageIdxStack.length && Nmcli.wifiEnabled
            repeat: true
            triggeredOnStart: true
            interval: Math.max(5000, GlobalConfig.nexus.networkRescanInterval)
            onTriggered: Nmcli.rescanWifi()
        }

        SectionHeader {
            first: true
            visible: Nmcli.hasAvailableEthernet
            text: "Por cable"
        }
        Loader {
            Layout.fillWidth: true
            active: Nmcli.hasAvailableEthernet
            visible: active
            asynchronous: true

            sourceComponent: EthernetSection {
                nState: root.nState
                cappedWidth: root.cappedWidth
            }
        }

        SectionHeader {
            first: !Nmcli.hasAvailableEthernet
            text: "Redes inalámbricas"
        }
        ToggleRow {
            first: true
            text: Tr.tr("Wi-Fi")
            subtext: root.changingWifi ? "Cambiando…" : root.wifiError || (!Nmcli.wifiEnabled ? "Desactivado" : Nmcli.pendingConnection ? "Conectando…" : Nmcli.scanning ? "Buscando redes…" : Nmcli.active ? Nmcli.active.ssid + " · Señal " + Nmcli.active.strength + " %" : Nmcli.networks.length === 1 ? "1 red disponible" : Nmcli.networks.length + " redes disponibles")
            font: Tokens.font.body.medium
            horizontalPadding: Tokens.padding.largeIncreased
            checked: Nmcli.wifiEnabled
            disabled: root.changingWifi || !!Nmcli.pendingConnection
            onToggled: {
                root.changingWifi = true;
                root.wifiError = "";
                Nmcli.enableWifi(checked, result => {
                    if (!root) return;
                    root.changingWifi = false;
                    if (!result?.success)
                        root.wifiError = "No se pudo cambiar el Wi-Fi";
                });
            }
        }

        NetworkList {
            Layout.bottomMargin: Nmcli.wifiEnabled ? 0 : -parent.spacing
            nState: root.nState
            enabled: Nmcli.wifiEnabled && !root.changingWifi
            limit: GlobalConfig.nexus.maxNetworksShown

            Behavior on Layout.bottomMargin {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        // Search and filter even when all networks fit in the compact list.
        RowButton {
            Layout.preferredHeight: Nmcli.wifiEnabled ? implicitHeight : 0
            clip: true

            icon: "manage_search"
            visible: Nmcli.wifiEnabled
            disabled: !visible
            // TRANSLATORS: %1 = number of networks found
            text: Tr.tr("Show all networks (%1)").arg(Nmcli.networks.length)
            trailingIcon: "chevron_right"
            onClicked: root.nState.openSubPage(5) // All networks sub-page

            Behavior on Layout.preferredHeight {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        // Saved networks button
        RowButton {
            icon: "bookmark"
            text: Tr.tr("Saved networks")
            subtext: Nmcli.savedConnectionSsids.length === 1 ? "1 red guardada" : Nmcli.savedConnectionSsids.length + " redes guardadas"
            trailingIcon: "chevron_right"
            onClicked: root.nState.openSubPage(6) // Saved networks sub-page
        }

        RowButton {
            last: true
            icon: "add"
            text: Tr.tr("Add network")
            disabled: !Nmcli.wifiEnabled
            onClicked: {
                root.nState.selectedNetworkSsid = "";
                root.nState.openSubPage(2);
            }
        }

        // ---- VPN -------------------------------------------------------------
        SectionHeader { text: "Conexiones privadas" }
        ToggleRow {
            Layout.fillWidth: true
            first: true
            text: Tr.tr("VPN")
            font: Tokens.font.body.medium
            horizontalPadding: Tokens.padding.largeIncreased
            checked: VPN.connected
            // Connectable as long as there's a provider and we're not mid-switch.
            disabled: root.vpnBusy || !VPN.selected
            subtext: !VPN.selected ? "Añade un proveedor para conectar" : VPN.connecting ? "Conectando…" : VPN.disconnecting ? "Desconectando…" : VPN.selected.displayName || VPN.selected.name
            onToggled: VPN.toggle()

            Timer {
                running: root.visible && !root.nState.subPageIdxStack.length && VPN.providers.length > 0
                repeat: true
                triggeredOnStart: true
                interval: 5000
                onTriggered: {
                    VPN.checkStatus();
                    if (VPN.connected)
                        VPN.refreshStats();
                }
            }
        }

        ItemList {
            id: providerList

            showList: true
            placeholderIcon: "add_circle"
            placeholderText: root.cappedWidth < 480 ? "Sin proveedores" : Tr.tr("No VPN providers configured")

            model: ScriptModel {
                values: [...VPN.providers]
            }

            delegate: Item {
                id: provider

                required property var modelData // QML types are annoying (causes null errors on destruction if typed correctly)
                required property int index
                readonly property bool isSelected: modelData?.id === VPN.selectedProvider
                readonly property bool isConnected: isSelected && VPN.connected

                anchors.left: providerList.list.contentItem.left
                anchors.right: providerList.list.contentItem.right
                implicitHeight: providerLayout.implicitHeight + providerLayout.anchors.margins * 2

                StateLayer {
                    disabled: provider.isSelected || root.vpnBusy || !provider.modelData
                    radius: Tokens.rounding.extraSmall
                    onClicked: {
                        if (!provider.isSelected)
                            VPN.setActiveProvider(provider.index);
                    }
                }

                RowLayout {
                    id: providerLayout

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: implicitHeight
                        implicitHeight: providerIcon.implicitHeight + Tokens.padding.small * 2
                        radius: Tokens.rounding.full
                        color: provider.isConnected ? Colours.palette.m3primaryContainer : provider.isSelected ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainerHighest

                        MaterialIcon {
                            id: providerIcon

                            anchors.centerIn: parent
                            text: provider.isConnected || provider.isSelected ? "vpn_key" : "vpn_key_off"
                            fill: provider.isConnected ? 1 : 0
                            color: provider.isConnected ? Colours.palette.m3onPrimaryContainer : provider.isSelected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.medium
                            animate: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: provider.modelData?.displayName || provider.modelData?.name || ""
                            font: Tokens.font.body.medium
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                if (!provider.isSelected)
                                    return Tr.tr("Tap to select");
                                if (VPN.connecting)
                                    return Tr.tr("Connecting...");
                                if (VPN.disconnecting)
                                    return Tr.tr("Disconnecting...");
                                switch (VPN.status.state) {
                                case "connected":
                                    return Tr.trCtx("Connected", "vpn state");
                                case "needs-auth":
                                    return VPN.status.reason ? Tr.trMarked(VPN.status.reason) : Tr.tr("Authentication required");
                                case "error":
                                    return VPN.status.reason ? Tr.trMarked(VPN.status.reason) : Tr.tr("An error occurred");
                                default:
                                    return Tr.tr("Selected");
                                }
                            }
                            color: {
                                if (!provider.isSelected)
                                    return Colours.palette.m3onSurfaceVariant;
                                switch (VPN.status.state) {
                                case "connected":
                                    return Colours.palette.m3primary;
                                case "needs-auth":
                                case "error":
                                    return Colours.palette.m3error;
                                default:
                                    return Colours.palette.m3secondary;
                                }
                            }
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                            animate: true
                        }
                    }

                    Item {
                        Layout.rightMargin: Tokens.spacing.small
                        opacity: provider.isConnected && root?.cappedWidth > Tokens.sizes.nexus.networkShowVpnDetailWidth ? 1 : 0
                        visible: opacity > 0

                        implicitWidth: provider.isConnected && root?.cappedWidth > Tokens.sizes.nexus.networkShowVpnDetailWidth ? providerDetailRow.implicitWidth : 0
                        implicitHeight: providerDetailRow.implicitHeight

                        Behavior on opacity {
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }

                        RowLayout {
                            id: providerDetailRow

                            anchors.right: parent.right
                            spacing: Tokens.spacing.large

                            ColumnLayout {
                                spacing: 0

                                StyledText {
                                    Layout.alignment: Qt.AlignRight
                                    text: Tr.trCtx("Interface", "network interface")
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.label.small
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignRight
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignRight
                                    text: VPN.interfaceName || "—"
                                    color: Colours.palette.m3outline
                                    font: Tokens.font.label.small
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            ColumnLayout {
                                spacing: 0

                                StyledText {
                                    Layout.alignment: Qt.AlignRight
                                    text: Tr.trCtx("Current ping", "round-trip latency to the VPN endpoint")
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.label.small
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignRight
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignRight
                                    spacing: Tokens.spacing.small

                                    StyledRect {
                                        Layout.alignment: Qt.AlignVCenter
                                        implicitWidth: Math.round(Tokens.font.body.small.pointSize * 0.7)
                                        implicitHeight: implicitWidth
                                        radius: Tokens.rounding.full
                                        visible: VPN.pingMs >= 0
                                        color: VPN.pingMs <= 80 ? Colours.palette.m3primary : VPN.pingMs <= 150 ? Colours.palette.m3tertiary : Colours.palette.m3error
                                    }

                                    StyledText {
                                        text: VPN.pingMs >= 0 ? Tr.tr("%1 ms").arg(VPN.pingMs) : "—"
                                        color: Colours.palette.m3outline
                                        font: Tokens.font.label.small
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }
                        }
                    }

                    IconButton {
                        implicitWidth: implicitHeight + (Tokens.padding.large - padding) * 2
                        type: IconButton.Tonal
                        isRound: true
                        icon: "edit"
                        disabled: root.vpnBusy || !provider.modelData
                        Accessible.name: "Editar proveedor VPN"
                        Accessible.role: Accessible.Button
                        Accessible.onPressAction: if (!disabled) clicked()
                        activeFocusOnTab: !disabled
                        border.width: activeFocus ? 2 : 0
                        border.color: Colours.palette.m3primary
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat && !disabled) clicked(); }
                        onClicked: {
                            root.nState.editingVpnIndex = provider.index;
                            root.nState.openSubPage(4); // Add/edit provider sub-page
                        }
                    }
                }
            }
        }

        // Add provider
        RowButton {
            last: true
            icon: "add"
            text: Tr.tr("Add provider")
            onClicked: {
                root.nState.editingVpnIndex = -1;
                root.nState.openSubPage(4); // Add/edit provider sub-page
            }
        }
    }
}

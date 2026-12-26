pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

// Detail / settings sub-page for the active Wi-Fi network. Reached by tapping
// the active network row (settings icon) on NetworkPage.
PageBase {
    id: root

    readonly property string ssid: nState.selectedNetworkSsid
    readonly property var ap: Nmcli.findNetwork(root.ssid)
    readonly property var details: Nmcli.wirelessDeviceDetails
    readonly property bool isActive: !!Nmcli.active && Nmcli.active.ssid === root.ssid

    readonly property bool ipLoaded: !!editor.original
    readonly property bool savingIp: editor.saving
    property bool disconnecting: false
    property bool autoconnect: true
    property bool savingAuto: false
    property bool forgetting: false
    property string notice
    readonly property string profileId: Nmcli.wifiUuid(root.ssid)
    property bool initialized: false
    onProfileIdChanged: {
        if (initialized) {
            forgetConfirmation.stop();
            notice = "";
        }
    }

    // Close if the network is no longer active (e.g. disconnected elsewhere).
    // ...But not when the page was opened from saved networks
    onApChanged: {
        if (root.initialized && !root.disconnecting && !root.forgetting && !nState.networkDetailsFromSaved && root.ipLoaded && !root.ap)
            nState.closeSubPage();
    }

    title: root.ssid || Tr.tr("Network")
    isSubPage: true

    Component.onCompleted: {
        initialized = true;
        Nmcli.getWirelessDeviceDetails("", () => {});
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Connections {
            target: root.nState
            function onSubPageClosed(): void {
                root.initialized = false;
                forgetConfirmation.stop();
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: !root.profileId ? "No se ha identificado un perfil único para esta red." : root.notice
            visible: !!text
            color: Colours.palette.m3error
            wrapMode: Text.WordWrap
        }

        RowButton {
            visible: !root.isActive && !!root.profileId
            disabled: !Nmcli.wifiEnabled || !!Nmcli.pendingConnection || root.disconnecting || root.forgetting || root.savingIp || root.savingAuto
            first: true
            last: true
            icon: "wifi"
            text: Nmcli.pendingConnection?.ssid === root.ssid ? "Conectando…" : "Conectar"
            subtext: !Nmcli.wifiEnabled ? "Activa el Wi-Fi para conectar" : root.ap ? "Utilizar la configuración guardada" : "Red fuera de alcance u oculta"
            Layout.bottomMargin: Tokens.spacing.medium
            onClicked: {
                root.notice = "";
                Nmcli.connectToNetwork(root.ssid, "", "", result => {
                    if (root && root.initialized && !result?.success)
                        root.notice = "No se pudo conectar con el perfil guardado.";
                });
            }
        }

        // ---- Action buttons --------------------------------------------------
        ButtonRow {
            Layout.bottomMargin: Tokens.spacing.large - parent.spacing
            Layout.alignment: Qt.AlignHCenter
            Layout.minimumWidth: Math.round(root.cappedWidth * (root.isActive ? 0.7 : 0.5))
            spacing: Tokens.spacing.small

            ButtonBase {
                id: forgetBtn

                fillWidth: true
                shapeMorph: root.isActive
                isRound: true
                inactiveColour: Colours.palette.m3errorContainer
                inactiveOnColour: Colours.palette.m3onErrorContainer

                implicitWidth: forgetLayout.implicitWidth + Tokens.padding.extraLarge * 2
                implicitHeight: forgetLayout.implicitHeight + Tokens.padding.medium * 2

                stateLayer.disabled: !!Nmcli.pendingConnection || root.disconnecting || root.forgetting || !root.profileId || root.savingAuto || root.savingIp

                Timer {
                    id: forgetConfirmation
                    interval: 8000
                }

                onClicked: {
                    if (!forgetConfirmation.running) {
                        forgetConfirmation.start();
                        return;
                    }
                    forgetConfirmation.stop();
                    root.forgetting = true;
                    Nmcli.forgetNetwork(root.ssid, result => {
                        if (!root || !root.initialized)
                            return;
                        root.forgetting = false;
                        if (result?.success)
                            root.nState.closeSubPage();
                        else
                            root.notice = "No se pudo eliminar el perfil.";
                    });
                }

                ColumnLayout {
                    id: forgetLayout

                    anchors.centerIn: parent
                    spacing: 0

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "delete"
                        color: forgetBtn.onColour
                        fontStyle: Tokens.font.icon.medium
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: forgetConfirmation.running ? "Confirmar" : Tr.tr("Forget")
                        color: forgetBtn.onColour
                    }
                }
            }

            ButtonBase {
                id: disconnectBtn
                disabled: root.disconnecting || root.forgetting || root.savingAuto || root.savingIp

                visible: root.isActive
                fillWidth: true
                shapeMorph: true
                isRound: true
                inactiveColour: Colours.palette.m3primaryContainer
                inactiveOnColour: Colours.palette.m3onPrimaryContainer

                implicitWidth: disconnectLayout.implicitWidth + Tokens.padding.extraLarge * 2
                implicitHeight: disconnectLayout.implicitHeight + Tokens.padding.medium * 2

                onClicked: {
                    root.disconnecting = true;
                    Nmcli.disconnectFromNetwork(result => {
                        if (!root || !root.initialized)
                            return;
                        root.disconnecting = false;
                        if (result?.success)
                            root.nState.closeSubPage();
                        else
                            root.notice = "No se pudo desconectar el Wi-Fi.";
                    });
                }

                ColumnLayout {
                    id: disconnectLayout

                    anchors.centerIn: parent
                    spacing: 0

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "link_off"
                        color: disconnectBtn.onColour
                        fontStyle: Tokens.font.icon.medium
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Disconnect")
                        color: disconnectBtn.onColour
                    }
                }
            }
        }

        // ---- Connection info (only shows when active) ---------------------------------
        SectionHeader {
            first: true
            text: Tr.tr("Connection")
            visible: root.isActive
        }

        InfoRow {
            first: true
            icon: "signal_wifi_4_bar"
            label: Tr.tr("Signal")
            value: root.ap ? Strings.percent(root.ap.strength) : "—"
            visible: root.isActive
        }

        InfoRow {
            icon: "lock"
            label: Tr.tr("Security")
            value: root.ap?.security || Tr.trCtx("Open", "wifi security type")
            visible: root.isActive
        }

        InfoRow {
            icon: "graphic_eq"
            label: Tr.tr("Frequency")
            // TRANSLATORS: %1 = channel frequency; MHz is a unit, leave it untranslated
            value: root.ap && root.ap.frequency > 0 ? Tr.tr("%1 MHz").arg(root.ap.frequency) : "—"
            visible: root.isActive
        }

        InfoRow {
            icon: "lan"
            label: Tr.tr("IP address")
            value: root.details?.ipAddress || "—"
            visible: root.isActive
        }

        InfoRow {
            icon: "router"
            label: Tr.tr("Gateway")
            value: root.details?.gateway || "—"
            visible: root.isActive
        }

        InfoRow {
            last: true
            icon: "memory"
            label: Tr.tr("MAC address")
            value: root.details?.macAddress || "—"
            visible: root.isActive
        }

        // ---- Behaviour -------------------------------------------------------
        SectionHeader {
            first: !root.isActive
            text: Tr.tr("Behaviour")
        }

        ToggleRow {
            Layout.fillWidth: true
            first: true
            last: true
            text: Tr.tr("Connect automatically")
            subtext: "Cuando esté al alcance"
            checked: root.autoconnect
            disabled: !root.ipLoaded || root.savingAuto || root.savingIp || root.forgetting || root.disconnecting || !root.profileId
            onToggled: {
                root.savingAuto = true;
                root.notice = "";
                const uuid = root.profileId;
                const previous = root.autoconnect;
                root.autoconnect = checked;
                Nmcli.setAutoconnect(root.ssid, checked, result => {
                    if (!root)
                        return;
                    root.savingAuto = false;
                    if (root.profileId !== uuid) return;
                    if (!result?.success) {
                        root.autoconnect = previous;
                        root.notice = "No se pudo cambiar la conexión automática.";
                    }
                });
            }
        }

        Ipv4Editor {
            id: editor
            profile: root.profileId
            byUuid: true
            enabled: !root.savingAuto && !root.forgetting && !root.disconnecting
            onLoaded: autoconnect => root.autoconnect = autoconnect
        }
    }
}

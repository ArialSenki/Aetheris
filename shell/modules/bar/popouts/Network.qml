pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property PopoutState popouts

    property string connectingToSsid: ""
    property string view: "wireless" // "wireless" or "ethernet"
    property string ethernetBusy: ""
    property string notice: ""
    property bool savedOnly
    property bool radioBusy
    property string disconnecting
    readonly property bool wifiBusy: !!Nmcli.pendingConnection || radioBusy || !!connectingToSsid || !!disconnecting
    readonly property var byName: {
        const points = Object.create(null);
        if (view === "wireless" && Nmcli.wifiEnabled)
            for (const point of Nmcli.networks)
                if (point?.ssid)
                    points[point.ssid] = point;
        return points;
    }
    readonly property var ambiguousNames: {
        const seen = new Set();
        const duplicates = new Set();
        for (const profile of Nmcli.wifiProfiles) {
            if (seen.has(profile.ssid)) duplicates.add(profile.ssid);
            seen.add(profile.ssid);
        }
        return duplicates;
    }
    readonly property var names: {
        if (view !== "wireless") return [];
        const points = byName;
        const list = savedOnly ? [...Nmcli.savedConnectionSsids] : Object.keys(points);
        return list.sort((a, b) => Number(!!points[b]?.active) - Number(!!points[a]?.active)
            || (points[b]?.strength ?? -1) - (points[a]?.strength ?? -1) || a.localeCompare(b));
    }
    function band(mhz: int): string {
        if (mhz >= 2400 && mhz < 2500) return "2,4 GHz";
        if (mhz >= 4900 && mhz < 5925) return "5 GHz";
        if (mhz >= 5925 && mhz < 7125) return "6 GHz";
        return "";
    }

    // A delegate can disappear when the user filters or the radio rescans.
    // Keep callbacks on the panel so the pending state is always released.
    function selectNetwork(ssid: string, point: var): void {
        if (!point || root.wifiBusy || !Nmcli.wifiEnabled || root.byName[ssid] !== point) return;
        root.notice = "";
        if (point.active) {
            root.disconnecting = ssid;
            Nmcli.disconnectFromNetwork(result => {
                if (!root) return;
                root.disconnecting = "";
                if (!result?.success)
                    root.notice = "No se pudo desconectar el Wi-Fi.";
            });
        } else {
            if (point.isSecure && !Nmcli.hasSavedProfile(ssid)) {
                root.popouts.passwordNetwork = { ssid: ssid, bssid: point.bssid };
                root.popouts.currentName = "wirelesspassword";
                return;
            }
            root.connectingToSsid = ssid;
            connectTimeout.restart();
            Nmcli.connectToNetwork(ssid, "", point.bssid, result => {
                if (!root || root.connectingToSsid !== ssid) return;
                if (result?.success && Nmcli.active?.ssid !== root.connectingToSsid) return;
                connectTimeout.stop();
                root.connectingToSsid = "";
                if (!result?.success)
                    root.notice = result?.needsPassword ? "Revisa la contraseña en Ajustes de red." : "No se pudo conectar. Revisa los ajustes de red.";
            });
        }
    }

    Timer {
        id: connectTimeout
        interval: 30000
        onTriggered: {
            root.connectingToSsid = "";
            root.notice = "No se ha podido confirmar la conexión.";
        }
    }

    spacing: Tokens.spacing.small
    width: Tokens.sizes.bar.networkWidth

    QuickHeader {
        title: "Red"
        icon: root.view === "wireless" ? "wifi" : "cable"
        description: root.view === "wireless" ? (Nmcli.active?.ssid ? "Wi-Fi · " + Nmcli.active.ssid : "Sin conexión Wi-Fi")
                                                  : Nmcli.activeEthernet?.iface || "Sin conexión por cable"
        settingsLabel: "Ajustes de red"
        onSettingsRequested: root.popouts.detachRequested("network")
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small
        Repeater {
            model: ["wireless", "ethernet"]
            IconTextButton {
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                type: IconTextButton.Tonal
                isRound: true
                text: modelData === "wireless" ? "Wi-Fi" : "Ethernet"
                icon: modelData === "wireless" ? "wifi" : "cable"
                checked: root.view === modelData
                Accessible.name: text
                Accessible.role: Accessible.PageTab
                Accessible.selected: checked
                Accessible.onPressAction: clicked()
                onClicked: {
                    root.notice = "";
                    root.view = modelData;
                }
            }
        }
    }

    QuickToggle {
        visible: root.view === "wireless"
        Layout.preferredHeight: visible ? implicitHeight : 0
        label: "Wi-Fi"
        icon: checked ? "wifi" : "wifi_off"
        checked: Nmcli.wifiEnabled
        disabled: root.wifiBusy
        onToggled: value => {
            if (root.wifiBusy) return;
            root.radioBusy = true;
            root.notice = "";
            Nmcli.enableWifi(value, result => {
                if (!root) return;
                root.radioBusy = false;
                if (!result?.success)
                    root.notice = "No se pudo cambiar el estado del Wi-Fi.";
            });
        }
    }

    RowLayout {
        visible: root.view === "wireless"
        Layout.fillWidth: true
        Layout.topMargin: visible ? Tokens.spacing.small : 0
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.savedOnly ? (root.names.length === 1 ? "1 red guardada" : root.names.length + " redes guardadas")
                : !Nmcli.wifiEnabled ? "Wi-Fi desactivado" : Tr.trN("%n network available", "%n networks available", root.names.length)
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }
        TextButton {
            objectName: "network-saved-filter"
            text: "Guardadas"
            checked: root.savedOnly
            type: TextButton.Tonal
            isRound: true
            Accessible.role: Accessible.CheckBox
            Accessible.checked: checked
            Accessible.name: "Mostrar solo redes guardadas"
            Accessible.onPressAction: clicked()
            onClicked: {
                root.savedOnly = !root.savedOnly;
                networkItemList.positionViewAtBeginning();
            }
        }
    }

    ListView {
        id: networkItemList
        Layout.fillWidth: true
        visible: root.view === "wireless" && count > 0
        implicitHeight: Math.max(0, Math.min(290, Math.max(108, Screen.height - 365), contentHeight))
        spacing: Tokens.spacing.small
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        StyledScrollBar.vertical: StyledScrollBar { flickable: networkItemList }

        objectName: "network-wireless-list"
        model: ScriptModel { values: root.names }

        delegate: DeviceRow {
            id: networkItem
            required property string modelData
            readonly property var point: root.byName[modelData]
            readonly property bool ambiguous: root.ambiguousNames.has(modelData)
            width: networkItemList.width - (networkItemList.contentHeight > networkItemList.height ? Tokens.padding.medium : 0)

            visible: root.view === "wireless"
            loading: root.connectingToSsid === modelData || Nmcli.pendingConnection?.ssid === modelData || root.disconnecting === modelData
            disabled: root.wifiBusy || !Nmcli.wifiEnabled || !point || (ambiguous && !connected)
            connected: !!point?.active
            title: modelData
            saved: !connected && !root.savedOnly && Nmcli.hasSavedProfile(modelData)
            icon: point ? Icons.getNetworkIcon(point.strength, point.isSecure) : "signal_wifi_off"
            detail: {
                if (loading)
                    return root.disconnecting === modelData ? "Desconectando…" : "Conectando…";
                if (!point) return Nmcli.wifiEnabled ? "Fuera de alcance" : "Wi-Fi desactivado";
                if (ambiguous && !connected) return "Varios perfiles · Revisa Ajustes";
                const security = point.isSecure ? point.security : "Abierta";
                return [root.band(point.frequency), point.strength + " %", security].filter(Boolean).join(" · ");
            }

            onAction: if (!disabled && !loading && point) root.selectNetwork(modelData, point)
        }
    }

    StyledRect {
        visible: root.view === "wireless"
        Layout.preferredHeight: visible ? implicitHeight : 0
        Layout.topMargin: visible ? Tokens.spacing.small : 0
        Layout.fillWidth: true
        implicitHeight: rescanBtn.implicitHeight + Tokens.padding.medium * 2

        radius: Tokens.rounding.full
        color: Colours.palette.m3primaryContainer
        opacity: Nmcli.wifiEnabled && !root.wifiBusy ? 1 : 0.5
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }

        StateLayer {
            color: Colours.palette.m3onPrimaryContainer
            disabled: Nmcli.scanning || root.wifiBusy || !Nmcli.wifiEnabled
            Accessible.role: Accessible.Button
            Accessible.name: "Buscar redes"
            Accessible.onPressAction: if (!disabled) Nmcli.rescanWifi()
            onClicked: Nmcli.rescanWifi()
        }

        RowLayout {
            id: rescanBtn

            anchors.centerIn: parent
            spacing: Tokens.spacing.small
            opacity: Nmcli.scanning ? 0 : 1

            MaterialIcon {
                id: scanIcon

                Layout.topMargin: Math.round(fontInfo.pointSize * 0.0575)
                animate: true
                text: "wifi_find"
                color: Colours.palette.m3onPrimaryContainer
            }

            StyledText {
                Layout.topMargin: -Math.round(scanIcon.fontInfo.pointSize * 0.0575)
                text: Tr.tr("Rescan networks")
                color: Colours.palette.m3onPrimaryContainer
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        CircularIndicator {
            anchors.centerIn: parent
            strokeWidth: Tokens.padding.extraSmall / 2
            bgColour: "transparent"
            implicitSize: parent.implicitHeight - Tokens.padding.large
            running: Nmcli.scanning
        }
    }

    StyledText {
        visible: root.view === "ethernet"
        Layout.preferredHeight: visible ? implicitHeight : 0
        Layout.topMargin: visible ? Tokens.spacing.small : 0
        Layout.rightMargin: Tokens.padding.extraSmall
        text: Tr.trN("%n device available", "%n devices available", Nmcli.ethernetDevices.length)
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    ListView {
        id: ethernetItemList
        Layout.fillWidth: true
        visible: root.view === "ethernet" && count > 0
        implicitHeight: Math.max(0, Math.min(290, Math.max(108, Screen.height - 365), contentHeight))
        spacing: Tokens.spacing.small
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        StyledScrollBar.vertical: StyledScrollBar { flickable: ethernetItemList }

        model: ScriptModel {
            values: root.view !== "ethernet" ? [] : [...Nmcli.ethernetDevices].sort((a, b) => {
                if (a.connected !== b.connected)
                    return b.connected - a.connected;
                return (a.iface || "").localeCompare(b.iface || "");
            })
        }

        delegate: DeviceRow {
            id: ethernetItem
            required property var modelData
            width: ethernetItemList.width - (ethernetItemList.contentHeight > ethernetItemList.height ? Tokens.padding.medium : 0)

            visible: root.view === "ethernet"
            loading: !!root.ethernetBusy && root.ethernetBusy === modelData.iface
            disabled: !!root.ethernetBusy || !modelData.iface || (connected && !modelData.connection) || modelData.state === "unavailable"
            connected: modelData.connected
            title: modelData.iface || "Ethernet"
            icon: "cable"
            detail: loading ? "Actualizando…" : connected
                ? [modelData.connection || "Conectada", Nmcli.activeEthernet?.iface === modelData.iface ? Nmcli.ethernetSpeed : ""].filter(Boolean).join(" · ")
                : modelData.state === "unavailable" ? "Sin cable" : "Disponible"

            onAction: {
                root.ethernetBusy = ethernetItem.modelData.iface;
                root.notice = "";
                const done = result => {
                    if (!root)
                        return;
                    root.ethernetBusy = "";
                    if (!result?.success)
                        root.notice = "No se pudo cambiar la conexión Ethernet.";
                };
                if (ethernetItem.modelData.connected)
                    Nmcli.disconnectEthernet(ethernetItem.modelData.connection, done);
                else
                    Nmcli.connectEthernet(ethernetItem.modelData.connection || "", ethernetItem.modelData.iface, done);
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: !!root.notice
        text: root.notice
        color: Colours.palette.m3error
        wrapMode: Text.WordWrap
        font: Tokens.font.body.small
    }

    Connections {
        target: Nmcli
        function onActiveChanged(): void {
            if (Nmcli.active && root.connectingToSsid === Nmcli.active.ssid) {
                connectTimeout.stop();
                root.connectingToSsid = "";
            }
        }
    }
}

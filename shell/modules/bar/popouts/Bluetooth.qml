pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property PopoutState popouts

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool toggling: adapter?.state === BluetoothAdapterState.Enabling || adapter?.state === BluetoothAdapterState.Disabling
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property var devices: adapter?.enabled ? adapter.devices.values : []
    readonly property int pairedCount: devices.filter(d => d.paired).length
    property bool pairedOnly
    property BluetoothDevice pendingForget
    onAdapterChanged: {
        pendingForget = null;
        pairedOnly = false;
    }
    onPairedCountChanged: if (!pairedCount) pairedOnly = false
    onDevicesChanged: if (pendingForget && !devices.includes(pendingForget)) pendingForget = null
    onEnabledChanged: if (!enabled && pendingForget) {
        forgetTimeout.stop();
        pendingForget = null;
    }
    Timer {
        interval: 8000
        id: forgetTimeout
        onTriggered: root.pendingForget = null
    }

    width: Tokens.sizes.bar.networkWidth
    spacing: Tokens.spacing.small

    QuickHeader {
        icon: "bluetooth"
        title: "Bluetooth"
        settingsLabel: "Ajustes de Bluetooth"
        onSettingsRequested: root.popouts.detachRequested("bluetooth")
        description: {
            if (!Bluetooth.defaultAdapter)
                return "Sin adaptador";
            if (root.blocked)
                return "Bloqueado por el sistema";
            if (root.toggling)
                return root.adapter.state === BluetoothAdapterState.Enabling ? "Activando…" : "Desactivando…";
            if (!root.adapter.enabled)
                return "Desactivado";
            const connected = root.devices.filter(d => d.connected).length;
            if (connected)
                return connected === 1 ? "1 dispositivo conectado" : connected + " dispositivos conectados";
            return root.devices.length ? "Sin conexiones activas" : "No se ven dispositivos";
        }
    }

    QuickToggle {
        label: "Bluetooth"
        icon: checked ? "bluetooth_connected" : "bluetooth_disabled"
        supportingText: root.adapter?.name || ""
        disabled: !root.adapter || root.toggling || root.blocked
        checked: root.adapter?.enabled ?? false
        onToggled: value => {
            root.pendingForget = null;
            if (root.adapter && !disabled)
                root.adapter.enabled = value;
        }
    }

    QuickToggle {
        label: "Buscar dispositivos"
        icon: "bluetooth_searching"
        disabled: !root.adapter?.enabled || root.toggling || root.blocked
        checked: root.adapter?.discovering ?? false
        onToggled: value => {
            if (root.adapter?.enabled && !disabled) {
                root.pairedOnly = false;
                root.adapter.discovering = value;
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        visible: !!root.adapter?.enabled
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.adapter?.discovering ? "Buscando…" : Tr.trN("%n device available", "%n devices available", deviceList.count)
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.medium
        }
        TextButton {
            objectName: "bt-paired-filter"
            visible: root.pairedCount > 0
            text: "Vinculados"
            type: TextButton.Tonal
            isRound: true
            checked: root.pairedOnly
            Accessible.role: Accessible.CheckBox
            Accessible.name: "Mostrar solo dispositivos vinculados"
            Accessible.checked: checked
            Accessible.onPressAction: clicked()
            onClicked: {
                root.pendingForget = null;
                root.pairedOnly = !root.pairedOnly;
            }
        }
    }

    ListView {
        id: deviceList
        Layout.fillWidth: true
        visible: !!Bluetooth.defaultAdapter?.enabled && count > 0
        implicitHeight: Math.max(0, Math.min(290, Math.max(108, Screen.height - (root.pendingForget ? 460 : 350)), contentHeight))
        spacing: Tokens.spacing.small
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        StyledScrollBar.vertical: StyledScrollBar { flickable: deviceList }

        model: ScriptModel {
            // Connected/paired devices first, then devices that report their own name, and unnamed ones last
            values: root.devices.filter(d => !root.pairedOnly || d.paired)
                .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)
                    || (!a.deviceName - !b.deviceName) || (a.name || a.address).localeCompare(b.name || b.address))
        }

        delegate: DeviceRow {
            id: device

            required property BluetoothDevice modelData
            width: deviceList.width - (deviceList.contentHeight > deviceList.height ? Tokens.padding.medium : 0)

            disabled: root.toggling || root.blocked || !root.adapter?.enabled
            title: modelData.name || modelData.address
            icon: Icons.getBluetoothIcon(modelData.icon)
            connected: modelData.connected
            pairingAction: !modelData.paired && !connected
            canForget: modelData.paired
            loading: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
            warning: connected && modelData.batteryAvailable && modelData.battery < 0.2
            detail: {
                if (modelData.pairing)
                    return "Vinculando…";
                if (loading)
                    return modelData.state === BluetoothDeviceState.Connecting ? "Conectando…" : "Desconectando…";
                if (connected)
                    return modelData.batteryAvailable ? "Conectado · " + Math.round(modelData.battery * 100) + " %" : "Conectado";
                return modelData.paired ? "Vinculado" : "Disponible para vincular";
            }

            onAction: {
                if (disabled || loading || !modelData || modelData.adapter !== root.adapter) return;
                if (pairingAction)
                    modelData.pair();
                else
                    modelData.connected = !modelData.connected;
            }

            onForget: {
                root.pendingForget = modelData;
                forgetTimeout.restart();
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: !!root.pendingForget && !!Bluetooth.defaultAdapter?.enabled
        spacing: Tokens.spacing.small

        StyledText {
            Layout.fillWidth: true
            text: "¿Olvidar " + (root.pendingForget?.name ?? "") + "?"
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.fillWidth: true
            TextButton {
                Layout.fillWidth: true
                type: TextButton.Tonal
                text: "Cancelar"
                onClicked: root.pendingForget = null
            }
            TextButton {
                Layout.fillWidth: true
                text: "Olvidar"
                inactiveColour: Colours.palette.m3errorContainer
                inactiveOnColour: Colours.palette.m3onErrorContainer
                disabled: !root.pendingForget?.paired
                onClicked: {
                    const device = root.pendingForget;
                    root.pendingForget = null;
                    if (device?.paired && device.adapter === root.adapter && root.adapter?.enabled)
                        device.forget();
                }
            }
        }
    }

}

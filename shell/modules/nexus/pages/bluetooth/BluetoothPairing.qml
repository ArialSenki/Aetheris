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
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    property BluetoothDevice pairingDevice

    property BluetoothAdapter ownScan
    readonly property bool searching: adapter?.discovering ?? false

    function startScan(): void {
        if (visible && adapter?.enabled && !searching) {
            ownScan = adapter;
            adapter.discovering = true;
        }
    }

    // Do not stop a scan already running in the taskbar when this page opened.
    function releaseScan(): void {
        if (ownScan?.enabled)
            ownScan.discovering = false;
        ownScan = null;
    }

    title: cappedWidth < 455 ? "Vincular" : Tr.tr("Pair new device")
    isSubPage: true

    summary: searching ? "Buscando dispositivos cercanos…" : "Búsqueda detenida"
    Component.onCompleted: startScan()
    Component.onDestruction: releaseScan()
    onVisibleChanged: visible ? startScan() : releaseScan()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Connections {
            function onEnabledChanged(): void {
                if (root.adapter && !root.adapter.enabled)
                    root.nState.closeSubPage();
            }

            target: root.adapter
        }

        Connections {
            function onPairedChanged(): void {
                if (root.visible && root.pairingDevice?.paired)
                    root.nState.closeSubPage();
            }

            target: root.pairingDevice
        }

        RowButton {
            first: true
            icon: root.searching ? "pause" : "bluetooth_searching"
            text: root.searching ? "Pausar búsqueda" : "Buscar dispositivos"
            disabled: !root.adapter?.enabled
            onClicked: {
                if (root.searching) {
                    root.adapter.discovering = false;
                    root.ownScan = null;
                } else {
                    root.startScan();
                }
            }
        }

        ItemList {
            id: deviceList

            Layout.fillWidth: true
            showList: true
            extraHeight: scanIndicator.implicitHeight
            last: true
            placeholderIcon: "bluetooth_searching"
            placeholderText: root.searching ? "Buscando…" : "Sin dispositivos"
            list.anchors.top: scanIndicator.bottom

            model: ScriptModel {
                values: (root.adapter?.devices.values ?? []).filter(d => !d.paired).sort((a, b) => (b.pairing - a.pairing) || (!a.deviceName - !b.deviceName) || a.name.localeCompare(b.name) || a.address.localeCompare(b.address))
            }

            delegate: Item {
                id: newDevice

                required property BluetoothDevice modelData
                required property int index
                property real textOpacity: modelData?.pairing ? 0.5 : 1

                anchors.left: deviceList.list.contentItem.left
                anchors.right: deviceList.list.contentItem.right
                implicitHeight: newLayout.implicitHeight + newLayout.anchors.margins * 2

                Behavior on textOpacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                StateLayer {
                    radius: Tokens.rounding.extraSmall
                    bottomLeftRadius: newDevice.index === deviceList?.list.count - 1 ? Tokens.rounding.extraLarge : radius
                    bottomRightRadius: newDevice.index === deviceList?.list.count - 1 ? Tokens.rounding.extraLarge : radius
                    disabled: !newDevice.modelData || !root.adapter?.enabled || !!root.pairingDevice?.pairing || newDevice.modelData.pairing
                    activeFocusOnTab: enabled
                    manualHoverOverride: activeFocus
                    Accessible.role: Accessible.Button
                    Accessible.name: "Vincular " + (newDevice.modelData?.name || newDevice.modelData?.address || "")
                    Accessible.onPressAction: if (enabled) clicked(null)
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(null); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(null); }

                    onClicked: {
                        root.pairingDevice = newDevice.modelData;
                        newDevice.modelData?.pair();
                    }
                }

                RowLayout {
                    id: newLayout

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: Icons.getBluetoothIcon(newDevice.modelData?.icon ?? "")
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                        opacity: newDevice.textOpacity
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        opacity: newDevice.textOpacity

                        StyledText {
                            Layout.fillWidth: true
                            text: newDevice.modelData?.name || Tr.tr("Unknown device")
                            font: Tokens.font.body.small
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: newDevice.modelData?.pairing ? Tr.tr("Pairing...") : (newDevice.modelData?.address ?? "")
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                            animate: true
                        }
                    }

                    Loader {
                        asynchronous: true
                        active: opacity > 0
                        opacity: newDevice.modelData?.pairing ? 1 : 0

                        sourceComponent: LoadingIndicator {
                            implicitSize: Math.round(Tokens.font.icon.medium.pointSize * 1.3)
                        }

                        Behavior on opacity {
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }
                    }
                }
            }

            StyledProgressBar {
                id: scanIndicator

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 1
                implicitHeight: root.searching ? Tokens.rounding.extraSmall : 0
                indeterminate: root.searching
                visible: implicitHeight > 0

                Behavior on implicitHeight {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }
    }
}

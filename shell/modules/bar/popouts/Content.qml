pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar.popouts.kblayout
import qs.modules.bar.components as BarComponents

Item {
    id: root

    required property PopoutState popouts
    readonly property Popout currentPopout: content.children.find(c => c.shouldBeActive) ?? null
    readonly property Item current: currentPopout?.item ?? null

    implicitWidth: currentPopout?.implicitWidth > 0 ? currentPopout.implicitWidth + Tokens.padding.large * 2 : 0
    implicitHeight: currentPopout?.implicitHeight > 0 ? currentPopout.implicitHeight + Tokens.padding.large * 2 : 0

    Item {
        id: content

        anchors.fill: parent
        anchors.margins: Tokens.padding.large

        Popout {
            name: "task"
            sourceComponent: BarComponents.TaskPreview {
                task: root.popouts.task
            }
        }

        Popout {
            name: "activewindow"
            sourceComponent: ActiveWindow {
                popouts: root.popouts
            }
        }

        Popout {
            name: "network"
            sourceComponent: Network {
                popouts: root.popouts
                view: Nmcli.activeEthernet ? "ethernet" : "wireless"
            }
        }

        Popout {
            name: "wirelesspassword"
            sourceComponent: WirelessPassword {
                popouts: root.popouts
                network: root.popouts.passwordNetwork
            }
        }

        Popout {
            name: "bluetooth"
            sourceComponent: Bluetooth {
                popouts: root.popouts
            }
        }

        Popout {
            name: "battery"
            sourceComponent: Battery {}
        }

        Popout {
            name: "audio"
            sourceComponent: AudioPopout {
                popouts: root.popouts
            }
        }

        Popout {
            name: "kblayout"
            sourceComponent: KbLayout {}
        }

        Popout {
            name: "lockstatus"
            sourceComponent: LockStatus {}
        }

        Repeater {
            model: ScriptModel {
                // Match the exact item, including when two instances share the same id.
                values: root.popouts.currentName === "traymenu" && root.popouts.trayItem?.hasMenu ? [root.popouts.trayItem] : []
            }

            Popout {
                id: trayMenu

                required property SystemTrayItem modelData

                name: "traymenu"
                sourceComponent: trayMenuComp

                Component {
                    id: trayMenuComp

                    TrayMenu {
                        popouts: root.popouts
                        trayItem: trayMenu.modelData.menu // qmllint disable incompatible-type
                    }
                }
            }
        }
    }

    component Popout: PopoutLoader {
        required property string name
        objectName: "barPopout-" + name
        shouldBeActive: root.popouts.currentName === name
        slide: true
        onRight: root.popouts.onRight
        anchors.centerIn: parent
    }
}

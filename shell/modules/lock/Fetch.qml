pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import qs.utils

StyledRect {
    id: root

    required property real rootHeight
    readonly property bool compact: rootHeight < 560
    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery && [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(battery.state)
    implicitHeight: layout.implicitHeight + 2 * (compact ? Tokens.padding.medium : Tokens.padding.extraLarge)
    radius: Tokens.rounding.extraLarge
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.compact ? Tokens.padding.medium : Tokens.padding.extraLarge
        spacing: root.compact ? Tokens.spacing.extraSmall : Tokens.spacing.medium
        RowLayout {
            spacing: Tokens.spacing.medium
            Layout.fillWidth: true
            Loader {
                Layout.preferredWidth: root.compact ? 35 : 52
                Layout.preferredHeight: Layout.preferredWidth
                sourceComponent: SysInfo.isDefaultLogo ? logo : distro
                Component { id: logo; Logo {} }
                Component {
                    id: distro
                    ColouredIcon {
                        source: SysInfo.osLogo
                        implicitSize: height
                        colour: Colours.palette.m3primary
                        layer.enabled: Config.lock.recolourLogo
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    color: Colours.palette.m3primary
                    text: "Aetheris"
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: SysInfo.osPrettyName || SysInfo.osName
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }
            MaterialIcon {
                visible: root.width > 295
                text: "lock"
                fill: 1
                color: Colours.palette.m3secondary
                fontStyle: Tokens.font.icon.medium
            }
        }
        RowLayout {
            visible: !root.compact || !!root.battery?.isLaptopBattery
            spacing: Tokens.spacing.small
            MaterialIcon {
                text: "schedule"
                fontStyle: Tokens.font.icon.small
                color: Colours.palette.m3onSurfaceVariant
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: SysInfo.uptimeShort || "—"
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
            MaterialIcon {
                visible: !!root.battery?.isLaptopBattery
                text: root.charging ? "battery_charging_full" : "battery_full"
                fontStyle: Tokens.font.icon.small
                color: Colours.palette.m3secondary
            }
            StyledText {
                visible: !!root.battery?.isLaptopBattery
                text: isFinite(root.battery?.percentage) ? Math.round(root.battery.percentage * 100) + " %" : "—"
                color: Colours.palette.m3secondary
                font: Tokens.font.label.large
            }
        }
    }
}

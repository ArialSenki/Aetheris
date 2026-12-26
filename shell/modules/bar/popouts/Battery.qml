pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

Column {
    id: root

    readonly property var batteries: UPower.devices.values.filter(d => d.ready && d.isPresent && d.isLaptopBattery && d.powerSupply)
    readonly property var battery: batteries.length === 1 ? batteries[0] : UPower.displayDevice
    readonly property bool charging: UPower.displayDevice.state === UPowerDeviceState.Charging
    readonly property bool drawing: UPower.displayDevice.state === UPowerDeviceState.Discharging
    readonly property real health: battery?.healthSupported ? battery.healthPercentage : 0
    readonly property real watts: Math.abs(UPower.displayDevice.changeRate)
    readonly property real capacity: battery?.energyCapacity ?? 0

    function decimal(value: real): string {
        return value.toLocaleString(Qt.locale("es_ES"), "f", 1);
    }

    function formatSeconds(s: int): string {
        if (s <= 0) return "";
        if (s < 60) return "menos de un minuto";
        const day = Math.floor(s / 86400);
        const hr = Math.floor(s / 3600) % 24;
        const min = Math.floor(s / 60) % 60;

        let comps = [];
        if (day > 0)
            comps.push(Tr.trN("%n day", "%n days", day));
        if (hr > 0)
            comps.push(Tr.trN("%n hour", "%n hours", hr));
        if (min > 0)
            comps.push(Tr.trN("%n min", "%n mins", min));

        return comps.join(Tr.trCtx(", ", "duration component separator"));
    }

    function powerProfileToString(p: int): string {
        switch (p) {
        case PowerProfile.Balanced:
            return Tr.trCtx("Balanced", "power profile");
        case PowerProfile.Performance:
            return Tr.trCtx("Performance", "power profile");
        case PowerProfile.PowerSaver:
            return Tr.trCtx("Power saver", "power profile");
        default:
            return Tr.trCtx("Unknown", "power profile");
        }
    }

    function perfDegradationToString(p: int): string {
        switch (p) {
        case PerformanceDegradationReason.HighTemperature:
            return Tr.tr("The device is too hot");
        case PerformanceDegradationReason.LapDetected:
            return Tr.tr("The device is on a lap");
        default:
            return Tr.tr("Unknown reason");
        }
    }

    spacing: Tokens.spacing.medium
    width: Math.max(Tokens.sizes.bar.batteryWidth, 288)

    QuickHeader {
        width: parent.width
        title: UPower.displayDevice.isLaptopBattery ? "Batería" : "Energía"
        icon: UPower.onBattery ? "battery_full" : "power"
        description: root.charging ? "Cargando" : UPower.onBattery ? "En uso" : "Conectado a la corriente"
    }

    RowLayout {
        width: parent.width
        visible: UPower.displayDevice.isLaptopBattery
        spacing: Tokens.spacing.medium

        StyledProgressBar {
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.medium
            value: UPower.displayDevice.percentage
            fgColour: UPower.onBattery && value <= 0.2 ? Colours.palette.m3error : Colours.palette.m3primary
            Accessible.name: "Carga de la batería"
        }
        StyledText {
            text: Math.round(UPower.displayDevice.percentage * 100) + " %"
            color: Colours.palette.m3primary
            font: Tokens.font.title.large
        }
    }

    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap
        visible: UPower.displayDevice.isLaptopBattery
        color: Colours.palette.m3onSurfaceVariant

        text: {
            const dev = UPower.displayDevice;
            if (!dev.isLaptopBattery)
                return Tr.tr("Power profile: %1").arg(root.powerProfileToString(PowerProfiles.profile));

            if (dev.state === UPowerDeviceState.PendingCharge)
                return "Carga en espera";
            if (dev.state === UPowerDeviceState.FullyCharged)
                return "Carga completa";
            if (root.drawing || UPower.onBattery) {
                const time = root.formatSeconds(dev.timeToEmpty);
                if (time)
                    return Tr.tr("Time remaining: %1").arg(time);
                return Tr.tr("Calculating remaining battery life...");
            }

            if (dev.timeToFull > 0)
                return Tr.tr("Time until charged: %1").arg(root.formatSeconds(dev.timeToFull));
            if (Math.round(dev.percentage * 100) === 100)
                return Tr.tr("Fully charged!");
            return root.charging ? Tr.tr("Calculating time until charged...") : "Sin carga en curso";
        }
    }

    StyledRect {
        id: metrics
        objectName: "battery-metrics"
        visible: UPower.displayDevice.isLaptopBattery && details.implicitHeight > 0
        width: parent.width
        implicitHeight: details.implicitHeight + 2 * Tokens.padding.medium
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainerHigh
        Column {
            id: details
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small
            Metric {
                objectName: "battery-power"
                visible: root.watts > 0 && (root.charging || root.drawing)
                symbol: "bolt"
                title: root.charging ? "Potencia de carga" : "Consumo"
                value: root.decimal(root.watts) + " W"
            }
            Metric {
                objectName: "battery-energy"
                visible: root.capacity > 0 && root.battery?.energy >= 0
                symbol: "battery_full"
                title: "Energía"
                value: root.decimal(root.battery?.energy ?? 0) + " / " + root.decimal(root.capacity) + " Wh"
            }
            Metric {
                objectName: "battery-health"
                visible: root.health > 0
                symbol: "health_and_safety"
                title: "Salud de la batería"
                value: Math.round(root.health <= 1 ? root.health * 100 : root.health) + " %"
            }
        }
    }

    component Metric: RowLayout {
        required property string title
        required property string symbol
        required property string value

        id: metric
        width: parent.width
        spacing: Tokens.spacing.small
        MaterialIcon {
            color: Colours.palette.m3primary
            text: metric.symbol
            fontStyle: Tokens.font.icon.small
        }
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font: Tokens.font.body.small
            text: metric.title
            color: Colours.palette.m3onSurfaceVariant
        }
        StyledText {
            font: Tokens.font.label.large
            text: metric.value
        }
    }

    Loader {
        asynchronous: true
        anchors.horizontalCenter: parent.horizontalCenter

        active: PowerProfiles.degradationReason !== PerformanceDegradationReason.None

        height: active ? ((item as Item)?.implicitHeight ?? 0) : 0

        width: parent.width
        sourceComponent: StyledRect {
            implicitHeight: child.implicitHeight + 2 * Tokens.padding.medium
            color: Colours.palette.m3errorContainer
            radius: Tokens.rounding.large

            Column {
                id: child
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: Tr.tr("Performance degraded")
                    color: Colours.palette.m3onErrorContainer
                    font: Tokens.font.title.small
                }
                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.perfDegradationToString(PowerProfiles.degradationReason)
                    color: Colours.palette.m3onErrorContainer
                }
            }
        }
    }

    StyledText {
        width: parent.width
        font: Tokens.font.label.large
        text: "Perfil de energía"
    }

    Column {
        id: profiles
        width: parent.width
        spacing: Tokens.spacing.extraSmall

        Profile {
            profile: PowerProfile.PowerSaver
            icon: "energy_savings_leaf"
        }
        Profile {
            profile: PowerProfile.Balanced
            icon: "balance"
        }
        Profile {
            profile: PowerProfile.Performance
            icon: "rocket_launch"
            visible: PowerProfiles.hasPerformanceProfile
        }
    }

    component Profile: StyledRect {
        id: profileRow
        required property string icon
        required property int profile
        readonly property bool selected: PowerProfiles.profile === profile

        width: parent.width
        implicitHeight: Math.max(38, profileName.implicitHeight + Tokens.padding.medium * 2)
        radius: action.pressed ? Tokens.rounding.small : selected ? Tokens.rounding.large : Tokens.rounding.medium
        color: selected ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        Behavior on radius { Anim { type: Anim.FastSpatial } }

        StateLayer {
            id: action
            Accessible.role: Accessible.RadioButton
            Accessible.name: profileName.text
            Accessible.checked: profileRow.selected
            function selectProfile(): void {
                if (enabled && visible && !profileRow.selected)
                    PowerProfiles.profile = profileRow.profile;
            }
            activeFocusOnTab: enabled && visible
            Accessible.onPressAction: selectProfile()
            Keys.onReturnPressed: selectProfile()
            Keys.onSpacePressed: selectProfile()
            onClicked: selectProfile()
        }

        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: profileRow.icon
                color: profileName.color
                fill: profileRow.selected ? 1 : 0
                Behavior on fill { Anim { type: Anim.DefaultEffects } }
            }

            StyledText {
                id: profileName
                Layout.fillWidth: true
                text: root.powerProfileToString(profileRow.profile)
                color: profileRow.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }

            MaterialIcon {
                text: "check"
                color: profileName.color
                opacity: profileRow.selected ? 1 : 0
                scale: profileRow.selected ? 1 : 1 - Motion.distance(0.3)
                Behavior on opacity { Anim { type: Anim.DefaultEffects } }
                Behavior on scale { Anim { type: Anim.FastSpatial } }
            }
        }
    }
}

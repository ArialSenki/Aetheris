pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import Caelestia.State
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus
import qs.modules.nexus.common
import qs.services
import qs.utils

PageBase {
    id: root
    title: "Ajustes de Aetheris"
    summary: [SysInfo.hostname, SysInfo.osPrettyName || SysInfo.osName].filter(Boolean).join("  ·  ")
    readonly property bool wide: cappedWidth >= 630
    readonly property bool airy: wide && height > 800
    readonly property int gap: airy ? Tokens.spacing.medium : Tokens.spacing.small
    readonly property var light: {
        const display = Brightness.getMonitorForScreen(nState?.screen ?? null);
        if (display?.isDdc || display?.isAppleDisplay || /^(eDP|LVDS)/.test(nState?.screen?.name ?? ""))
            return display;
        return Brightness.monitors.find(m => /^(eDP|LVDS)/.test(m?.modelData?.name ?? "")) ?? null;
    }
    readonly property bool hasSink: !!Audio.sink?.ready && !!Audio.sink?.audio
    readonly property bool hasSource: !!Audio.source?.ready && !!Audio.source?.audio
    readonly property int connected: Bluetooth.devices.values.filter(d => d.connected).length
    readonly property list<MenuItem> profiles: [
        MenuItem { text: "Ahorro"; icon: "eco"; value: PowerProfile.PowerSaver },
        MenuItem { text: "Equilibrado"; icon: "balance"; value: PowerProfile.Balanced },
        MenuItem { text: "Rendimiento"; icon: "speed"; value: PowerProfile.Performance }
    ]
    readonly property var mon: nState?.screen ? Hypr.monitorFor(nState.screen)?.lastIpcObject : null
    readonly property string battery: {
        const device = UPower.displayDevice;
        if (!device?.isLaptopBattery)
            return "Consumo y rendimiento del equipo";
        const charge = Math.round(device.percentage * 100) + " %";
        if (device.state === UPowerDeviceState.FullyCharged)
            return charge + " · Carga completa";
        if (device.state === UPowerDeviceState.Charging)
            return charge + " · Cargando";
        return charge + (UPower.onBattery ? " · Con batería" : " · Con cargador");
    }

    Component.onCompleted: Maintenance.refresh()

    component Destination: NavRow {
        first: true
        last: true
        Layout.fillHeight: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.minimumHeight: root.airy ? root.Tokens.padding.extraLarge * 4 : root.Tokens.padding.large * 4
        subLabel.maximumLineCount: 1
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: root.gap

        SelectRow {
            first: true
            last: true
            label: "Perfil de energía"
            subtext: root.battery
            menuItems: PowerProfiles.hasPerformanceProfile ? root.profiles : root.profiles.slice(0, 2)
            active: menuItems.find(i => i.value === PowerProfiles.profile) ?? null
            fallbackText: "Elegir perfil"
            onSelected: i => PowerProfiles.profile = i.value
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.wide ? 2 : 1
            uniformCellWidths: true
            rowSpacing: root.gap
            columnSpacing: root.gap

            SliderRow {
                Layout.preferredWidth: 1
                first: true
                last: true
                visible: !!root.light
                label: root.light?.modelData === root.nState?.screen ? "Brillo" : "Brillo del portátil"
                icon: "brightness_6"
                value: root.light?.brightness ?? 0
                valueLabel: Math.round(value * 100) + " %"
                onMoved: v => root.light?.setBrightness(Math.max(.05, v))
            }
            SliderRow {
                Layout.preferredWidth: 1
                Layout.columnSpan: root.wide && !root.light ? 2 : 1
                first: true
                last: true
                label: "Volumen"
                icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                value: Audio.volume
                valueLabel: !root.hasSink ? "Sin salida" : Audio.muted ? "Silenciado" : Math.round(value * 100) + " %"
                enabled: root.hasSink
                canMute: true
                muteLabel: "la salida de audio"
                muted: Audio.muted
                onMuteRequested: mute => Audio.setStreamMuted(Audio.sink, mute)
                onMoved: v => Audio.setVolume(v)
            }
            ToggleRow {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                first: true
                last: true
                text: "Silenciar micrófono"
                subtext: root.hasSource ? (Audio.source?.description || "Entrada de audio") : "Sin entrada de audio"
                checked: Audio.sourceMuted
                disabled: !root.hasSource
                onToggled: Audio.setStreamMuted(Audio.source, checked)
            }
            ToggleRow {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                first: true
                last: true
                text: "No molestar"
                subtext: "Oculta avisos y conserva el historial"
                checked: PersistentState.doNotDisturb
                onToggled: PersistentState.doNotDisturb = checked
            }
        }

        SectionHeader { text: "Accesos rápidos" }

        GridLayout {
            columns: root.wide ? 2 : 1
            uniformCellWidths: true
            Layout.fillWidth: true
            rowSpacing: root.gap
            columnSpacing: root.gap
            Destination {
                icon: "monitor"
                text: "Pantalla"
                subtext: root.mon?.width ? root.mon.width + " × " + root.mon.height + " · " + Math.round(root.mon.refreshRate) + " Hz" : "Resolución y escala"
                onClicked: root.nState.currentPageIdx = 4
            }
            Destination {
                icon: "wifi"
                text: "Red"
                subtext: Nmcli.activeEthernet ? "Ethernet conectado" : Nmcli.active ? "Wi-Fi conectado" : "Wi-Fi y Ethernet"
                onClicked: root.nState.currentPageIdx = 1
            }
            Destination {
                icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                text: "Sonido"
                subtext: !root.hasSink ? "Sin salida de audio" : Audio.muted ? "Silenciado" : Audio.sink?.description || "Volumen y dispositivos"
                onClicked: root.nState.currentPageIdx = 3
            }
            Destination {
                icon: "bluetooth"
                text: "Bluetooth"
                subtext: !Bluetooth.defaultAdapter ? "Sin adaptador" : !Bluetooth.defaultAdapter.enabled ? "Desactivado" : !root.connected ? "Sin conexiones" : root.connected === 1 ? "1 dispositivo conectado" : root.connected + " dispositivos conectados"
                onClicked: root.nState.currentPageIdx = 2
            }
            Destination {
                icon: "select_window"
                text: "Ventanas"
                subtext: "Ajuste, controles y Alt + Tab"
                onClicked: root.nState.currentPageIdx = 14
            }
            Destination {
                icon: "dock_to_bottom"
                text: "Paneles"
                subtext: "Barra por pantalla y lanzador"
                onClicked: root.nState.currentPageIdx = 7
            }
            Destination {
                icon: "palette"
                text: "Fondo y estilo"
                subtext: "Colores y apariencia"
                onClicked: root.nState.currentPageIdx = 0
            }
            Destination {
                icon: "keyboard"
                text: "Atajos de teclado"
                subtext: "Super + I para abrir Ajustes"
                onClicked: root.nState.currentPageIdx = 6
            }
            Destination {
                icon: "system_update_alt"
                text: "Actualizaciones"
                subtext: Maintenance.updating ? (Maintenance.job.status === "question" ? "Pendiente de confirmación" : "Actualización en curso") : Maintenance.data.query?.date ? "Última consulta · " + Maintenance.data.query.date : "Buscar actualizaciones"
                onClicked: root.nState.currentPageIdx = 12
            }
            Destination {
                icon: "backup"
                text: "Copias de seguridad"
                subtext: Maintenance.history[0]?.date ? "Última copia · " + Maintenance.history[0].date : "Guardar y restaurar"
                onClicked: root.nState.currentPageIdx = 13
            }
        }
    }
}

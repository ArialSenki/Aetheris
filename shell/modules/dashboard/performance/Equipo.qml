pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.services
import qs.utils

GridLayout {
    id: root

    required property bool sampling
    readonly property bool wantCpu: Config.dashboard.performance.showCpu
    readonly property bool wantRam: Config.dashboard.performance.showMemory
    readonly property bool wantDisk: Config.dashboard.performance.showStorage
    readonly property bool wantNvidia: Config.dashboard.performance.showGpu && Gpu.type === GpuType.Nvidia
    readonly property bool polling: sampling && (wantCpu || wantRam || wantNvidia)
    readonly property var gpu: sample.nvidia ?? ({})
    readonly property var cpu: sample.cpu ?? ({})
    readonly property var ram: sample.memory ?? ({})
    readonly property var disk: Storage.primaryDisk
    readonly property bool gpuReady: sampling && wantNvidia && Number.isFinite(gpu["utilization.gpu"]) && Number.isFinite(gpu["temperature.gpu"])
    property var sample: ({})
    property var last: []
    property bool failed

    function readResult(text: string): void {
        if (!sampling)
            return;
        try {
            const next = JSON.parse(text);
            if (!next || typeof next !== "object")
                throw Error();
            last = cpu.threads ?? [];
            sample = next;
            failed = false;
        } catch (_) {
            sample = {};
            failed = true;
        }
    }

    function usage(previous, current): real {
        if (!previous || !current || previous.id !== current.id || !previous.ticks || !current.ticks)
            return -1;
        const total = current.ticks[0] - previous.ticks[0];
        const idle = current.ticks[1] - previous.ticks[1];
        return total > 0 && idle >= 0 ? Math.max(0, Math.min(1, 1 - idle / total)) : -1;
    }

    function format(value, digits: int, unit: string): string {
        return Number.isFinite(value) ? Number(value).toLocaleString(Tr.locale, "f", digits) + unit : "—";
    }

    function kib(value): string {
        return Number.isFinite(value) ? Units.formatBytes(value * 1024) : "—";
    }

    function screenText(screen): string {
        const monitor = Hypr.monitorFor(screen);
        const snapshot = monitor?.lastIpcObject;
        const width = snapshot?.width || monitor?.width || screen.width;
        const height = snapshot?.height || monitor?.height || screen.height;
        const rate = snapshot?.refreshRate || monitor?.refreshRate || 0;
        return width + " × " + height + (rate > 0 ? " · " + Math.round(rate) + " Hz" : "");
    }

    columns: 2
    columnSpacing: Tokens.spacing.medium
    rowSpacing: Tokens.spacing.medium

    Process {
        id: reader
        command: ["/usr/bin/python", "-I", "-S", Quickshell.shellDir + "/modules/dashboard/performance/equipo.py",
            ...(root.wantCpu ? ["cpu"] : []), ...(root.wantRam ? ["memory"] : []), ...(root.wantNvidia ? ["nvidia"] : [])]
        stdout: StdioCollector {
            onStreamFinished: root.readResult(text)
        }
    }

    Timer {
        running: root.polling
        interval: Math.max(2500, GlobalConfig.dashboard.resourceUpdateInterval)
        triggeredOnStart: true
        repeat: true
        onTriggered: if (!reader.running) reader.running = true
    }

    component Datum: RowLayout {
        id: entry
        required property string label
        required property string value
        Layout.fillWidth: true
        spacing: Tokens.spacing.small
        StyledText {
            Layout.maximumWidth: 195
            text: entry.label
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: entry.value
            textFormat: Text.PlainText
            font: Tokens.font.label.large
            elide: Text.ElideMiddle
            HoverHandler { id: tip }
            QQC.ToolTip.visible: tip.hovered && truncated
            QQC.ToolTip.text: text
            QQC.ToolTip.delay: 350
        }
    }

    component Group: StyledRect {
        id: card
        default property alias entries: details.data
        required property string title
        required property string icon
        property color accent: Colours.palette.m3primary

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large
        implicitHeight: details.implicitHeight + 2 * Tokens.padding.medium
        ColumnLayout {
            id: details
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Tokens.padding.large
            anchors.rightMargin: Tokens.padding.large
            anchors.topMargin: Tokens.padding.medium
            spacing: Tokens.spacing.extraSmall
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Tokens.spacing.extraSmall
                spacing: Tokens.spacing.small
                MaterialIcon {
                    text: card.icon
                    color: card.accent
                    fontStyle: Tokens.font.icon.medium
                }
                StyledText {
                    Layout.fillWidth: true
                    text: card.title
                    font: Tokens.font.title.medium
                    color: card.accent
                    elide: Text.ElideRight
                }
            }
        }
    }

    Group {
        visible: root.wantCpu
        Layout.columnSpan: root.wantNvidia ? 1 : 2
        icon: "memory"
        title: "Procesador"
        Datum {
            label: "Hilos en línea"
            value: root.cpu.present && root.cpu.online ? root.cpu.online + " de " + root.cpu.present : "—"
        }
        Datum {
            label: "Frecuencia media"
            value: root.format((root.cpu.khz || NaN) / 1000000, 2, " GHz")
        }
        RowLayout {
            spacing: Tokens.spacing.extraSmall
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            implicitHeight: 44
            Repeater {
                model: Math.min(root.cpu.threads?.length ?? 0, 24)
                delegate: Item {
                    id: thread
                    required property int index
                    readonly property var dataPoint: root.cpu.threads?.[index]
                    readonly property bool online: !!dataPoint?.ticks
                    readonly property real load: root.usage(root.last[index], dataPoint)
                    readonly property string info: "Hilo " + dataPoint?.id + " · " + (!online ? "Sin conexión" :
                        (load >= 0 ? Math.round(load * 100) + " % · " : "") + root.format((dataPoint?.khz || NaN) / 1000000, 2, " GHz"))
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    implicitHeight: 44
                    Accessible.role: Accessible.StaticText
                    Accessible.name: info
                    HoverHandler { id: hover }
                    QQC.ToolTip.visible: hover.hovered
                    QQC.ToolTip.text: info
                    QQC.ToolTip.delay: 180
                    StyledRect {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: number.top
                        anchors.bottomMargin: 2
                        color: Qt.alpha(Colours.palette.m3primary, thread.online ? 0.18 : 0.04)
                        radius: Tokens.rounding.extraSmall
                        border.width: hover.hovered ? 1 : 0
                        border.color: Colours.palette.m3primary
                        StyledRect {
                            visible: !thread.online
                            anchors.centerIn: parent
                            width: Math.min(10, parent.width * 0.6)
                            height: 2
                            radius: 1
                            color: Colours.palette.m3outline
                        }
                        StyledRect {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            radius: parent.radius
                            height: thread.load < 0 ? 0 : Math.max(2, parent.height * thread.load)
                            color: Colours.palette.m3primary
                            Behavior on height { enabled: !Motion.reduced; Anim { type: Anim.DefaultEffects } }
                        }
                    }
                    StyledText {
                        id: number
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: thread.dataPoint?.id ?? ""
                        color: thread.online ? Colours.palette.m3onSurface : Colours.palette.m3outline
                        font: Tokens.font.label.small
                        visible: parent.width >= implicitWidth
                    }
                }
            }
        }
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.failed ? "No se pudieron leer los sensores" : root.cpu.present > 24 ? "Carga de los 24 primeros hilos" :
                  !root.last.length ? "Recogiendo la primera muestra…" : "Carga por hilo · pasa el cursor para ver los valores"
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }
    }

    Group {
        visible: root.wantNvidia
        Layout.columnSpan: root.wantCpu ? 1 : 2
        icon: "developer_board"
        title: "Gráficos NVIDIA"
        accent: Colours.palette.m3secondary
        Datum {
            label: "Memoria de vídeo"
            value: Number.isFinite(root.gpu["memory.used"]) && root.gpu["memory.total"]
                ? Units.formatKibUsage(root.gpu["memory.used"] * 1024, root.gpu["memory.total"] * 1024) : "—"
        }
        Datum { label: "Frecuencia gráfica"; value: root.format(root.gpu["clocks.current.graphics"], 0, " MHz") }
        Datum { label: "Consumo"; value: root.format(root.gpu["power.draw"], 1, " W") }
        Datum { label: "Controlador"; value: root.gpu.driver ?? "—" }
    }

    Group {
        visible: root.wantRam || root.wantDisk
        icon: "storage"
        title: root.wantRam && root.wantDisk ? "Memoria y almacenamiento" : root.wantRam ? "Memoria" : "Almacenamiento"
        accent: Colours.palette.m3tertiary
        Datum { visible: root.wantRam; label: "RAM disponible"; value: root.kib(root.ram.available) }
        Datum {
            visible: root.wantRam
            label: "Intercambio"
            value: root.ram.swap === 0 ? "Desactivado" : Number.isFinite(root.ram.swapUsed) && root.ram.swap
                ? Units.formatKibUsage(root.ram.swapUsed, root.ram.swap) : "—"
        }
        Datum { visible: root.wantDisk; label: "Unidad seleccionada"; value: root.disk?.mount || "—" }
        Datum { visible: root.wantDisk; label: "Espacio libre"; value: root.kib(root.disk?.free) }
    }

    Group {
        Layout.columnSpan: root.wantRam || root.wantDisk ? 1 : 2
        icon: "devices"
        title: "Sistema y pantallas"
        Datum { label: "Kernel"; value: SysInfo.kernel || "—" }
        Datum { label: "BIOS"; value: SysInfo.firmware || "—" }
        Repeater {
            model: Quickshell.screens
            delegate: Datum {
                required property var modelData
                label: modelData.name || "Pantalla"
                value: root.screenText(modelData)
            }
        }
    }
}

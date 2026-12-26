pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root
    title: "Ventanas"
    summary: "Distribución, juegos y cambio de aplicación"
    property int mode: 0
    property var flags: [false, false, false, true, true, true, true, true, true, true, true, false, false, true, true]
    readonly property bool windowsKeys: mode !== 2 && !!flags[10]
    property string notice
    property bool loaded
    readonly property bool busy: process.running || !loaded
    property Process process: Process {
        stdout: StdioCollector {
            onStreamFinished: root.readSettings(text)
        }
    }

    function readSettings(text: string): void {
        try {
            const data = JSON.parse(text);
            if (!/^[012] [01] [01] [01](?: [01]){0,11}$/.test(data.settings))
                throw Error();
            mode = Number(data.settings[0]);
            const values = data.settings.split(" ");
            while (values.length < 11) values.push("1");
            while (values.length < 13) values.push("0");
            while (values.length < 15) values.push("1");
            flags = values.map(k => k === "1");
            notice = data.error || "";
            loaded = true;
        } catch (_) {
            loaded = false;
            notice = "No se pudieron leer las preferencias de ventanas.";
        }
    }

    function request(args: var): void {
        if (process.running) return;
        process.exec(["/usr/bin/python", "-I", "@AETHERIS@/lib/mantenimiento/ventanas.py", ...args]);
    }
    function setMode(value: int): void {
        if (!busy && value !== mode)
            request(["0", String(value)]);
    }
    function setFlag(index: int, value: bool): void {
        if (!busy && value !== flags[index])
            request([String(index), value ? "1" : "0"]);
    }
    Component.onCompleted: request(["status"])

    component Mode: ConnectedRect {
        id: card
        required property int preset
        required property string heading
        required property string description
        readonly property bool floating: preset === 1
        readonly property bool combined: preset === 0
        readonly property bool selected: root.loaded && root.mode === preset
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        first: true
        last: true
        implicitHeight: inner.implicitHeight + 2 * Tokens.padding.large
        color: selected ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer
        border.color: activeFocus || selected ? Colours.palette.m3primary : "transparent"
        border.width: activeFocus ? 3 : 1
        enabled: !root.busy
        activeFocusOnTab: true
        Accessible.role: Accessible.RadioButton
        Accessible.name: label.text
        Accessible.description: detail.text
        Accessible.checked: selected
        Accessible.onPressAction: root.setMode(card.preset)
        Keys.onSpacePressed: root.setMode(card.preset)
        Keys.onReturnPressed: root.setMode(card.preset)
        Keys.onEnterPressed: root.setMode(card.preset)
        StateLayer {
            onClicked: root.setMode(card.preset)
        }
        ColumnLayout {
            id: inner
            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.small
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.height < 670 ? 62 : 92
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 195
                Repeater {
                    model: 3
                    StyledRect {
                        required property int index
                        readonly property bool isLeft: index === 0
                        readonly property bool isBottom: index === 2
                        readonly property bool overlaid: card.combined && isBottom
                        x: overlaid ? parent.width * .24 : card.floating ? index * parent.width * .19 : isLeft ? 0 : parent.width * .55
                        y: overlaid ? parent.height * .24 : card.floating ? index * parent.height * .17 : isBottom ? parent.height * .53 : 0
                        width: parent.width * (overlaid ? .54 : card.floating ? .60 : isLeft ? .52 : .45)
                        height: parent.height * (overlaid ? .58 : card.floating ? .66 : isLeft || card.combined ? 1 : .47)
                        radius: Tokens.rounding.small
                        color: isBottom ? Colours.palette.m3primary : isLeft ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3secondaryContainer
                        border.width: 1
                        border.color: Colours.palette.m3outline
                        StyledRect {
                            x: 8; y: 7
                            width: parent.width * .35; height: 3
                            radius: 2
                            color: parent.isBottom ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    id: label
                    Layout.fillWidth: true
                    font: Tokens.font.title.medium
                    text: card.heading
                    elide: Text.ElideRight
                    color: card.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                }
                MaterialIcon {
                    text: card.selected ? "check_circle" : "radio_button_unchecked"
                    fill: card.selected ? 1 : 0
                    color: card.selected ? Colours.palette.m3primary : Colours.palette.m3outline
                    fontStyle: Tokens.font.icon.medium
                }
            }
            StyledText {
                id: detail
                Layout.fillHeight: true
                verticalAlignment: Text.AlignTop
                Layout.fillWidth: true
                text: card.description
                wrapMode: Text.Wrap
                color: card.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
    }
    ColumnLayout {
        width: root.cappedWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        spacing: Tokens.spacing.extraSmall / 2
        SectionHeader { first: true; text: "Distribución de ventanas" }
        GridLayout {
            columns: root.cappedWidth < 580 ? 1 : 3
            Layout.fillWidth: true
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small
            Mode {
                preset: 2
                heading: "Original"
                description: "Mosaico automático. Arrastra para reordenar las ventanas."
            }
            Mode {
                preset: 1
                heading: "Windows"
                description: "Ventanas libres y superpuestas. La que actives pasa al frente."
            }
            Mode {
                preset: 0
                heading: "Combinado"
                description: "Combina mosaico y ventanas libres. Arrastra la barra de título para moverlas."
            }
        }
        StyledText {
            Layout.fillWidth: true
            Layout.margins: Tokens.padding.small
            wrapMode: Text.Wrap
            text: root.notice || (!root.loaded ? "Leyendo las preferencias de ventanas…" : root.mode === 1
                ? "Al salir de Windows, las ventanas que este modo soltó vuelven al mosaico. Las que ya eran flotantes conservan su posición."
                : root.mode === 2 ? "Usa Super + Alt + Espacio para separar una ventana del mosaico."
                : "Con Super + Mayús + arrastre puedes reordenar las ventanas sin sacarlas del mosaico.")
            color: root.notice ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }
        RowButton {
            visible: !root.loaded && !root.process.running
            first: true
            last: true
            text: "Volver a leer las preferencias"
            icon: "refresh"
            onClicked: root.request(["status"])
        }
        ToggleRow {
            visible: root.mode === 0
            first: true
            last: !root.flags[11]
            text: "Ajustar al abrir"
            subtext: "Reparte la pantalla entre la aplicación anterior y la nueva, incluso si estaba maximizada. Excluye juegos y diálogos."
            checked: root.flags[11]
            disabled: root.busy
            onToggled: root.setFlag(11, checked)
        }
        ToggleRow {
            visible: root.mode === 0 && root.flags[11]
            last: true
            text: "Restaurar al cerrar la otra ventana"
            subtext: "Recupera el tamaño anterior si no has movido la ventana."
            checked: root.flags[13]
            disabled: root.busy
            onToggled: root.setFlag(13, checked)
        }
        SectionHeader { text: "Juegos" }
        ToggleRow {
            first: true
            last: !root.flags[12] || root.mode === 2
            text: "Pantalla completa en juegos sin bordes"
            subtext: "Oculta la barra y los márgenes en la pantalla del juego. Alt + Tab vuelve al escritorio sin cambiar el modo gráfico del juego."
            checked: root.flags[12]
            disabled: root.busy
            onToggled: root.setFlag(12, checked)
        }
        ToggleRow {
            visible: root.flags[12] && root.mode !== 2
            last: true
            text: "Fundido al volver al juego"
            subtext: "El juego recibe el foco de inmediato mientras se desvanecen las ventanas."
            checked: root.flags[14]
            disabled: root.busy
            onToggled: root.setFlag(14, checked)
        }
        ToggleRow {
            first: true
            last: !WindowPreferences.values.enabled
            text: "Limitar FPS en segundo plano"
            subtext: "Usa MangoHud en juegos Vulkan compatibles. El límite se retira al volver al juego."
            disabled: !WindowPreferences.writable
            checked: WindowPreferences.values.enabled
            onToggled: WindowPreferences.set("enabled", checked)
        }
        StepperRow {
            visible: WindowPreferences.values.enabled
            enabled: WindowPreferences.writable
            label: "Límite de FPS"
            subtext: "Solo cuando otra ventana tiene el foco"
            from: 10; to: 120; stepSize: 5
            value: WindowPreferences.values.fps
            onMoved: v => WindowPreferences.set("fps", v)
        }
        StepperRow {
            visible: WindowPreferences.values.enabled
            enabled: WindowPreferences.writable
            label: "Espera antes de limitar (ms)"
            subtext: "Evita limitar durante cambios breves"
            from: 0; to: 5000; stepSize: 100
            value: WindowPreferences.values.delay
            onMoved: v => WindowPreferences.set("delay", v)
        }
        InfoRow {
            visible: WindowPreferences.values.enabled
            last: true
            label: "Limitador de juegos"
            icon: "speed"
            value: !WindowPreferences.status ? "Sin conexión" :
                WindowPreferences.status.limited ? WindowPreferences.values.fps + " FPS" :
                WindowPreferences.status.games ? "Sin límite" :
                WindowPreferences.status.installed ? "Preparado" : "Sin integrar"
            subtext: !WindowPreferences.status ? "El servicio de Aetheris no está disponible." :
                WindowPreferences.status.skipped ? "Se han respetado los ajustes de Proton existentes." :
                WindowPreferences.status.games ? "Se conserva la configuración de FPS del juego en primer plano." :
                "Abre el juego con Proton. Si ya estaba abierto al activar la opción, vuelve a iniciarlo."
        }
        StyledText {
            visible: !!WindowPreferences.issue
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: WindowPreferences.issue
            color: Colours.palette.m3error
            font: Tokens.font.body.small
        }
        SectionHeader { text: "Barra de título" }
        ToggleRow {
            first: true
            last: root.mode === 2 && !root.flags[7]
            text: "Botones de ventana de Aetheris"
            subtext: "Minimizar, maximizar y cerrar en la esquina superior derecha"
            checked: root.flags[7]
            disabled: root.busy
            onToggled: root.setFlag(7, checked)
        }
        ToggleRow {
            visible: root.flags[7]
            last: root.mode === 2
            text: "Iconos compactos"
            subtext: checked ? "Resaltado hasta el borde de la ventana" : "Resaltado circular"
            checked: root.flags[8]
            disabled: root.busy
            onToggled: root.setFlag(8, checked)
        }
        ToggleRow {
            visible: root.mode !== 2
            last: true
            text: "Arrastrar desde la barra superior"
            subtext: "Usa un hueco libre. Haz doble clic para maximizar o restaurar."
            checked: root.flags[6]
            disabled: root.busy
            onToggled: root.setFlag(6, checked)
        }
        SectionHeader { text: "Ajuste y foco" }
        ToggleRow {
            first: true
            visible: root.mode !== 2
            text: "Ajustar al arrastrar a los bordes"
            subtext: "Mantén el puntero junto al borde para elegir una distribución"
            checked: root.flags[4]
            disabled: root.busy
            onToggled: root.setFlag(4, checked)
        }
        ToggleRow {
            visible: root.mode !== 2 && root.flags[4]
            text: "Sugerir ventanas para los huecos libres"
            subtext: "Elige una zona translúcida o pulsa Esc para dejarla libre"
            checked: root.flags[5]
            disabled: root.busy
            onToggled: root.setFlag(5, checked)
        }
        ToggleRow {
            first: root.mode === 2
            text: "Activar al pasar el puntero"
            subtext: checked ? "El teclado sigue al ratón, incluso al pasar sobre un juego" : "Cambia con un clic o Alt + Tab. Mover el ratón conserva el foco."
            checked: root.flags[1]
            disabled: root.busy
            onToggled: root.setFlag(1, checked)
        }
        ToggleRow {
            last: true
            text: "Redimensionar desde los bordes"
            subtext: "Arrastra una esquina o un lateral de la ventana"
            checked: root.flags[2]
            disabled: root.busy
            onToggled: root.setFlag(2, checked)
        }
        SectionHeader { text: "Cambiar entre aplicaciones" }
        ToggleRow {
            first: true
            text: "Selector visual con Alt + Tab"
            subtext: checked ? "Suelta Alt para elegir o pulsa Esc para cancelar" : "Cambio directo sin vista previa"
            checked: root.flags[3]
            disabled: root.busy
            onToggled: root.setFlag(3, checked)
        }
        StepperRow {
            visible: root.flags[3]
            enabled: WindowPreferences.writable
            label: "Espera para mostrar el selector (ms)"
            subtext: "Los toques breves cambian directamente"
            from: 100; to: 500; stepSize: 5
            value: WindowPreferences.values.selector
            onMoved: v => WindowPreferences.set("selector", v)
        }
        ToggleRow {
            text: "Llevar el puntero al cambiar con Alt + Tab"
            subtext: checked ? "Solo si queda fuera de la ventana elegida. Abrir una ventana no mueve el puntero." :
                "Mantener el puntero en su sitio al cambiar de aplicación"
            checked: root.flags[9]
            disabled: root.busy
            onToggled: root.setFlag(9, checked)
        }
        InfoRow {
            last: true
            label: root.flags[3] ? "Mantener el selector abierto" : "Avanzar dentro de un grupo"
            value: "Ctrl + Alt + Tab"
            keycap: true
        }
        SectionHeader { text: "Atajos de escritorio" }
        ToggleRow {
            first: true
            last: !root.windowsKeys
            text: "Atajos de Windows"
            subtext: root.mode === 2 ? "El modo Original conserva las teclas de Hyprland" :
                checked ? "Super es la tecla de Windows. Usa las flechas para colocar la ventana." :
                "Super + flechas cambia el foco. Super + Z permite arrastrar."
            checked: root.windowsKeys
            disabled: root.busy || root.mode === 2
            onToggled: root.setFlag(10, checked)
        }
        InfoRow { visible: root.windowsKeys; label: "Elegir distribución"; value: "Super + Z"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Encajar, maximizar o restaurar"; value: "Super + flechas"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Pasar a otra pantalla"; value: "Super + Mayús + ← / →"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Mostrar o recuperar el escritorio"; value: "Super + D"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Minimizar todas"; value: "Super + M"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Restaurar el grupo"; value: "Super + Mayús + M"; keycap: true }
        InfoRow { visible: root.windowsKeys; label: "Comunicación y música"; value: "Super + Alt + D / M"; keycap: true }
        InfoRow { visible: root.windowsKeys; last: true; label: "Silenciar o activar el audio"; value: "Super + Ctrl + M"; keycap: true }
        SectionHeader { text: "Control de la ventana activa" }
        InfoRow { first: true; label: "Mosaico o flotante"; value: "Super + Alt + Espacio"; keycap: true }
        InfoRow { visible: root.mode !== 2; label: "Mover sin teclas"; value: root.flags[6] ? "Arrastra una zona libre de la barra superior" : "Arrastra la barra de título" }
        InfoRow { label: root.mode === 2 ? "Reordenar o mover" : "Mover desde cualquier punto"; value: "Super + arrastre izquierdo"; keycap: true }
        InfoRow { visible: root.mode !== 2; label: "Reordenar mosaico"; value: "Super + Mayús + arrastre izquierdo"; keycap: true }
        InfoRow { visible: root.mode !== 2 && root.flags[4]; label: "Repartir el espacio"; value: "Arrastra la separación central" }
        InfoRow { visible: root.mode !== 2 && root.flags[4]; label: "Volver al 50/50"; value: "Doble clic en la separación" }
        InfoRow { label: "Recuperar minimizadas"; value: root.flags[3] ? "Barra de tareas o Alt + Tab" : "Barra de tareas" }
        InfoRow { label: "Cambiar tamaño"; value: "Super + arrastre derecho"; keycap: true }
        InfoRow { label: "Minimizar"; value: "Alt + F9"; keycap: true }
        InfoRow { label: "Maximizar o restaurar"; value: "Super + Alt + F"; keycap: true }
        InfoRow { last: true; label: "Cerrar"; value: "Alt + F4"; keycap: true }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Atajos de teclado"
    property bool windowsKeys: true
    property FileView keysConfig: FileView {
        path: Quickshell.env("HOME") + "/.config/aetheris/ventanas.conf"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const values=text().trim().split(" ");
            root.windowsKeys=values[0]!=="2" && values[10]!=="0";
        }
    }
    readonly property var matches: filterRows(filterField.text)
    readonly property int resultCount: matches.reduce((count, group) => count + group.rows.length, 0)
    summary: (resultCount === 1 ? "1 atajo" : resultCount + " atajos") + "  ·  Super es la tecla de Windows"
    readonly property var sections: [
        {title: "Ajustes de Aetheris", rows: [
            ["Abrir ajustes", "Super + I", "settings"],
            ["Buscar en ajustes", "Ctrl + F", "search"],
            ["Seleccionar resultado", "↑ / ↓", "swap_vert"],
            ["Abrir resultado", "Intro", "keyboard_return"],
            ["Salir de la búsqueda", "Esc", "close"],
            ["Volver a la página anterior", "Alt + ←", "arrow_back"],
            ["Avanzar a la página siguiente", "Alt + →", "arrow_forward"],
            ["Ir al inicio de Ajustes", "Alt + Inicio", "home"],
            ["Sección siguiente", "Ctrl + Av Pág", "arrow_downward"],
            ["Sección anterior", "Ctrl + Re Pág", "arrow_upward"],
            ["Pasar al siguiente control", "Tab", "keyboard_tab"],
        ]},
        {title: "Lanzador de aplicaciones", rows: [
            ["Siguiente categoría", "Ctrl + Tab", "arrow_forward"],
            ["Categoría anterior", "Ctrl + Mayús + Tab", "arrow_back"],
            ["Elegir categoría por posición", "Ctrl + 1 a 6", "pin"],
            ["Organizar el menú Inicio", "Ctrl + E", "edit"],
            ["Anclar o quitar la aplicación", "Ctrl + D", "push_pin"],
            ["Mover el acceso seleccionado al editar", "Ctrl + ← / →", "swap_horiz"],
            ["Ocultar o recuperar al editar", "Ctrl + H", "visibility"],
            ["Abrir Inicio", "Super", "apps"],
        ]},
        {title: "Aplicaciones", rows: [
            ["Archivos", "Super + E", "folder"],
            ["Navegador", "Super + W", "language"],
            ["Terminal", "Super + T", "terminal"],
            ["Editor de texto", "Super + C", "edit_note"],
            ["Control de volumen", "Ctrl + Alt + V", "volume_up"],
            ["Monitor del sistema", "Ctrl + Mayús + Esc", "monitor_heart"],
            ["Historial del portapapeles", "Super + V", "content_paste"],
            ["Selector de emojis", "Super + Punto", "mood"],
        ]},
        {title: "Ventanas y escritorio", rows: [
            ...(windowsKeys ? [
                ["Elegir distribución", "Super + Z", "grid_view"],
                ["Encajar, maximizar o restaurar", "Super + flechas", "dashboard"],
                ["Mover a la otra pantalla", "Super + Mayús + ← / →", "desktop_windows"],
                ["Mostrar o recuperar el escritorio", "Super + D", "desktop_windows"],
                ["Minimizar todas", "Super + M", "minimize"],
                ["Recuperar el grupo", "Super + Mayús + M", "select_all"],
            ] : [
                ["Cambiar el foco", "Super + flechas", "swap_horiz"],
                ["Mover por dirección", "Super + Mayús + flechas", "drag_pan"],
                ["Arrastrar una ventana", "Super + Z", "drag_pan"],
            ]),
            ["Espacio de música", windowsKeys ? "Super + Alt + M" : "Super + M", "music_note"],
            ["Espacio de comunicación", windowsKeys ? "Super + Alt + D" : "Super + D", "chat"],
            ["Minimizar ventana", "Alt + F9", "minimize"],
            ["Cambiar de ventana", "Alt + Tab", "view_carousel"],
            ["Ventana anterior", "Mayús + Alt + Tab", "arrow_back"],
            ["Abrir selector o avanzar en el grupo", "Ctrl + Alt + Tab", "window"],
            ["Retroceder en el grupo", "Ctrl + Mayús + Alt + Tab", "arrow_back"],
            ["Mover (reordenar en Original)", "Super + botón izquierdo", "drag_pan"],
            ["Reordenar el mosaico", "Super + Mayús + botón izquierdo", "dashboard"],
            ["Redimensionar con el ratón", "Super + botón derecho", "open_in_full"],
            ["Maximizar o restaurar", "Super + Alt + F", "fit_screen"],
            ["Cerrar ventana", "Super + Q / Alt + F4", "close"],
            ["Pantalla completa", "Super + F", "fullscreen"],
            ["Alternar ventana flotante", "Super + Alt + Espacio", "picture_in_picture"],
            ["Barra lateral", "Super + N", "notifications"],
            ["Mostrar paneles", "Super + K", "dashboard"],
            ["Bloquear la sesión", "Super + L", "lock"],
            ["Menú de sesión", "Ctrl + Alt + Supr", "power_settings_new"],
            ["Fijar ventana flotante", "Super + P", "keep"],
        ]},
        {title: "Capturas y grabación", rows: [
            ["Captura de pantalla", "Impr Pant", "screenshot_monitor"],
            ["Captura con imagen congelada", "Super + Mayús + S", "crop"],
            ["Grabar pantalla", "Ctrl + Alt + R", "videocam"],
            ["Grabar con sonido", "Super + Alt + R", "mic"],
            ["Capturar una región", "Super + Mayús + Alt + S", "screenshot_region"],
            ["Grabar una región", "Super + Mayús + Alt + R", "screen_record"],
            ["Selector de color", "Super + Mayús + C", "colorize"],
        ]},
        {title: "Multimedia", rows: [
            ["Reproducir o pausar", "Ctrl + Super + Espacio", "play_pause"],
            ["Silenciar o activar el sonido", windowsKeys ? "Super + Ctrl + M" : "Super + Mayús + M", "volume_off"],
        ]},
    ]

    function filterRows(query: string): var {
        const normalize = s => PageRegistry.clean(s.replace(/(\w)-(\w)/g, "$1 $2")).replace(/\b(windows|win|meta)\b/g, "super").replace(/\bshift\b/g, "mayus").replace(/\bcontrol\b/g, "ctrl")
            .replace(/\benter\b/g, "intro").replace(/\bspace\b/g, "espacio").replace(/\bescape\b/g, "esc").replace(/\bdel(ete)?\b/g, "supr");
        const words = normalize(query).split(/[+\s]+/).filter(Boolean);
        const combination = query.includes("+") || (words.length > 1 && ["super", "ctrl", "alt", "mayus"].includes(words[0]));
        return sections.map(section => ({
            title: section.title,
            rows: section.rows.filter(row => {
                const alternatives = combination ? row[1].split(" / ") : [[section.title, row[0], row[1]].join(" ")];
                return alternatives.some(text => {
                    const terms = normalize(text).split(/[+\s]+/);
                    return words.every(word => terms.some(term => combination && word.length === 1 ? term === word : term.startsWith(word)));
                });
            })
        })).filter(section => section.rows.length);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SearchBar {
            id: filterField
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Accessible.name: "Filtrar atajos"
            placeholderText: width > 400 ? "Buscar por acción o combinación de teclas" : "Filtrar atajos"
            Keys.onEscapePressed: { clear(); focus = false; }
        }
        InfoRow {
            first: true
            last: true
            visible: !groups.count
            icon: "search_off"
            label: "No hay coincidencias"
            subtext: "Prueba con «captura» o «Super + T»"
        }
        Repeater {
            id: groups
            model: root.matches

            ColumnLayout {
                id: section
                required property var modelData
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall / 2
                SectionHeader {
                    text: section.modelData.title
                }
                Repeater {
                    model: section.modelData.rows
                    InfoRow {
                        required property int index
                        required property var modelData
                        first: index === 0
                        last: index === section.modelData.rows.length - 1
                        keycap: true
                        label: modelData[0]
                        value: modelData[1]
                        icon: modelData[2]
                    }
                }
            }
        }
    }
}

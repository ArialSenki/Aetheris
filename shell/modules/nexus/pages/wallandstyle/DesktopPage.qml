pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services
import QtQuick.Dialogs as Native
import qs.modules.background as Desk
import qs.utils

PageBase {
    id: root
    title: "Escritorio por pantalla"
    summary: "Haz clic derecho en el fondo para editarlo directamente"
    isSubPage: true
    property string selected
    readonly property var target: Quickshell.screens.find(s => s.name === selected)
        ?? Quickshell.screens.find(s => s === nState?.screen) ?? Quickshell.screens[0] ?? null
    readonly property string name: target?.name ?? ""
    readonly property var prefs: Desk.DesktopSettings.profile(name)
    readonly property bool ready: !!name && Desk.DesktopSettings.writable
    readonly property bool editing: Desk.DesktopSettings.editing(name)
    property bool confirmReset
    onNameChanged: confirmReset = false

    function addLink(screen, type, value) {
        if (screen !== name || !ready || !value) return;
        if (!prefs.shortcuts.some(s => s.value === value && s.type === type))
            Desk.DesktopSettings.toggleShortcut(name, type, value);
        else Desk.DesktopSettings.set(name, "icons", true);
    }
    property Native.FileDialog chooser: Native.FileDialog {
        property string destination
        property bool image
        nameFilters: image ? ["Imágenes (*.png *.jpg *.jpeg *.webp *.avif *.bmp)"] : ["Archivos (*)"]
        title: image ? "Fondo de pantalla" : "Añadir archivo"
        onAccepted: {
            const path = Paths.toLocalFile(selectedFile);
            if (!path || destination !== root.name) return;
            if (image) Desk.DesktopSettings.set(destination, "wallpaper", path);
            else root.addLink(destination, "file", path);
        }
    }
    property Native.FolderDialog folder: Native.FolderDialog {
        property string destination
        title: "Añadir carpeta"
        onAccepted: root.addLink(destination, "folder", Paths.toLocalFile(selectedFolder))
    }
    component Option: ToggleRow {
        required property string key
        disabled: !root.ready
        checked: root.prefs[key]
        onToggled: Desk.DesktopSettings.set(root.name, key, checked)
    }

    ColumnLayout {
        width: root.cappedWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader { first: true; text: "Pantalla" }
        Repeater {
            model: Quickshell.screens
            RowButton {
                required property var modelData
                required property int index
                first: index === 0
                last: index === Quickshell.screens.length - 1
                icon: modelData.name.startsWith("eDP") ? "laptop" : "monitor"
                text: (modelData.name.startsWith("eDP") ? "Portátil" : modelData.model || "Monitor") + " · " + modelData.name
                subtext: modelData.width + " × " + modelData.height
                trailingIcon: modelData.name === root.name ? "check_circle" : ""
                onClicked: root.selected = modelData.name
            }
        }
        SectionHeader { text: Desk.DesktopSettings.issue || "Apariencia" }
        RowButton {
            first: true
            icon: "wallpaper"
            text: "Elegir fondo"
            subtext: root.prefs.wallpaper.split("/").pop() || "Usa el fondo general"
            disabled: !root.ready
            onClicked: {
                root.chooser.image = true;
                root.chooser.destination = root.name;
                root.chooser.open();
            }
        }
        RowButton {
            visible: !!root.prefs.wallpaper
            icon: "undo"
            text: "Volver al fondo general"
            disabled: !root.ready
            onClicked: Desk.DesktopSettings.set(root.name, "wallpaper", "")
        }
        Option {
            key: "clean"
            text: "Modo limpio"
            subtext: "Oculta widgets y accesos sin perder su posición"
            last: true
        }
        SectionHeader { text: "Widgets" }
        Option { first: true; text: "Reloj"; key: "clock" }
        Option { text: "Calendario"; key: "calendar" }
        Option { text: "Rendimiento"; key: "performance" }
        Option { text: "Multimedia"; key: "media" }
        RowButton {
            icon: root.editing ? "done" : "open_with"
            text: root.editing ? "Terminar edición" : "Editar posiciones"
            disabled: !root.ready
            subtext: "Arrastra los elementos en el escritorio. Al editar se desactiva el modo limpio."
            onClicked: Desk.DesktopSettings.edit(root.name, !root.editing)
        }
        RowButton {
            last: true
            icon: "restart_alt"
            text: "Restablecer posiciones"
            disabled: !root.ready || !Object.keys(root.prefs.positions).length
            onClicked: Desk.DesktopSettings.resetPositions(root.name)
        }

        SectionHeader { text: "Accesos directos" }
        Option { key: "icons"; first: true; text: "Mostrar accesos" }
        Repeater {
            model: root.prefs.shortcuts
            RowButton {
                required property var modelData
                readonly property bool app: modelData.type === "app"
                text: app ? (StartMenu.visibleApps.find(r => r.app.id === modelData.value)?.app?.name ?? modelData.value)
                          : modelData.value.split("/").pop() || "/"
                icon: app ? "apps" : modelData.type === "folder" ? "folder" : "description"
                subtext: "Quitar del escritorio"
                trailingIcon: "remove_circle_outline"
                disabled: !root.ready
                onClicked: Desk.DesktopSettings.toggleShortcut(root.name, modelData.type, modelData.value)
            }
        }
        RowButton {
            icon: "create_new_folder"
            text: "Añadir carpeta"
            disabled: !root.ready
            onClicked: { root.folder.destination = root.name; root.folder.open(); }
        }
        RowButton {
            last: true
            icon: "note_add"
            text: "Añadir archivo"
            disabled: !root.ready
            onClicked: {
                root.chooser.image = false;
                root.chooser.destination = root.name;
                root.chooser.open();
            }
        }
        DialogSelectButton {
            property string destination
            onOpenChanged: if (open) destination = root.name
            enabled: root.ready
            rootParent: root.flickable
            icon: "add"
            label: "Añadir aplicación"
            header: "Aplicaciones"
            acceptLabel: "Añadir"
            model: StartMenu.visibleApps.filter(r => !root.prefs.shortcuts.some(s => s.type === "app" && s.value === r.app.id))
                .map(r => ({id:r.app.id, label:r.app.name}))
            onAccepted: root.addLink(destination, "app", selectedItem)
        }
        SectionHeader { text: "Valores predeterminados" }
        RowButton {
            first: true
            last: !root.confirmReset
            icon: "restore"
            text: root.confirmReset ? "Confirmar restablecimiento" : "Restablecer este escritorio"
            subtext: "Elimina la personalización de " + root.name + " y conserva tus archivos"
            disabled: !root.ready
            onClicked: {
                if (root.confirmReset) Desk.DesktopSettings.reset(root.name);
                root.confirmReset = !root.confirmReset;
            }
        }
        RowButton {
            last: true
            visible: root.confirmReset
            icon: "close"
            text: "Cancelar"
            onClicked: root.confirmReset = false
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Copias de seguridad"
    summary: Maintenance.history.length ? "Última copia · " + Maintenance.history[0].date : "Conserva una copia de tu configuración"
    Component.onCompleted: Maintenance.refresh()
    property int limit: 10
    readonly property string query: PageRegistry.clean(filterField.text)
    readonly property var matches: query ? Maintenance.history.filter(item =>
        PageRegistry.clean([item.label, item.date, item.version, item.protected ? "protegida" : ""].join(" ")).includes(query)) : Maintenance.history
    readonly property var shown: matches.slice(0, limit)
    onQueryChanged: limit = 10
    property Timer refreshLock: Timer {
        interval: 4500
        repeat: true
        running: root.visible && !!Maintenance.data.locked && !Maintenance.updating
        onTriggered: Maintenance.refresh()
    }
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        MaintenanceCard {
            blocked: !!Maintenance.data.pending
            icon: Maintenance.busy && Maintenance.action === "guardar" ? "sync" : "backup"
            heading: Maintenance.data.locked ? "Pacman está ocupado" : Maintenance.data.pending ? "Revisa la actualización pendiente" : "Configuración del escritorio"
            description: "Incluye ajustes de Aetheris, Hyprland, terminal y accesos. No incluye documentos ni juegos."
            actionText: "Crear copia"
            onTriggered: Maintenance.run("guardar")
        }
        MaintenanceNotice {}
        SectionHeader {
            text: "Programación"
        }
        SelectRow {
            first: true
            label: "Copias periódicas"
            subtext: Maintenance.data.timer ? "Se conservan las 3 últimas copias programadas" : "El programador no está activo"
            enabled: !!Maintenance.data.timer && !Maintenance.busy
            menuItems: [
                MenuItem {
                    text: "Desactivadas"
                    value: "off"
                },
                MenuItem {
                    text: "Diarias"
                    value: "daily"
                },
                MenuItem {
                    text: "Semanales"
                    value: "weekly"
                }
            ]
            active: menuItems.find(i => i.value === (Maintenance.data.freq || "off"))
            onSelected: i => Maintenance.run("frecuencia", i.value)
        }
        RowButton {
            last: true
            icon: "folder_open"
            text: "Abrir carpeta de copias"
            subtext: "Guarda una copia en otro disco para protegerla"
            trailingIcon: "open_in_new"
            onClicked: Maintenance.openFolder("")
        }
        SectionHeader {
            text: "Historial · " + root.shown.length + " de " + root.matches.length
        }
        SearchBar {
            id: filterField
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.bottomMargin: Tokens.spacing.small
            visible: Maintenance.history.length > 1 || !!text
            placeholderText: "Buscar por fecha, tipo o versión"
            Accessible.name: placeholderText
            Keys.onEscapePressed: clear()
        }
        InfoRow {
            first: true
            last: true
            visible: !root.matches.length && !Maintenance.busy
            label: root.query ? "Ninguna copia coincide con la búsqueda" : "Aún no hay copias"
            icon: "history"
        }
        Repeater {
            model: root.shown
            NavRow {
                required property var modelData
                required property int index
                first: index === 0
                last: index === root.shown.length - 1
                icon: modelData.protected ? "shield" : "history"
                text: modelData.label + " · " + modelData.date
                subtext: "Aetheris " + modelData.version + " · " + modelData.size
                onClicked: {
                    root.nState.selectedBackup = modelData.id;
                    root.nState.openSubPage(1);
                }
            }
        }
        RowButton {
            visible: root.matches.length > root.limit
            first: true
            last: true
            icon: "expand_more"
            text: "Mostrar más copias"
            subtext: (root.matches.length - root.shown.length) + " restantes"
            onClicked: root.limit += 10
        }
    }
}

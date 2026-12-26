pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Paquetes pendientes"
    isSubPage: true
    property int limit: 25
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var filtered: query ? Maintenance.packages.filter(p => (p.name + " " + p.change).toLowerCase().includes(query)) : Maintenance.packages
    readonly property var shown: filtered.slice(0, limit)
    onQueryChanged: limit = 25
    summary: "Arch · " + filtered.length + " de " + Maintenance.packages.length + " paquetes"
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        SearchBar {
            id: search
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            placeholderText: "Buscar paquete o versión"
            Keys.onEscapePressed: clear()
            Accessible.name: placeholderText
        }
        SectionHeader {
            first: false
            text: "Versión instalada → versión disponible"
        }
        Repeater {
            model: root.shown
            InfoRow {
                required property int index
                required property var modelData
                first: index === 0
                last: index === root.shown.length - 1
                icon: "deployed_code"
                label: modelData.name
                subtext: modelData.change
            }
        }
        InfoRow {
            visible: !root.filtered.length
            first: true
            last: true
            icon: "search_off"
            label: "No hay paquetes que coincidan"
        }
        RowButton {
            visible: root.shown.length < root.filtered.length
            first: true
            last: true
            icon: "expand_more"
            text: "Mostrar más paquetes"
            subtext: root.shown.length + " de " + root.filtered.length
            onClicked: root.limit += 25
        }
        SectionHeader {
            text: "Esta consulta incluye los repositorios de Pacman. No incluye AUR."
            wrapMode: Text.WordWrap
        }
    }
}

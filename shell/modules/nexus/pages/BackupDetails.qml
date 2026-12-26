pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Detalles de la copia"
    isSubPage: true
    readonly property var entry: Maintenance.history.find(i => i.id === root.nState.selectedBackup)
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        MaintenanceNotice {}
        SectionHeader {
            first: true
            text: root.entry?.date ?? "Copia no disponible"
        }
        InfoRow {
            first: true
            icon: "backup"
            label: root.entry?.label ?? "Sin copia"
            value: root.entry?.size ?? ""
        }
        InfoRow {
            label: "Aetheris Shell"
            icon: "desktop_windows"
            value: root.entry?.version ?? ""
        }
        RowButton {
            text: "Comprobar integridad"
            icon: "verified"
            disabled: !root.entry?.full || Maintenance.busy
            onClicked: Maintenance.run("integridad", root.entry.id)
        }
        RowButton {
            last: true
            text: "Explorar archivos"
            icon: "folder_open"
            trailingIcon: "open_in_new"
            disabled: !root.entry
            onClicked: Maintenance.openFolder(root.entry.id)
        }
        SectionHeader {
            text: "Recuperación"
            visible: !!root.entry?.full
        }
        InfoRow {
            first: true
            label: "Se creará una copia antes de restaurar"
            subtext: root.entry?.compatible ? "Los cambios se completarán al volver a iniciar sesión" : "Esta versión permite recuperar las preferencias"
            icon: "restore"
            visible: !!root.entry?.full
        }
        ConfirmAction {
            rootParent: root.flickable
            visible: !!root.entry?.full
            icon: "tune"
            label: "Restaurar preferencias…"
            header: "Recuperar preferencias"
            detail: "Se sustituirán los ajustes de Aetheris, los monitores, los atajos y las aplicaciones predeterminadas de Hyprland por los de la copia del " + (root.entry?.date ?? "") + ". Se conservará la interfaz actual."
            acceptLabel: "Restaurar"
            onAccepted: Maintenance.run("preferencias", root.entry.id)
        }
        ConfirmAction {
            rootParent: root.flickable
            Layout.topMargin: Tokens.spacing.small
            visible: !!root.entry?.compatible
            icon: "settings_backup_restore"
            label: "Restaurar interfaz y preferencias…"
            header: "Recuperar el escritorio"
            detail: "Se restaurarán la interfaz de Aetheris, sus preferencias y los accesos del lanzador. Se comprobará la compatibilidad antes del cambio. Las políticas de acceso seguirán siendo las de Arch."
            acceptLabel: "Restaurar"
            onAccepted: Maintenance.run("restaurar", root.entry.id)
        }
        SectionHeader {
            text: "Gestión"
            visible: !!root.entry && !root.entry.protected
        }
        ConfirmAction {
            rootParent: root.flickable
            visible: !!root.entry && !root.entry.protected
            icon: "delete"
            label: "Enviar a la papelera…"
            header: "Retirar esta copia"
            detail: "Se enviará a la papelera la copia del " + (root.entry?.date ?? "") + ". Podrás recuperarla desde el gestor de archivos."
            acceptLabel: "Enviar a la papelera"
            onAccepted: {
                Maintenance.run("papelera", root.entry.id);
                root.nState.closeSubPage();
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Actualizaciones"
    readonly property int count: Maintenance.packages.length
    readonly property var info: Maintenance.data
    readonly property var aur: info.aur ?? ({})
    readonly property var external: aur.packages ?? []
    summary: "Repositorios de Arch, AUR y compatibilidad del escritorio"
    Component.onCompleted: Maintenance.refresh()
    property Timer refreshLock: Timer {
        interval: 4500
        repeat: true
        running: root.visible && !!Maintenance.data.locked && !Maintenance.updating
        onTriggered: Maintenance.run("estado")
    }
    property Connections listener: Connections {
        property string previous: ""
        target: Maintenance
        function onJobChanged() {
            const key = (Maintenance.job.status || "") + (Maintenance.job.token || "");
            if (previous !== key && key) {
                root.flickable.cancelFlick();
                root.flickable.contentY = -root.flickable.topMargin;
            }
            previous = key;
        }
    }
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        MaintenanceNotice {}
        UpdateProgress {}
        RowButton {
            first: true
            last: true
            visible: !!root.info.pending && !Maintenance.updating
            text: "Revisa la integración antes de actualizar"
            icon: "warning"
            trailingIcon: "chevron_right"
            disabled: Maintenance.busy
            onClicked: Maintenance.run("revisar")
        }
        MaintenanceCard {
            visible: !Maintenance.updating
            icon: root.info.locked ? "lock_clock" : Maintenance.busy && Maintenance.action === "consulta" ? "sync" : !Maintenance.checked ? "system_update_alt" : root.count ? "downloading" : "check_circle"
            heading: root.info.locked ? "Pacman está ocupado" : !Maintenance.checked ? "Actualizaciones de Arch" : !root.count ? "Repositorios de Arch al día" : root.count === 1 ? "1 actualización disponible" : root.count + " actualizaciones disponibles"
            description: Maintenance.checked ? "Última consulta · " + (Maintenance.data.query?.date ?? "") : "Consulta los paquetes de los repositorios configurados."
            actionText: Maintenance.busy && Maintenance.action === "consulta" ? "Buscando…" : "Buscar"
            onTriggered: Maintenance.run("consulta")
        }
        SectionHeader {
            text: "Paquetes pendientes de Arch"
            visible: root.count > 0 && !Maintenance.updating
        }
        NavRow {
            first: true
            text: "Ver paquetes y versiones"
            visible: root.count > 0 && !Maintenance.updating
            icon: "inventory_2"
            subtext: Maintenance.packages.slice(0, 3).map(p => p.name).join(", ") + (root.count > 3 ? "…" : "")
            onClicked: root.nState.openSubPage(1)
        }
        ConfirmAction {
            visible: root.count > 0 && !Maintenance.updating
            rootParent: root.flickable
            enabled: !Maintenance.busy && !root.info.locked && !root.info.pending
            icon: "system_update_alt"
            label: "Actualizar el sistema…"
            header: "Actualizar Arch Linux"
            detail: "Se guardará una copia de Aetheris. Autoriza Pacman en la ventana del sistema y revisa aquí la lista final antes de instalar. La copia solo recupera el escritorio."
            acceptLabel: "Preparar actualización"
            onAccepted: Maintenance.run("actualizar-arch")
        }
        SectionHeader { text: "Paquetes de la comunidad · AUR" }
        InfoRow {
            first: true
            icon: "inventory_2"
            label: !root.aur.date ? "AUR" : root.external.length === 1 ? "1 versión nueva en AUR" : root.external.length + " versiones nuevas en AUR"
            subtext: root.aur.date ? "Consultados " + root.aur.total + " · Sin identificar " + root.aur.missing : "Busca versiones y revisa cada receta antes de instalar"
            value: root.aur.date || ""
        }
        Repeater {
            model: root.external
            RowButton {
                required property var modelData
                text: modelData.name
                subtext: modelData.change + " · Revisar receta y actualizar"
                disabled: Maintenance.busy || !!root.info.locked || !!root.info.pending
                icon: "package_2"
                trailingIcon: "chevron_right"
                onClicked: Maintenance.run("preparar-aur", modelData.name)
            }
        }
        ConfirmAction {
            rootParent: root.flickable
            enabled: !Maintenance.busy && !root.info.locked
            icon: "search"
            label: "Consultar AUR…"
            header: "Consultar versiones en AUR"
            detail: "Se enviarán a aur.archlinux.org los nombres de paquetes externos, salvo Aetheris y Caelestia. Solo se comparan versiones publicadas. Las revisiones Git requieren comprobación manual. No se instalará nada."
            acceptLabel: "Consultar"
            onAccepted: Maintenance.run("consulta-aur")
        }
        SectionHeader {
            text: "Aetheris y Hyprland"
        }
        InfoRow {
            first: true
            icon: "desktop_windows"
            label: "Aetheris Shell"
            value: root.info.versions?.[0] ?? "…"
        }
        InfoRow {
            icon: "terminal"
            label: "Aetheris CLI"
            value: root.info.versions?.[1] ?? "…"
        }
        InfoRow {
            last: true
            icon: "window"
            label: "Hyprland"
            value: root.info.versions?.[2] ?? "…"
        }
        SectionHeader {
            text: "Personalización"
        }
        RowButton {
            first: true
            icon: Maintenance.review ? "warning" : "verified_user"
            text: Maintenance.review ? "Revisar compatibilidad" : "Verificar la interfaz"
            subtext: Maintenance.review ? root.info.health : root.info.online ? "Comprobación automática activa tras actualizar" : "Comprobación automática inactiva"
            disabled: Maintenance.busy
            onClicked: Maintenance.run(Maintenance.review ? "revisar" : "verificar")
        }
        NavRow {
            last: true
            icon: "backup"
            text: "Copias de seguridad"
            subtext: Maintenance.history.length ? "Última copia · " + Maintenance.history[0].date : "Guardar la configuración actual"
            onClicked: root.nState.currentPageIdx = 13
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services
import qs.modules.lock.center as Face

PageBase {
    id: root
    title: "Pantalla de bloqueo"
    summary: "Vista previa sin bloquear el equipo"
    isSubPage: true

    component SwitchOption: ToggleRow {
        required property string option
        disabled: !LockStyle.writable
        checked: LockStyle[option]
        onToggled: LockStyle.set(option, checked)
    }
    component Choice: SelectRow {
        required property string option
        enabled: LockStyle.writable
        active: menuItems.find(i => i.value === LockStyle[option]) ?? null
        onSelected: item => LockStyle.set(option, item.value)
    }

    ColumnLayout {
        width: root.cappedWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        spacing: Tokens.spacing.extraSmall / 2

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: sample.implicitHeight + 2 * Tokens.padding.large
            color: Colours.tPalette.m3surfaceContainer
            ColumnLayout {
                id: sample
                anchors.centerIn: parent
                width: parent.width - 2 * Tokens.padding.medium
                Face.Clock {
                    Layout.fillWidth: true
                    centerScale: 0.44
                }
                StyledText {
                    visible: LockStyle.dateStyle !== "hidden"
                    Layout.alignment: Qt.AlignHCenter
                    text: Time.format(LockStyle.dateStyle === "short" ? "ddd, d MMM" : Tr.locale.name.startsWith("es") ? "dddd, d 'de' MMMM 'de' yyyy" : "dddd, d MMMM yyyy")
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
        }
        SectionHeader { visible: !!LockStyle.issue; text: LockStyle.issue }
        SectionHeader { text: "Reloj y perfil" }
        Choice {
            first: true
            label: "Formato de hora"
            option: "clockFormat"
            menuItems: [
                MenuItem { text: "Del sistema"; value: "system" },
                MenuItem { text: "24 horas"; value: "24" },
                MenuItem { text: "12 horas"; value: "12" }
            ]
        }
        SwitchOption { text: "Mostrar segundos"; option: "showSeconds" }
        Choice {
            label: "Fecha"
            option: "dateStyle"
            menuItems: [
                MenuItem { text: "Completa"; value: "long" },
                MenuItem { text: "Breve"; value: "short" },
                MenuItem { text: "Oculta"; value: "hidden" }
            ]
        }
        SwitchOption { last: true; text: "Foto de perfil"; option: "showProfile" }

        SectionHeader { text: "Privacidad" }
        Choice {
            first: true
            label: "Notificaciones"
            option: "notifications"
            enabled: LockStyle.writable && !Config.lock.hideNotifs
            subtext: Config.lock.hideNotifs ? "La configuración general las mantiene ocultas" :
                LockStyle.notifications === "full" ? "Cualquier persona podrá leer el contenido" : "El contenido se mantiene oculto"
            active: menuItems.find(i => i.value === (Config.lock.hideNotifs ? "hidden" : LockStyle.notifications)) ?? null
            menuItems: [
                MenuItem { text: "Ocultas"; value: "hidden" },
                MenuItem { text: "Solo cantidad"; value: "count" },
                MenuItem { text: "Completas"; value: "full" }
            ]
        }
        SwitchOption { text: "Reproductor"; option: "showMedia"; last: !LockStyle.showMedia }
        SwitchOption {
            visible: LockStyle.showMedia
            last: true
            text: "Detalles de reproducción"
            subtext: "Muestra el título y el artista con la sesión bloqueada"
            option: "showTrack"
        }

        SectionHeader { text: "Paneles laterales" }
        SwitchOption { first: true; text: "Tiempo"; option: "showWeather" }
        SwitchOption { text: "Información del sistema"; option: "showSystem" }
        SwitchOption { last: true; text: "Uso de recursos"; option: "showResources" }
    }
}

pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Active window")
    isSubPage: true
    summary: "Título y detalles de la ventana en la barra de tareas"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        ToggleRow {
            first: true
            text: "Acortar el título"
            subtext: "Conservar la última parte después del guion"
            checked: Config.bar.activeWindow.compact
            onToggled: GlobalConfig.bar.activeWindow.compact = checked
        }

        ToggleRow {
            text: "Invertir la dirección del texto"
            subtext: checked ? "De abajo arriba" : "De arriba abajo"
            checked: Config.bar.activeWindow.inverted
            onToggled: GlobalConfig.bar.activeWindow.inverted = checked
        }

        ToggleRow {
            last: !checked
            text: "Mostrar detalles de la ventana"
            subtext: "Información de la aplicación y su ubicación"
            checked: Config.bar.popouts.activeWindow
            onToggled: GlobalConfig.bar.popouts.activeWindow = checked
        }

        ToggleRow {
            last: true
            visible: Config.bar.popouts.activeWindow
            text: Tr.tr("Popout on hover")
            subtext: checked ? "Pasa el puntero por el título" : "Haz clic en el título para abrir los detalles"
            checked: Config.bar.activeWindow.showOnHover
            onToggled: GlobalConfig.bar.activeWindow.showOnHover = checked
        }
    }
}

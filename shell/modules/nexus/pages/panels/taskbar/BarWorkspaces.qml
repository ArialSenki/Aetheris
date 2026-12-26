pragma ComponentBehavior: Bound

import QtQuick.Layouts
import qs.components.controls
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Workspaces")
    isSubPage: true
    summary: "Indicadores de la barra e iconos de las ventanas"
    readonly property list<MenuItem> styles: [
        MenuItem { text: "Formas"; value: BarWorkspaceDisplay.Shapes },
        MenuItem { text: "Etiquetas"; value: BarWorkspaceDisplay.Text },
        MenuItem { text: "Iconos"; value: BarWorkspaceDisplay.Icons }
    ]
    readonly property bool windowIcons: Config.bar.workspaces.showWindows || Config.bar.workspaces.showWindowsOnSpecialWorkspaces

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader { first: true; text: "Distribución" }
        StepperRow {
            first: true
            // TRANSLATORS: the number of workspaces shown on the bar
            label: Tr.trCtx("Shown", "bar workspaces")
            subtext: Tr.tr("Number of workspaces displayed")
            value: Config.bar.workspaces.shown
            from: 1
            to: 20
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.shown = v
        }

        SelectRow {
            label: "Estilo de los espacios"
            menuItems: root.styles
            active: menuItems.find(i => i.value === Config.bar.workspaces.displayType) ?? null
            onSelected: item => GlobalConfig.bar.workspaces.displayType = item.value
        }
        SelectRow {
            label: "Espacios especiales"
            menuItems: root.styles
            active: menuItems.find(i => i.value === Config.bar.workspaces.specialDisplayType) ?? null
            onSelected: item => GlobalConfig.bar.workspaces.specialDisplayType = item.value
        }
        ToggleRow {
            text: Tr.trCtx("Active indicator", "bar workspaces")
            checked: Config.bar.workspaces.activeIndicator
            onToggled: GlobalConfig.bar.workspaces.activeIndicator = checked
        }

        ToggleRow {
            visible: Config.bar.workspaces.activeIndicator
            text: Tr.trCtx("Active trail", "bar workspaces")
            checked: Config.bar.workspaces.activeTrail
            onToggled: GlobalConfig.bar.workspaces.activeTrail = checked
        }

        ToggleRow {
            text: Tr.trCtx("Occupied background", "bar workspaces")
            checked: Config.bar.workspaces.occupiedBg
            onToggled: GlobalConfig.bar.workspaces.occupiedBg = checked
        }

        ToggleRow {
            text: Tr.trCtx("Show unoccupied", "bar workspaces")
            subtext: Tr.tr("Show workspaces that are inactive and empty")
            checked: Config.bar.workspaces.showUnoccupied
            onToggled: GlobalConfig.bar.workspaces.showUnoccupied = checked
        }

        ToggleRow {
            last: true
            text: Tr.trCtx("Per monitor", "bar workspaces")
            subtext: Tr.tr("Hide workspaces not on the current monitor")
            checked: Config.bar.workspaces.perMonitor
            onToggled: GlobalConfig.bar.workspaces.perMonitor = checked
        }

        SectionHeader { text: "Ventanas abiertas" }
        ToggleRow {
            first: true
            text: Tr.trCtx("Show windows", "bar workspaces")
            subtext: Tr.tr("Show icons of open windows on each workspace")
            checked: Config.bar.workspaces.showWindows
            onToggled: GlobalConfig.bar.workspaces.showWindows = checked
        }

        ToggleRow {
            last: !root.windowIcons
            text: Tr.trCtx("Windows on special workspaces", "bar workspaces")
            checked: Config.bar.workspaces.showWindowsOnSpecialWorkspaces
            onToggled: GlobalConfig.bar.workspaces.showWindowsOnSpecialWorkspaces = checked
        }

        StepperRow {
            last: true
            visible: root.windowIcons
            subtext: "El valor 0 oculta los iconos en todos los espacios"
            label: Tr.trCtx("Max window icons", "bar workspaces")
            value: Config.bar.workspaces.maxWindowIcons
            from: 0
            to: 20
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.maxWindowIcons = v
        }
    }
}

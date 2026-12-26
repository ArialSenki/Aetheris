pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.utils
import qs.services
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common

PageBase {
    id: root

    title: "Barra de tareas y bordes"
    isSubPage: true
    summary: "Personaliza cada pantalla y organiza los componentes comunes"
    readonly property var labels: ({
        logo: "Logotipo",
        workspaces: Tr.tr("Workspaces"),
        spacer: "Espacio flexible",
        activeWindow: Tr.tr("Active window"),
        tray: Tr.tr("Tray"),
        clock: Tr.tr("Clock"),
        statusIcons: Tr.tr("Status icons"),
        power: "Ajustes y sesión"
    })
    readonly property var screens: Quickshell.screens.filter(s => s.name)
    readonly property var exclusions: GlobalConfig.bar.excludedScreens
    readonly property int shown: screens.filter(s => !Strings.testRegexList(exclusions, s.name)).length

    function setScreen(name: string, show: bool): void {
        // Preserve disconnected monitors and any user-defined regular expressions.
        const others = exclusions.filter(entry => entry !== name);
        if (!screens.some(s => s.name === name) || Strings.testRegexList(others, name))
            return;
        if (show)
            GlobalConfig.bar.excludedScreens = others;
        else if (shown > 1)
            GlobalConfig.bar.excludedScreens = [...others, name];
    }

    function componentEnabled(name: string): bool {
        return GlobalConfig.bar.entries.values.some(entry => entry.id === name && entry.enabled);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            visible: root.screens.length > 0
            text: "Visibilidad por pantalla"
        }
        Repeater {
            model: root.screens
            ToggleRow {
                required property var modelData
                required property int index
                readonly property bool rule: Strings.testRegexList(root.exclusions.filter(e => e !== modelData.name), modelData.name)
                first: index === 0
                last: index === root.screens.length - 1
                text: (modelData.name.startsWith("eDP-") ? "Portátil" : modelData.model || "Monitor externo") + " · " + modelData.name
                checked: !Strings.testRegexList(root.exclusions, modelData.name)
                disabled: rule || (checked && root.shown === 1)
                subtext: rule ? "Oculta por una regla personalizada" : !checked ? "Sin barra ni activación al acercar el cursor. Super abre Inicio." :
                    (EdgeSettings.profile(modelData).persistent ? "Siempre visible en el escritorio" : "Ocultación automática") +
                    (disabled ? " · Última barra activa" : " · " + modelData.width + " × " + modelData.height)
                onToggled: root.setScreen(modelData.name, checked)
            }
        }

        EdgeProfiles { outputs: root.screens }
        SectionHeader { text: "Controles comunes" }
        StepperRow {
            first: true
            last: true
            label: "Arrastre para mostrar la barra (px)"
            subtext: "Se aplica cuando la barra se oculta automáticamente"
            value: Config.bar.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.bar.dragThreshold = v
        }
        // Components
        SectionHeader {
            text: Tr.tr("Components")
        }

        NavRow {
            first: true
            icon: "workspaces"
            text: Tr.tr("Workspaces")
            subtext: root.componentEnabled("workspaces") ? Tr.tr("Indicators, window icons") : "Oculto · Actívalo en Orden y visibilidad"
            onClicked: root.nState.openSubPage(7)
        }

        NavRow {
            icon: "web_asset"
            text: Tr.tr("Active window")
            subtext: root.componentEnabled("activeWindow") ? Tr.tr("Title display, popout") : "Oculto · Actívalo en Orden y visibilidad"
            onClicked: root.nState.openSubPage(8)
        }

        NavRow {
            icon: "widgets"
            text: Tr.tr("Tray")
            subtext: root.componentEnabled("tray") ? Tr.tr("System tray icons") : "Oculto · Actívalo en Orden y visibilidad"
            onClicked: root.nState.openSubPage(9)
        }

        NavRow {
            icon: "signal_cellular_alt"
            text: Tr.tr("Status icons")
            subtext: root.componentEnabled("statusIcons") ? Tr.tr("Visible indicators") : "Oculto · Actívalo en Orden y visibilidad"
            onClicked: root.nState.openSubPage(10)
        }

        NavRow {
            last: true
            icon: "schedule"
            text: Tr.tr("Clock")
            subtext: root.componentEnabled("clock") ? Tr.tr("Date, icon, background") : "Oculto · Actívalo en Orden y visibilidad"
            onClicked: root.nState.openSubPage(11)
        }

        SectionHeader { text: "Orden y visibilidad" }
        ListEditor {
            z: 1
            first: true
            values: GlobalConfig.bar.entries.values
            function labelFor(item: var): string {
                return root.labels[item.id] ?? item.id;
            }
            function toggledFor(item: var): bool {
                return item.enabled;
            }
            onItemMoved: (from, to) => GlobalConfig.bar.entries.move(from, to)
            onItemRemoved: index => GlobalConfig.bar.entries.remove(index)
            onItemToggled: (index, checked) => GlobalConfig.bar.entries.at(index).enabled = checked
        }
        DialogSelectButton {
            rootParent: root.flickable
            icon: "add"
            label: "Añadir un componente"
            header: "Componentes disponibles"
            acceptLabel: Tr.trCtx("Add", "button")
            model: Object.keys(root.labels)
                .filter(key => key === "spacer" || !GlobalConfig.bar.entries.values.some(entry => entry.id === key))
                .map(key => ({id: key, label: root.labels[key]}))
            onAccepted: {
                if (model.some(item => item.id === selectedItem))
                    GlobalConfig.bar.entries.insert({id: selectedItem, enabled: true});
            }
        }

        // Scroll actions
        SectionHeader {
            text: Tr.tr("Scroll actions")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Workspaces")
            subtext: Tr.tr("Scroll over the workspace indicator to switch workspaces")
            disabled: !root.componentEnabled("workspaces")
            checked: Config.bar.scrollActions.workspaces
            onToggled: GlobalConfig.bar.scrollActions.workspaces = checked
        }

        ToggleRow {
            text: Tr.tr("Volume")
            subtext: Tr.tr("Scroll on the top half of the bar to adjust volume")
            checked: Config.bar.scrollActions.volume
            onToggled: GlobalConfig.bar.scrollActions.volume = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Brightness")
            subtext: Tr.tr("Scroll on the bottom half of the bar to adjust brightness")
            checked: Config.bar.scrollActions.brightness
            onToggled: GlobalConfig.bar.scrollActions.brightness = checked
        }
    }
}

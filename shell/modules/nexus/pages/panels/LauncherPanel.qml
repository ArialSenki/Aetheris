pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root

    title: "Menú Inicio"
    isSubPage: true
    summary: "Super para abrir · Ctrl + E para organizar accesos"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // General
        SectionHeader {
            first: true
            text: Tr.tr("General")
        }

        ToggleRow {
            first: true
            text: Tr.trCtx("Enabled", "toggle label")
            checked: Config.launcher.enabled
            onToggled: GlobalConfig.launcher.enabled = checked
        }

        ToggleRow {
            text: Tr.tr("Show on hover")
            subtext: "Acerca el puntero al borde inferior"
            disabled: !Config.launcher.enabled
            checked: Config.launcher.showOnHover
            onToggled: GlobalConfig.launcher.showOnHover = checked
        }

        TextFieldRow {
            last: true
            label: Tr.tr("Action prefix")
            subtext: "Escribe un símbolo o déjalo vacío para usar >"
            errorText: "Usa un único símbolo, por ejemplo > o !"
            value: GlobalConfig.launcher.actionPrefix === ">" ? "" : GlobalConfig.launcher.actionPrefix
            placeholderText: ">"
            maximumLength: 1
            smallField: true
            validate: /^[!-\x2f:-@\x5b-\x60{-~¡¿]$/
            onEditingFinished: value => {
                if (!field.valid)
                    return;
                GlobalConfig.launcher.actionPrefix = value || ">";
                if (GlobalConfig.launcher.actionPrefix === ">")
                    clear();
            }
        }

        SectionHeader { text: "Aplicaciones y accesos" }
        ToggleRow {
            first: true
            text: "Inicio con accesos anclados"
            subtext: StartMenu.issue || "Desactívalo para usar la lista clásica"
            checked: StartMenu.options.home
            disabled: !StartMenu.writable
            onToggled: StartMenu.setOption("home", checked)
        }
        ToggleRow {
            visible: StartMenu.options.home
            text: "Sugerencias"
            subtext: "Mientras no haya aplicaciones ancladas"
            checked: StartMenu.options.suggestions
            disabled: !StartMenu.writable
            onToggled: StartMenu.setOption("suggestions", checked)
        }
        StepperRow {
            visible: StartMenu.options.home
            label: "Filas de accesos anclados"
            subtext: "Se ajustan al espacio disponible"
            value: StartMenu.options.rows
            enabled: StartMenu.writable
            from: 1
            to: 2
            onMoved: v => StartMenu.setOption("rows", v)
        }
        ToggleRow {
            visible: StartMenu.options.home
            text: "Orden alfabético"
            subtext: "Si se desactiva, se ordenan por frecuencia de uso"
            checked: StartMenu.options.alphabetical
            disabled: !StartMenu.writable
            onToggled: StartMenu.setOption("alphabetical", checked)
        }
        ToggleRow {
            text: "Descripción de cada aplicación"
            checked: StartMenu.options.descriptions
            disabled: !StartMenu.writable
            onToggled: StartMenu.setOption("descriptions", checked)
        }
        NavRow {
            last: true
            icon: "apps"
            objectName: "startManageApps"
            text: "Gestionar aplicaciones"
            subtext: StartMenu.pins.length + " ancladas · " + StartMenu.hiddenApps.length + " ocultas"
            onClicked: {
                root.nState.currentPageIdx = 8;
                root.nState.openSubPage(1);
            }
        }

        SectionHeader { text: "Pestañas de Inicio" }
        StartTabSettings {}

        // Display
        SectionHeader {
            text: Tr.tr("Display")
        }

        StepperRow {
            first: true
            label: Tr.tr("Max items shown")
            value: Config.launcher.maxShown
            from: 1
            to: 20
            stepSize: 1
            onMoved: v => GlobalConfig.launcher.maxShown = v
        }

        StepperRow {
            last: Config.launcher.showOnHover
            label: Tr.tr("Max wallpapers")
            value: Config.launcher.maxWallpapers
            from: 1
            to: 30
            stepSize: 1
            onMoved: v => GlobalConfig.launcher.maxWallpapers = v
        }

        StepperRow {
            last: true
            visible: !Config.launcher.showOnHover
            label: Tr.tr("Drag threshold")
            subtext: Tr.tr("Pixels dragged before the launcher opens")
            value: Config.launcher.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.launcher.dragThreshold = v
        }

        // Behaviour
        SectionHeader {
            text: Tr.tr("Behaviour")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Vim keybinds")
            subtext: Tr.tr("Navigate results with Ctrl+hjkl")
            checked: GlobalConfig.launcher.vimKeybinds
            onToggled: GlobalConfig.launcher.vimKeybinds = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Enable dangerous actions")
            subtext: Tr.tr("Allow actions that shut down or log out")
            checked: GlobalConfig.launcher.enableDangerousActions
            onToggled: GlobalConfig.launcher.enableDangerousActions = checked
        }

        // Fuzzy search
        SectionHeader {
            text: Tr.tr("Fuzzy search")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Apps")
            checked: GlobalConfig.launcher.useFuzzy.apps
            onToggled: GlobalConfig.launcher.useFuzzy.apps = checked
        }

        ToggleRow {
            text: Tr.tr("Actions")
            checked: GlobalConfig.launcher.useFuzzy.actions
            onToggled: GlobalConfig.launcher.useFuzzy.actions = checked
        }

        ToggleRow {
            text: Tr.tr("Schemes")
            checked: GlobalConfig.launcher.useFuzzy.schemes
            onToggled: GlobalConfig.launcher.useFuzzy.schemes = checked
        }

        ToggleRow {
            text: Tr.tr("Variants")
            checked: GlobalConfig.launcher.useFuzzy.variants
            onToggled: GlobalConfig.launcher.useFuzzy.variants = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Wallpapers")
            checked: GlobalConfig.launcher.useFuzzy.wallpapers
            onToggled: GlobalConfig.launcher.useFuzzy.wallpapers = checked
        }
    }
}

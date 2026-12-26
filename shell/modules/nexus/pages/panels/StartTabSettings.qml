pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.modules.launcher.services as Launch
import qs.services

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall / 2
    readonly property var selected: StartMenu.options.tabs
    readonly property var ordered: {
        const ids = [...selected, ...StartMenu.optionalTabs.filter(id => !selected.includes(id))];
        return ids.map(id => Launch.StartTabs.catalog.find(t => t.id === id));
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.medium
        Layout.rightMargin: Tokens.padding.medium
        Layout.bottomMargin: Tokens.spacing.small
        font: Tokens.font.body.small
        color: Colours.palette.m3onSurfaceVariant
        wrapMode: Text.Wrap
        text: !Launch.StartTabs.prefix ? "Define un prefijo de acciones para usar pestañas." :
            "Aplicaciones siempre va primero. " + (Launch.StartTabs.shown.length === 1 ?
                "La barra de pestañas está oculta." : "Usa las flechas para ordenar las demás.") +
                " Puedes buscar acciones escribiendo " + Launch.StartTabs.prefix
    }

    component Step: IconButton {
        required property string hint
        type: IconButton.Text
        isRound: true
        padding: Tokens.padding.small
        font: Tokens.font.icon.small
        activeFocusOnTab: !disabled
        Accessible.role: Accessible.Button
        Accessible.name: hint
        Accessible.onPressAction: if (!disabled) clicked()
        Keys.onSpacePressed: if (!disabled) clicked()
        Keys.onReturnPressed: if (!disabled) clicked()
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        QQC.ToolTip.visible: hovered && !disabled
        QQC.ToolTip.text: hint
        QQC.ToolTip.delay: 340
    }

    Column {
        Layout.fillWidth: true
        spacing: root.spacing
        move: Transition {
            enabled: Motion.transition === "slide"
            NumberAnimation { property: "y"; duration: Motion.ms(175); easing.type: Easing.OutCubic }
        }
        Repeater {
            model: ScriptModel { values: root.ordered }
            ConnectedRect {
                id: row
                required property int index
                required property var modelData
                readonly property string key: modelData.id
                readonly property bool chosen: root.selected.includes(key)
                readonly property bool available: Launch.StartTabs.available.some(t => t.id === key)
                width: parent.width
                implicitHeight: Math.max(50, body.implicitHeight + Tokens.padding.medium * 2)
                first: index === 0
                last: index === root.ordered.length - 1
                RowLayout {
                    id: body
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.small
                    MaterialIcon {
                        visible: row.width > 330
                        text: row.modelData.icon
                        color: row.chosen && row.available ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            font: Tokens.font.body.small
                            text: row.modelData.name
                            elide: Text.ElideRight
                        }
                        StyledText {
                            Layout.fillWidth: true
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            text: !row.available ? "Acción desactivada" : row.chosen ?
                                "Ctrl + " + (Launch.StartTabs.shown.findIndex(t => t.id === row.key) + 1) : "Oculta"
                            elide: Text.ElideRight
                        }
                    }
                    Step {
                        objectName: "tabUp-" + row.key
                        visible: row.chosen
                        disabled: !StartMenu.writable || row.index === 0
                        icon: "arrow_upward"
                        hint: "Subir " + row.modelData.name
                        onClicked: StartMenu.moveTab(row.key,-1)
                    }
                    Step {
                        objectName: "tabDown-" + row.key
                        visible: row.chosen
                        disabled: !StartMenu.writable || row.index === root.selected.length-1
                        icon: "arrow_downward"
                        hint: "Bajar " + row.modelData.name
                        onClicked: StartMenu.moveTab(row.key,1)
                    }
                    StyledSwitch {
                        objectName: "tabSwitch-" + row.key
                        Accessible.name: "Mostrar " + row.modelData.name
                        checked: row.chosen
                        activeFocusOnTab: enabled
                        disabled: !StartMenu.writable || (!row.available && !row.chosen)
                        onToggled: StartMenu.toggleTab(row.key)
                    }
                }
            }
        }
    }

    component Option: TextButton {
        type: TextButton.Tonal
        isRound: true
        activeFocusOnTab: !disabled
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: if (!disabled) clicked()
        Keys.onSpacePressed: if (!disabled) clicked()
        Keys.onReturnPressed: if (!disabled) clicked()
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
    }
    Flow {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        spacing: Tokens.spacing.small
        Option {
            objectName: "onlyApps"
            text: "Solo aplicaciones"
            disabled: !StartMenu.writable || !root.selected.length
            onClicked: StartMenu.setOption("tabs",[])
        }
        Option {
            objectName: "resetTabs"
            text: "Restablecer pestañas"
            type: TextButton.Text
            disabled: !StartMenu.writable || root.selected.join() === StartMenu.defaults.tabs.join()
            onClicked: StartMenu.setOption("tabs",StartMenu.defaults.tabs)
        }
    }
}

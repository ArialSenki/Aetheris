pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

ColumnLayout {
    id: root
    required property var outputs
    property string selected: "*"
    readonly property var current: EdgeSettings.profile({name:selected})
    readonly property bool inherited: !EdgeSettings.profiles[selected]
    readonly property bool individual: selected !== "*"
    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall / 2
    onOutputsChanged: if (individual && !outputs.some(o => o?.name === selected)) selected = "*"

    function change(key: string, value: var): void {
        EdgeSettings.set(selected,key,value);
    }

    SectionHeader { first: true; text: "Aplicar cambios a" }
    GridLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: Tokens.spacing.small
        columns: Math.max(1, Math.min(1 + root.outputs.length, Math.floor(root.width / 142)))
        columnSpacing: Tokens.spacing.small
        rowSpacing: Tokens.spacing.small
        uniformCellWidths: true

        Repeater {
            model: ["*", ...root.outputs.map(o => o.name)]
            StyledRect {
                id: card
                required property string modelData
                readonly property bool chosen: root.selected === modelData
                readonly property var options: EdgeSettings.profile({name:modelData})
                readonly property var output: root.outputs.find(o => o.name === modelData)
                Layout.fillWidth: true
                implicitHeight: 130
                radius: Tokens.rounding.large
                color: chosen ? Colours.tPalette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
                border.width: activeFocus || chosen ? 2 : 0
                border.color: Colours.palette.m3primary
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: title.text
                Accessible.checked: chosen
                Accessible.onPressAction: root.selected = modelData
                Keys.onSpacePressed: root.selected = modelData
                Keys.onReturnPressed: root.selected = modelData
                StateLayer { radius: card.radius; onClicked: root.selected = card.modelData }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 18
                    spacing: Tokens.spacing.small
                    StyledRect {
                        id: preview
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 78; height: 44; radius: 8
                        color: Colours.palette.m3surface
                        border.color: Colours.palette.m3outlineVariant
                        border.width: 1
                        StyledRect {
                            width: card.options.persistent ? Math.round(card.options.width / 4) : 5
                            height: parent.height - 8
                            y: 4; x: card.options.right ? parent.width - width - 4 : 4
                            radius: width / 2
                            color: Colours.palette.m3primary
                            opacity: card.options.opacity
                            Behavior on x { enabled: !Motion.reduced; Anim { type: Anim.FastSpatial } }
                            Behavior on width { enabled: !Motion.reduced; Anim { type: Anim.FastEffects } }
                        }
                        MaterialIcon {
                            anchors.centerIn: parent
                            text: card.modelData === "*" ? "devices" : card.modelData.startsWith("eDP") ? "laptop" : "desktop_windows"
                            color: Colours.palette.m3primary
                            font: Tokens.font.icon.small
                        }
                    }
                    StyledText {
                        id: title
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font: Tokens.font.label.large
                        color: card.chosen ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                        text: card.modelData === "*" ? "Todas" : card.modelData
                    }
                    StyledText {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        font: Tokens.font.label.small
                        color: card.chosen ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                        text: card.output ? card.output.width + " × " + card.output.height
                                + (EdgeSettings.profiles[card.modelData] ? " · Propio" : "") : "Valores generales"
                    }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.medium
        Layout.bottomMargin: Tokens.spacing.small
        font: Tokens.font.body.small
        wrapMode: Text.Wrap
        color: EdgeSettings.issue ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        text: EdgeSettings.issue || (root.individual ? "Los cambios de esta pantalla se mantienen al volver a conectarla."
                : "Cada pantalla conserva los ajustes que hayas personalizado por separado.")
    }

    component Option: ToggleRow {
        required property string option
        disabled: !EdgeSettings.writable
        checked: root.current[option]
        onToggled: root.change(option, checked)
    }
    Option {
        first: true; option: "right"
        text: "Barra a la derecha"
        subtext: "Las notificaciones y el volumen pasan al lado opuesto"
    }
    ToggleRow {
        text: "Ocultar automáticamente la barra"
        subtext: checked ? "La barra se superpone al escritorio sin redimensionar las ventanas al pasar el cursor."
                         : "La barra permanece visible salvo a pantalla completa."
        disabled: !EdgeSettings.writable
        checked: !root.current.persistent
        onToggled: {
            root.change("persistent", !checked);
            if (checked && !root.current.hover) root.change("hover", true);
        }
    }
    Option {
        visible: !root.current.persistent
        option: "hover"; text: "Mostrar al acercar el cursor"
        subtext: checked ? "También puedes arrastrar desde el borde" : "Arrastra desde el borde para mostrar la barra"
    }
    StepperRow {
        label: "Ancho interior en píxeles"
        enabled: EdgeSettings.writable
        from: 36; to: 60; stepSize: 2
        value: root.current.width
        onMoved: v => root.change("width", v)
    }
    StepperRow {
        label: "Opacidad del fondo (%)"
        subtext: "Marco, barra y menús de este borde"
        enabled: EdgeSettings.writable
        from: 65; to: 100; stepSize: 5
        value: Math.round(root.current.opacity * 100)
        onMoved: v => root.change("opacity", v / 100)
        last: true
    }
    SectionHeader { text: "Aplicaciones y bordes" }
    Option {
        first: true; option: "tasks"
        text: "Aplicaciones en la barra"
        subtext: "Clic para activar o minimizar · Clic derecho para organizar"
    }
    Option {
        visible: root.current.tasks
        option: "previews"; text: "Mostrar ventanas al pasar el cursor"
        subtext: "Incluye las ventanas minimizadas"
    }
    Option {
        option: "edges"; text: "Abrir paneles al acercar el cursor"
        subtext: "Respeta los gestos activados en cada panel"
    }
    Option {
        option: "guard"; text: "Evitar aperturas entre pantallas"
        subtext: "Espera un poco más al cruzar el borde compartido"
    }
    StepperRow {
        label: "Espera de apertura (ms)"
        enabled: EdgeSettings.writable
        value: root.current.delay
        from: 40; to: 400; stepSize: 20
        onMoved: v => root.change("delay", v)
        last: root.inherited
    }
    RowButton {
        visible: !root.inherited; last: true; icon: "restart_alt"
        disabled: !EdgeSettings.writable
        text: root.individual ? "Volver a los valores generales" : "Restablecer los valores generales"
        onClicked: EdgeSettings.reset(root.selected)
    }
}

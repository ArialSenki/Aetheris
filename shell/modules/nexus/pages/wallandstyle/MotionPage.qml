pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root
    title: "Animaciones"
    summary: "Movimiento y transiciones"
    isSubPage: true

    readonly property bool custom: Motion.profile === "custom"
    readonly property list<MenuItem> transitions: [
        MenuItem { text: "Deslizar"; value: "slide" },
        MenuItem { text: "Fundido"; value: "fade" },
        MenuItem { text: "Sin transición"; value: "none" }
    ]
    property bool second

    function preview(): void {
        demo.complete();
        if (Motion.transition === "none") {
            second = !second;
            return;
        }
        demo.restart();
    }

    component Profile: ConnectedRect {
        id: card
        required property string key
        required property string title
        required property string icon
        required property string subtitle
        readonly property bool chosen: Motion.profile === key
        function apply(): void {
            if (enabled && !chosen) {
                Motion.select(key);
                root.preview();
            }
        }

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        first: true
        last: true
        implicitHeight: body.implicitHeight + 2 * Tokens.padding.large
        color: chosen ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer
        border.width: activeFocus ? 3 : chosen ? 1 : 0
        border.color: Colours.palette.m3primary
        enabled: Motion.ready
        Accessible.role: Accessible.RadioButton
        Accessible.name: title
        Accessible.description: subtitle
        Accessible.checked: chosen
        Accessible.onPressAction: apply()
        activeFocusOnTab: true
        Keys.onReturnPressed: apply()
        Keys.onEnterPressed: apply()
        Keys.onSpacePressed: apply()
        StateLayer {
            manualHoverOverride: card.activeFocus
            onClicked: card.apply()
        }
        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.extraSmall
            RowLayout {
                Layout.fillWidth: true
                MaterialIcon {
                    text: card.icon
                    fontStyle: Tokens.font.icon.medium
                    color: card.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                }
                Item { Layout.fillWidth: true }
                MaterialIcon {
                    text: card.chosen ? "check_circle" : "radio_button_unchecked"
                    fill: card.chosen ? 1 : 0
                    fontStyle: Tokens.font.icon.small
                    color: card.chosen ? Colours.palette.m3primary : Colours.palette.m3outline
                }
            }
            StyledText {
                Layout.fillWidth: true
                text: card.title
                color: card.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                font: Tokens.font.title.medium
                wrapMode: Text.Wrap
            }
            StyledText {
                Layout.fillWidth: true
                text: card.subtitle
                color: card.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }
        }
    }

    ColumnLayout {
        width: root.cappedWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader { first: true; text: "Perfil" }
        GridLayout {
            Layout.fillWidth: true
            columns: root.cappedWidth >= 740 ? 4 : root.cappedWidth >= 350 ? 2 : 1
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small
            uniformCellWidths: true
            Profile { key: "natural"; title: "Natural"; icon: "auto_awesome"; subtitle: "Ritmo original" }
            Profile { key: "fluid"; title: "Fluida"; icon: "speed"; subtitle: "Más rápida y suave" }
            Profile { key: "instant"; title: "Instantánea"; icon: "bolt"; subtitle: "Sin transiciones" }
            Profile { key: "custom"; title: "Personalizada"; icon: "tune"; subtitle: "A tu medida" }
        }

        SectionHeader { text: "Vista previa" }
        ConnectedRect {
            Layout.fillWidth: true
            implicitHeight: example.implicitHeight + 2 * Tokens.padding.large
            first: true
            last: true
            clip: true
            RowLayout {
                id: example
                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.medium
                Item {
                    Layout.fillWidth: true
                    implicitHeight: sample.implicitHeight
                    clip: true
                    RowLayout {
                        id: sample
                        width: parent.width
                        spacing: Tokens.spacing.medium
                        StyledRect {
                            implicitWidth: Tokens.padding.extraLarge * 2
                            implicitHeight: implicitWidth
                            radius: Tokens.rounding.large
                            color: root.second ? Colours.palette.m3tertiaryContainer : Colours.palette.m3secondaryContainer
                            MaterialIcon {
                                anchors.centerIn: parent
                                text: root.second ? "palette" : "wallpaper"
                                fontStyle: Tokens.font.icon.medium
                                color: root.second ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSecondaryContainer
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            StyledText {
                                Layout.fillWidth: true
                                text: root.second ? "Colores" : "Fondo y estilo"
                                font: Tokens.font.title.medium
                                elide: Text.ElideRight
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: Motion.transition === "none" ? "Cambio directo" : (Motion.transition === "fade" ? "Fundido" : "Deslizar") + " · " + (Motion.duration(Tokens.anim.durations.expressiveFastEffects) + Motion.duration(Tokens.anim.durations.expressiveDefaultEffects)) + " ms"
                                font: Tokens.font.body.small
                                color: Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                IconTextButton {
                    text: "Probar"
                    icon: "replay"
                    type: IconTextButton.Tonal
                    isRound: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Probar la transición"
                    Accessible.onPressAction: root.preview()
                    activeFocusOnTab: true
                    border.width: activeFocus ? 2 : 0
                    border.color: Colours.palette.m3primary
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.preview(); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.preview(); }
                    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.preview(); }
                    onClicked: root.preview()
                }
            }
            SequentialAnimation {
                id: demo
                Anim { target: sample; property: "opacity"; to: 0; type: Anim.FastEffects }
                ScriptAction { script: root.second = !root.second }
                ParallelAnimation {
                    Anim { target: sample; property: "opacity"; to: 1; type: Anim.DefaultEffects }
                    Anim { target: sample; property: "x"; from: Motion.distance(root.Tokens.padding.extraExtraLarge); to: 0; type: Anim.DefaultEffects }
                }
            }
        }

        SectionHeader { visible: root.custom; text: "Personalización" }
        StepperRow {
            first: true
            visible: root.custom
            label: "Duración (%)"
            subtext: "Menos es más rápido"
            from: 50
            to: 150
            stepSize: 5
            value: Math.round(Motion.scale * 100)
            onMoved: v => Motion.setScale(v / 100)
        }
        SelectRow {
            visible: root.custom
            label: "Cambio de página"
            menuItems: root.transitions
            active: menuItems.find(i => i.value === Motion.customTransition) ?? null
            onSelected: item => {
                Motion.customTransition = item.value;
                Motion.save();
                root.preview();
            }
        }
        StepperRow {
            visible: root.custom && Motion.customTransition === "slide"
            label: "Desplazamiento (%)"
            subtext: "0 % para fundir"
            from: 0
            to: 100
            stepSize: 5
            value: Math.round(Motion.customTravel * 100)
            onMoved: v => {
                Motion.customTravel = v / 100;
                Motion.save();
            }
        }
        ToggleRow {
            last: true
            visible: root.custom
            text: "Rebote suave"
            subtext: Motion.reduced ? "Disponible al deslizar con movimiento" : "Al abrir paneles y pulsar controles"
            disabled: Motion.reduced
            checked: Motion.customSpring
            onToggled: {
                Motion.customSpring = checked;
                Motion.save();
            }
        }

        SectionHeader { text: "Rendimiento" }
        ToggleRow {
            first: true
            last: true
            text: "Reducir efectos en modo juego"
            subtext: Motion.gameReduced ? "Activo · Vuelve a tu perfil al salir" : "Animaciones breves y sin movimiento"
            disabled: !Motion.ready
            checked: Motion.reduceInGames
            onToggled: {
                Motion.reduceInGames = checked;
                Motion.save();
            }
        }
        StyledText {
            visible: !!Motion.error
            Layout.fillWidth: true
            Layout.margins: Tokens.padding.small
            text: Motion.error
            color: Colours.palette.m3error
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
        }
        RowButton {
            Layout.topMargin: Tokens.spacing.medium
            first: true
            last: true
            icon: "restart_alt"
            text: "Restablecer animaciones"
            subtext: "Recupera el perfil Natural y sus valores iniciales"
            disabled: !Motion.ready
            onClicked: Motion.reset()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.widgets
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Wallpaper & style")
    summary: "Fondo, colores, texto y animaciones"
    readonly property string paletteKey: Colours.scheme + "/" + Colours.flavour
    property bool singleMode
    onPaletteKeyChanged: modeDelay.restart()
    property Timer modeDelay: Timer {
        interval: 80
        onTriggered: {
            if (root.modeList.running)
                restart();
            else
                root.modeList.running = true;
        }
    }
    property Process modeList: Process {
        command: ["aetheris", "scheme", "list", "-m"]
        stdout: StdioCollector {
            onStreamFinished: root.singleMode = ["dark", "light"].includes(text.trim())
        }
    }
    readonly property list<MenuItem> clockPositions: [
        MenuItem { text: "Arriba a la izquierda"; value: "top-left" },
        MenuItem { text: "Arriba en el centro"; value: "top-center" },
        MenuItem { text: "Arriba a la derecha"; value: "top-right" },
        MenuItem { text: "Centro izquierda"; value: "middle-left" },
        MenuItem { text: "Centro"; value: "middle-center" },
        MenuItem { text: "Centro derecha"; value: "middle-right" },
        MenuItem { text: "Abajo a la izquierda"; value: "bottom-left" },
        MenuItem { text: "Abajo en el centro"; value: "bottom-center" },
        MenuItem { text: "Abajo a la derecha"; value: "bottom-right" }
    ]

    component StyleButton: IconTextButton {
        font: root.cappedWidth < 520 ? Tokens.font.body.medium : Tokens.font.body.large
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: if (visible && !disabled) clicked()
        activeFocusOnTab: !disabled
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onEnterPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        isRound: true
        shapeMorph: true
        type: IconTextButton.Tonal
        horizontalPadding: root.cappedWidth < 520 ? Tokens.padding.medium : Tokens.padding.extraLarge
        verticalPadding: Tokens.padding.medium
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ClipRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            readonly property real aspect: root.nState.screen?.height ? root.nState.screen.width / root.nState.screen.height : 16 / 9
            implicitWidth: Math.round(implicitHeight * aspect)
            implicitHeight: Math.min(Math.max(180, Math.round(root.flickable.height * 0.46)), root.cappedWidth / aspect)

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Wallpaper disabled")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            WallpaperImpl {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            StyleButton {
                icon: "wallpaper"
                text: Tr.tr("Wallpapers")
                disabled: !Config.background.wallpaperEnabled
                onClicked: root.nState.openSubPage(1) // Wallpaper page
            }

            StyleButton {
                icon: "palette"
                text: Tr.tr("Colours")
                onClicked: root.nState.openSubPage(3) // Colours page
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall / 2

            ToggleRow {
                first: true
                text: Tr.tr("Display wallpaper")
                checked: Config.background.wallpaperEnabled
                onToggled: GlobalConfig.background.wallpaperEnabled = checked
            }
            ToggleRow {
                text: Tr.tr("Transparency")
                subtext: checked ? "Opacidad del fondo · " + Math.round(Colours.transparency.base * 100) + " %  ·  Tarjetas · " + Math.round(Colours.transparency.layers * 100) + " %" : "Personaliza la opacidad en Colores"
                checked: Colours.transparency.enabled
                onToggled: GlobalConfig.appearance.transparency.enabled = checked
            }
            ToggleRow {
                last: true
                text: Tr.tr("Dark theme")
                subtext: root.singleMode ? "Para cambiar de modo, elige otra paleta en Colores" : ""
                disabled: root.singleMode || root.modeList.running
                checked: Colours.currentLight === false
                onToggled: Colours.setMode(checked ? "dark" : "light")
            }

            SectionHeader { text: "Escritorio" }
            NavRow {
                first: true
                icon: "widgets"
                text: "Escritorio por pantalla"
                subtext: "Fondos, tarjetas y accesos directos"
                onClicked: root.nState.openSubPage(5)
            }
            NavRow {
                last: true
                icon: "lock"
                text: "Pantalla de bloqueo"
                subtext: "Reloj, información visible y privacidad"
                onClicked: root.nState.openSubPage(6)
            }
            SectionHeader { text: "Reloj del escritorio" }
            ToggleRow {
                first: true
                last: !checked
                text: "Reloj predeterminado"
                subtext: "Para las pantallas sin un ajuste de reloj propio"
                checked: Config.background.desktopClock.enabled
                onToggled: GlobalConfig.background.desktopClock.enabled = checked
            }
            SelectRow {
                visible: Config.background.desktopClock.enabled
                label: "Posición del reloj"
                menuItems: root.clockPositions
                active: menuItems.find(i => i.value === Config.background.desktopClock.position) ?? null
                onSelected: item => GlobalConfig.background.desktopClock.position = item.value
            }
            ToggleRow {
                visible: Config.background.desktopClock.enabled
                last: true
                text: "Fondo del reloj"
                subtext: "Mejora el contraste sobre imágenes con muchos detalles"
                checked: Config.background.desktopClock.background.enabled
                onToggled: GlobalConfig.background.desktopClock.background.enabled = checked
            }

            SectionHeader { text: "Interfaz de Aetheris" }
            NavRow {
                first: true
                icon: "animation"
                text: "Animaciones"
                subtext: Motion.label + (Motion.gameReduced ? " · Efectos reducidos en modo juego" : " · Duración, movimiento y transiciones")
                onClicked: root.nState.openSubPage(4)
            }
            StepperRow {
                last: true
                label: "Tamaño del texto (%)"
                subtext: "Escala predeterminada del 100 %"
                from: 85
                to: 125
                stepSize: 5
                value: Math.round(Config.appearance.font.scale * 100)
                onMoved: v => GlobalConfig.appearance.font.scale = v / 100
            }
        }
    }
}

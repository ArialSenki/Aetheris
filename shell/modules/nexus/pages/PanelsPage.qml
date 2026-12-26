pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.services
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Panels")

    summary: "Elige un panel para ajustar su aspecto y comportamiento"

    component PanelCard: ConnectedRect {
        id: card

        required property int destination
        required property string icon
        required property string text
        required property string detail
        property bool showing: true
        property string status: showing ? Tr.trCtx("Enabled", "panel status") : Tr.trCtx("Disabled", "panel status")

        first: true
        last: true
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        implicitHeight: body.implicitHeight + body.anchors.margins * 2
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.description: status + ". " + detail
        Accessible.onPressAction: open()
        activeFocusOnTab: true
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) open(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) open(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) open(); }
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary

        function open(): void {
            if (enabled && visible)
                root.nState.openSubPage(destination);
        }

        StateLayer {
            id: layer
            manualHoverOverride: card.activeFocus
            onClicked: card.open()
        }
        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: root.height > 700 ? Tokens.padding.extraLarge : Tokens.padding.large
            spacing: Tokens.spacing.extraSmall

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Tokens.spacing.small
                spacing: Tokens.spacing.medium
                StyledRect {
                    implicitHeight: Tokens.padding.largeIncreased * 2
                    implicitWidth: implicitHeight
                    radius: layer.pressed ? Tokens.rounding.medium : height / 2
                    color: card.showing ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHighest
                    Behavior on radius { Anim { type: Anim.DefaultEffects } }
                    MaterialIcon {
                        anchors.centerIn: parent
                        text: card.icon
                        color: card.showing ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                        fill: card.showing ? 1 : 0
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    text: card.status
                    color: card.showing ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                    font: Tokens.font.label.medium
                }
                MaterialIcon {
                    text: "chevron_right"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.medium
                }
            }
            StyledText {
                Layout.fillWidth: true
                text: card.text
                font: Tokens.font.title.medium
                wrapMode: Text.Wrap
            }
            StyledText {
                Layout.fillWidth: true
                text: card.detail
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }
        }
    }

    GridLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        columns: root.cappedWidth >= 660 ? 2 : 1
        uniformCellWidths: true
        rowSpacing: Tokens.spacing.medium
        columnSpacing: Tokens.spacing.medium

        PanelCard {
            icon: "dock_to_left"
            text: "Barra de tareas y bordes"
            status: Object.keys(EdgeSettings.profiles).length > 0 ? "Personalizada" : "Por pantalla"
            detail: "Aplicaciones, posición, aspecto y gestos por pantalla"
            destination: 2
        }

        PanelCard {
            icon: "dashboard"
            text: Tr.tr("Dashboard")
            showing: Config.dashboard.enabled
            detail: "Reloj, pestañas y gestos de apertura"
            destination: 1
        }

        PanelCard {
            icon: "apps"
            text: "Menú Inicio"
            showing: Config.launcher.enabled
            detail: "Acciones de búsqueda y aplicaciones"
            destination: 3
        }

        PanelCard {
            icon: "dock_to_right"
            text: Tr.tr("Sidebar")
            showing: Config.sidebar.enabled
            detail: "Apertura con el puntero o al arrastrar"
            destination: 4
        }

        PanelCard {
            icon: "construction"
            text: Tr.tr("Utilities")
            showing: Config.utilities.enabled
            detail: "Tarjetas y opciones de reposo"
            destination: 5
        }

        PanelCard {
            icon: "tune"
            text: Tr.tr("OSD")
            showing: Config.osd.enabled
            detail: "Indicadores de volumen y brillo"
            destination: 6
        }
    }
}

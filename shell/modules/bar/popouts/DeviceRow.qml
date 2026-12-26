pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property string title
    required property string detail
    required property string icon
    required property bool connected
    property bool loading
    property bool disabled
    property bool canForget
    property bool pairingAction
    property bool warning
    property bool saved
    signal action
    signal forget

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight + Tokens.padding.small * 2
    radius: connected ? Tokens.rounding.large : Tokens.rounding.medium
    color: connected ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
    scale: 1 - Motion.distance(0.04)
    opacity: 0

    Component.onCompleted: {
        scale = 1;
        opacity = 1;
    }

    Behavior on radius { Anim { type: Anim.FastSpatial } }
    Behavior on scale { Anim { type: Anim.FastSpatial } }
    Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.DefaultEffects } }

    RowLayout {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.small
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.spacing.small

        MaterialIcon {
            Layout.rightMargin: Tokens.spacing.extraSmall
            text: root.icon
            color: root.connected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            fill: root.connected ? 1 : 0
            Behavior on fill { Anim { type: Anim.DefaultEffects } }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall
                StyledText {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: root.title
                    color: root.connected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                    font: Tokens.font.label.large
                    elide: Text.ElideRight
                }
                MaterialIcon {
                    visible: root.saved
                    text: "bookmark"
                    fontStyle: Tokens.font.icon.small
                    color: Colours.palette.m3primary
                    fill: 1
                    Accessible.name: "Red guardada"
                }
            }
            StyledText {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.detail
                color: root.warning ? Colours.palette.m3error : root.connected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        Item {
            implicitWidth: connectButton.implicitWidth
            implicitHeight: connectButton.implicitHeight
            IconButton {
                id: connectButton
                icon: root.connected ? "link_off" : root.pairingAction ? "add_link" : "link"
                isRound: true
                type: root.connected ? IconButton.Filled : IconButton.Tonal
                disabled: root.loading || root.disabled
                opacity: root.loading ? 0 : 1
                Accessible.role: Accessible.Button
                QQC.ToolTip.visible: hovered && !disabled
                QQC.ToolTip.delay: 450
                QQC.ToolTip.text: root.connected ? "Desconectar" : root.pairingAction ? "Vincular" : "Conectar"
                Accessible.name: QQC.ToolTip.text + " " + root.title
                Accessible.description: (root.saved ? "Guardada · " : "") + root.detail
                Accessible.onPressAction: if (!disabled) clicked()
                onClicked: root.action()
                Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.DefaultEffects } }
            }
            CircularIndicator {
                anchors.fill: parent
                running: root.loading
                visible: running
            }
        }

        IconButton {
            visible: root.canForget
            icon: "delete_outline"
            type: IconButton.Text
            isRound: true
            disabled: root.loading || root.disabled
            Accessible.role: Accessible.Button
            QQC.ToolTip.visible: hovered && visible && !disabled
            QQC.ToolTip.delay: 450
            QQC.ToolTip.text: "Olvidar dispositivo"
            Accessible.name: "Olvidar " + root.title
            Accessible.onPressAction: if (visible && !disabled) clicked()
            onClicked: root.forget()
        }
    }
}

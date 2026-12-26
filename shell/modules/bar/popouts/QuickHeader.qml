pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

RowLayout {
    id: root

    required property string title
    required property string icon
    property string description
    property string settingsLabel
    signal settingsRequested

    Layout.fillWidth: true
    Layout.bottomMargin: Tokens.spacing.small
    spacing: Tokens.spacing.medium

    StyledRect {
        implicitWidth: implicitHeight
        implicitHeight: Math.max(40, symbol.implicitHeight + Tokens.padding.medium * 2)
        radius: Tokens.rounding.large
        color: Colours.palette.m3primaryContainer

        MaterialIcon {
            id: symbol

            anchors.centerIn: parent
            text: root.icon
            color: Colours.palette.m3onPrimaryContainer
            fontStyle: Tokens.font.icon.medium
            fill: 1
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            text: root.title
            font: Tokens.font.title.medium
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            visible: !!text
            text: root.description
            textFormat: Text.PlainText
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            elide: Text.ElideRight
        }
    }

    IconButton {
        visible: !!root.settingsLabel
        icon: "settings"
        isRound: true
        type: IconButton.Tonal
        QQC.ToolTip.visible: hovered && visible
        QQC.ToolTip.delay: 450
        QQC.ToolTip.text: root.settingsLabel
        Accessible.name: root.settingsLabel
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (visible && enabled) clicked()
        onClicked: root.settingsRequested()
    }
}

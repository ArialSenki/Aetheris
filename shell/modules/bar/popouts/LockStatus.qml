pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

ColumnLayout {
    width: Tokens.sizes.bar.kbLayoutWidth
    spacing: Tokens.spacing.small

    QuickHeader {
        title: "Teclado"
        icon: "keyboard"
    }

    KeyState {
        label: "Bloq Mayús"
        icon: "keyboard_capslock"
        locked: Hypr.capsLock
    }
    KeyState {
        label: "Bloq Num"
        icon: "pin"
        locked: Hypr.numLock
    }

    component KeyState: StyledRect {
        id: key
        required property string label
        required property string icon
        required property bool locked

        Layout.fillWidth: true
        implicitHeight: row.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: locked ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer

        RowLayout {
            id: row
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small
            MaterialIcon {
                text: key.icon
                color: status.color
            }
            StyledText {
                Layout.fillWidth: true
                text: key.label
                font: Tokens.font.label.large
                elide: Text.ElideRight
            }
            StyledText {
                id: status
                text: key.locked ? "Activado" : "Desactivado"
                color: key.locked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
    }
}

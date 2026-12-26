pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property string label
    required property string icon
    required property bool checked
    property bool disabled
    property string supportingText
    signal toggled(checked: bool)

    function toggle(): void {
        if (!disabled)
            toggled(!checked);
    }

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight + Tokens.padding.small * 2
    radius: action.pressed ? Tokens.rounding.medium : Tokens.rounding.large
    color: checked ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
    opacity: disabled ? 0.55 : 1
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: checked
    Accessible.onPressAction: toggle()

    Behavior on radius {
        Anim { type: Anim.FastSpatial }
    }
    Behavior on opacity {
        Anim { type: Anim.DefaultEffects }
    }

    StateLayer {
        id: action
        disabled: root.disabled
        onClicked: root.toggle()
    }

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.small
        spacing: Tokens.spacing.medium

        MaterialIcon {
            text: root.icon
            color: root.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            fill: root.checked ? 1 : 0
            Behavior on fill {
                Anim { type: Anim.DefaultEffects }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.label
                color: root.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                font: Tokens.font.label.large
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                visible: !!text
                text: root.supportingText
                textFormat: Text.PlainText
                color: root.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        StyledSwitch {
            disabled: root.disabled
            checked: root.checked
            onToggled: root.toggled(checked)
        }
    }
}

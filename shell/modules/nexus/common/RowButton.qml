pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

ConnectedRect {
    id: root

    property alias icon: iconLabel.text
    property alias text: label.text
    property alias subtext: subLabel.text
    property bool prominentIcon: false
    property string trailingIcon
    property alias disabled: stateLayer.disabled

    readonly property alias iconLabel: iconLabel
    readonly property alias label: label
    readonly property alias subLabel: subLabel

    signal clicked(event: MouseEvent)

    function activate(): void {
        if (enabled && visible && !disabled) {
            stateLayer.press(width / 2, height / 2);
            clicked(null);
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: subtext
    Accessible.onPressAction: activate()
    activeFocusOnTab: !disabled
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activate(); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) activate(); }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) activate(); }
    border.width: activeFocus && !disabled ? 2 : 0
    border.color: Colours.palette.m3primary

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight + Tokens.padding.medium * 2

    StateLayer {
        id: stateLayer

        manualHoverOverride: root.activeFocus
        onClicked: e => root.clicked(e)
    }

    RowLayout {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Tokens.padding.largeIncreased

        spacing: Tokens.spacing.medium
        opacity: root.disabled ? 0.5 : 1

        Behavior on opacity {
            Anim {}
        }

        StyledRect {
            visible: !!root.icon
            implicitWidth: root.prominentIcon ? Tokens.padding.largeIncreased * 2 : iconLabel.implicitWidth
            implicitHeight: root.prominentIcon ? implicitWidth : iconLabel.implicitHeight
            color: root.prominentIcon ? Colours.palette.m3secondaryContainer : "transparent"
            radius: stateLayer.pressed ? Tokens.rounding.medium : height / 2
            Behavior on radius { Anim { type: Anim.DefaultEffects } }
            MaterialIcon {
                id: iconLabel
                anchors.centerIn: parent
                color: root.prominentIcon ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
                fill: 1
            }
        }

        Column {
            id: column

            Layout.fillWidth: true
            spacing: 0

            StyledText {
                id: label

                anchors.left: parent.left
                anchors.right: parent.right

                font: root.prominentIcon ? Tokens.font.body.medium : Tokens.font.body.small
                elide: Text.ElideRight
            }

            StyledText {
                id: subLabel

                anchors.left: parent.left
                anchors.right: parent.right

                visible: text
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.small
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        Loader {
            asynchronous: true
            active: root.trailingIcon
            visible: active

            sourceComponent: MaterialIcon {
                text: root.trailingIcon
                transform: Translate {
                    x: root.trailingIcon === "chevron_right" && stateLayer.containsMouse ? root.Tokens.spacing.extraSmall : 0
                    Behavior on x { Anim { type: Anim.DefaultEffects } }
                }
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
            }
        }
    }
}

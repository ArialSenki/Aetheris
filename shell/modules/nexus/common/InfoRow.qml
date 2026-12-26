pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

ConnectedRect {
    id: root

    property alias label: label.text
    property string subtext
    property alias value: value.text
    property string icon
    property bool keycap
    property color iconColour: Colours.palette.m3onSurfaceVariant
    property Component leadingComponent: icon ? iconComp : null

    Accessible.role: Accessible.StaticText
    Accessible.name: [label.text, root.subtext, value.text].filter(Boolean).join(", ")
    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight + rowLayout.anchors.margins * 2

    Component {
        id: iconComp

        MaterialIcon {
            text: root.icon
            color: root.iconColour
            fontStyle: Tokens.font.icon.small
        }
    }

    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        spacing: Tokens.spacing.medium

        Loader {
            visible: root.leadingComponent
            active: root.leadingComponent
            sourceComponent: root.leadingComponent
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                id: label

                Layout.fillWidth: true
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.subtext
                text: root.subtext
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }

        StyledText {
            id: value

            Layout.maximumWidth: root.width / 2
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
            maximumLineCount: 3
            color: root.keycap ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            font: root.keycap ? Tokens.font.label.medium : Tokens.font.body.small
            elide: Text.ElideRight
            leftPadding: root.keycap ? Tokens.padding.small : 0
            rightPadding: leftPadding
            topPadding: root.keycap ? Tokens.padding.extraSmall : 0
            bottomPadding: topPadding
            StyledRect {
                visible: root.keycap
                anchors.fill: parent
                z: -1
                color: Colours.palette.m3secondaryContainer
                radius: Tokens.rounding.small
            }
        }
    }
}

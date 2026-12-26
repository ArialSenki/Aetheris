pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

Item {
    id: root

    required property real centerScale
    readonly property bool twelve: LockStyle.clockFormat === "12" || (LockStyle.clockFormat === "system" && Units.twelveHourClock)
    readonly property string hour: String(twelve ? Time.hours % 12 || 12 : Time.hours).padStart(2, "0")
    readonly property int size: Math.max(36, Math.round(162 * centerScale))
    implicitHeight: Math.ceil(root.size * 1.03)
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Tokens.spacing.extraSmall
        scale: Math.min(1, Math.max(1, root.width - 8) / Math.max(1, implicitWidth))

        Digit {
            text: root.hour
            color: Colours.palette.m3primary
        }

        Item {
            width: Math.round(root.size * 0.19)
            height: root.implicitHeight
            Column {
                anchors.centerIn: parent
                spacing: root.size * 0.155
                Repeater {
                    model: 2
                    StyledRect {
                        width: Math.round(root.size * 0.082)
                        height: width
                        radius: width / 2
                        color: Colours.palette.m3tertiary
                    }
                }
            }
        }

        Digit {
            text: Time.minuteStr
            color: Colours.palette.m3secondary
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.twelve || LockStyle.showSeconds
            spacing: Tokens.spacing.extraSmall
            StyledText {
                visible: LockStyle.showSeconds
                width: Math.round(root.size * 0.68)
                horizontalAlignment: Text.AlignHCenter
                text: visible ? Time.format("ss") : ""
                font: Tokens.font.clock.size(root.size * 0.26).weight(Font.DemiBold).build()
                color: Colours.palette.m3secondary
            }
            StyledRect {
                visible: root.twelve
                anchors.horizontalCenter: parent.horizontalCenter
                radius: height / 2
                color: Colours.tPalette.m3secondaryContainer
                implicitWidth: suffix.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: suffix.implicitHeight + Tokens.padding.extraSmall * 2
                StyledText {
                    id: suffix
                    anchors.centerIn: parent
                    text: root.twelve ? Time.format("AP") : ""
                    font: Tokens.font.label.large
                    color: Colours.palette.m3onSecondaryContainer
                }
            }
        }
    }

    component Digit: StyledText {
        height: root.implicitHeight
        verticalAlignment: Text.AlignVCenter
        animate: true
        font: Tokens.font.clock.size(root.size * 0.7).weight(Font.DemiBold).build()
    }
}

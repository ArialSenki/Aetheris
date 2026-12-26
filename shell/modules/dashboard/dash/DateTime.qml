pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

Item {
    id: root

    signal openToday()
    readonly property bool compact: Config.dashboard.showClockSeconds && Units.twelveHourClock

    anchors.top: parent.top
    anchors.bottom: parent.bottom
    implicitWidth: Tokens.sizes.dashboard.dateTimeWidth

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        StyledText {
            visible: !root.compact
            Layout.bottomMargin: Tokens.spacing.medium
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.width - Tokens.padding.small * 2
            text: Time.format("ddd d")
            elide: Text.ElideRight
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.title.builders.small.capitalisation(Font.Capitalize).build()
        }

        StyledText {
            Layout.bottomMargin: -(font.pointSize * 0.4)
            Layout.alignment: Qt.AlignHCenter
            text: Time.hourStr
            color: Colours.palette.m3secondary
            font: Tokens.font.clock.size(28).weight(Font.DemiBold).build()
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: "•••"
            color: Colours.palette.m3primary
            font: Tokens.font.clock.size(28 * 0.9).build()
        }

        StyledText {
            Layout.topMargin: -(font.pointSize * 0.4)
            Layout.alignment: Qt.AlignHCenter
            text: Time.minuteStr
            color: Colours.palette.m3secondary
            font: Tokens.font.clock.size(28).weight(Font.DemiBold).build()
        }

        Loader {
            Layout.topMargin: -(((item as StyledText)?.font.pointSize ?? 0) * 0.4)
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: Config.dashboard.showClockSeconds
            visible: active

            sourceComponent: StyledText {
                text: "•••"
                color: Colours.palette.m3primary
                font: Tokens.font.clock.size(28 * 0.9).build()
            }
        }
        Loader {
            Layout.topMargin: -(((item as StyledText)?.font.pointSize ?? 0) * 0.4)
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: Config.dashboard.showClockSeconds
            visible: active

            sourceComponent: StyledText {
                text: Time.format("ss")
                color: Colours.palette.m3secondary
                font: Tokens.font.clock.size(28).weight(Font.DemiBold).build()
            }
        }

        Loader {
            asynchronous: true
            Layout.alignment: Qt.AlignHCenter

            active: Units.twelveHourClock
            visible: active

            sourceComponent: StyledText {
                text: Time.amPmStr
                color: Colours.palette.m3primary
                font: Tokens.font.clock.size(18).weight(Font.DemiBold).build()
            }
        }
    }

    StateLayer {
        id: open
        color: Colours.palette.m3primary
        radius: Tokens.rounding.large
        activeFocusOnTab: true
        manualHoverOverride: activeFocus
        Accessible.role: Accessible.Button
        Accessible.name: "Abrir agenda de hoy · " + Time.format("hh:mm")
        Accessible.onPressAction: if (enabled) root.openToday()
        Keys.onReturnPressed: root.openToday()
        Keys.onSpacePressed: root.openToday()
        QQC.ToolTip.visible: containsMouse
        QQC.ToolTip.delay: 450
        QQC.ToolTip.text: "Abrir agenda de hoy"
        onClicked: root.openToday()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root
    required property bool maximized
    required property bool fixedRow
    property bool compact: true
    property bool flushRight: true
    signal action(string operation)
    readonly property bool expanded: fixedRow || revealing
    property bool revealing: false
    readonly property alias hitArea: band

    onFixedRowChanged: revealing = false

    Timer {
        interval: 115
        running: !root.fixedRow && !root.revealing && hover.hovered
        onTriggered: root.revealing = true
    }
    Timer {
        interval: 155
        running: root.revealing && !hover.hovered
        onTriggered: root.revealing = false
    }

    Item {
        id: band
        anchors.top: parent.top
        width: parent.width
        height: root.expanded ? parent.height : 6
        HoverHandler { id: hover }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 42
            height: 2
            y: 3
            color: Qt.alpha(Colours.palette.m3primary,.8)
            radius: 1
            visible: !root.expanded
        }

        // A real menu row provides its own background. For titleless
        // clients the reveal grows out of the rounded window corner.
        Item {
            width: parent.width
            height: root.height
            opacity: root.expanded ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Motion.ms(85) } }
            Rectangle {
                anchors.fill: parent
                visible: !root.fixedRow
                topRightRadius: 15
                bottomLeftRadius: 15
                color: Colours.palette.m3surfaceContainerHigh
            }
            Row {
                anchors.fill: parent
                ControlKey { operation: "min"; glyph: "remove"; label: "Minimizar" }
                ControlKey {
                    operation: "max"
                    glyph: root.maximized ? "filter_none" : "crop_square"
                    label: root.maximized ? "Restaurar" : "Maximizar"
                }
                ControlKey { operation: "close"; glyph: "close"; label: "Cerrar" }
            }
        }
    }

    component ControlKey: MouseArea {
        id: key
        required property string operation
        required property string glyph
        required property string label
        readonly property bool danger: operation === "close"
        readonly property color accent: danger ? Colours.palette.m3error : Colours.palette.m3primary
        width: root.width/3
        height: root.height
        enabled: root.expanded
        hoverEnabled: true
        cursorShape: root.compact ? Qt.ArrowCursor : Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) root.action(operation)
        onClicked: root.action(operation)
        // The highlight ends exactly at the outer edge. Only the outside
        // corner follows the compositor radius. Leave the dividers square.
        Rectangle {
            anchors.fill: parent
            visible: root.compact
            topRightRadius: key.danger && root.flushRight ? Math.min(15, height) : 0
            bottomLeftRadius: !root.fixedRow && key.operation === "min" ? 15 : 0
            color: Colours.light
                ? Qt.alpha(key.danger ? Colours.palette.m3error : Colours.palette.m3onSurface, key.pressed ? .19 : .10)
                : key.danger ? (key.pressed ? "#492027" : "#2d181c") : (key.pressed ? "#404044" : "#2f2f31")
            opacity: key.containsMouse ? 1 : 0
            // The desktop titlebar switches on the next frame. In
            // particular, do not crossfade two adjacent hover rectangles.
            Rectangle {
                visible: root.fixedRow && root.flushRight
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Qt.alpha(Colours.light ? "black" : "white",.07)
            }
        }
        Rectangle {
            anchors.centerIn: parent
            visible: !root.compact
            width: Math.min(26, key.height - 2)
            height: width
            radius: width/2
            color: Qt.alpha(key.accent, key.pressed ? .31 : .16)
            opacity: key.containsMouse ? 1 : 0
            scale: key.pressed ? .9 : key.containsMouse ? 1 : .8
            Behavior on scale { NumberAnimation { duration: Motion.ms(95); easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Motion.ms(85) } }
        }
        MaterialIcon {
            visible: !root.compact
            anchors.centerIn: parent
            text: key.glyph
            fontStyle: Tokens.font.icon.size(key.operation === "max" ? 11 : 14).build()
            grade: key.containsMouse ? 80 : 15
            color: key.containsMouse ? key.accent : Colours.palette.m3onSurface
            scale: key.pressed ? .9 : 1
            Behavior on scale { NumberAnimation { duration: Motion.ms(80) } }
        }

        Item {
            id: symbol
            visible: root.compact
            anchors.centerIn: parent
            width: 8
            height: 8
            readonly property color ink: Colours.light ? Colours.palette.m3onSurface : "#f4f4f6"
            scale: key.pressed ? .9 : 1
            Behavior on scale { NumberAnimation { duration: Motion.ms(80) } }
            Rectangle {
                visible: key.operation === "min"
                width: 8
                height: 1
                y: 7
                color: symbol.ink
                Rectangle {
                    y: -1
                    width: parent.width
                    height: 1
                    color: Qt.alpha(symbol.ink,.52)
                }
            }
            Rectangle {
                visible: key.operation === "max" && !root.maximized
                anchors.fill: parent
                border.width: 1
                border.color: symbol.ink
                color: "transparent"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    border.width: 1
                    border.color: Qt.alpha(symbol.ink,.52)
                    color: "transparent"
                }
            }
            Item {
                visible: key.operation === "max" && root.maximized
                anchors.fill: parent
                Rectangle { width: 6; height: 1; x: 2; color: symbol.ink }
                Rectangle { width: 1; height: 6; x: 7; color: symbol.ink }
                Rectangle { width: 6; height: 6; y: 2; color: "transparent"; border.color: symbol.ink }
            }
            Repeater {
                model: key.danger ? 2 : 0
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: 10
                    height: 1.72
                    color: symbol.ink
                    rotation: index === 0 ? 45 : -45
                    antialiasing: true
                }
            }
        }
    }
}

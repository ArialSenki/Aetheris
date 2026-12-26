pragma ComponentBehavior: Bound
import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Rectangle {
    id: root
    required property var cells
    required property int selected
    radius: Tokens.rounding.large
    color: Colours.palette.m3surfaceContainerHigh
    border.width: 1
    border.color: Colours.palette.m3outlineVariant
    NumberAnimation on opacity { from: 0; to: 1; duration: Motion.ms(96) }
    StyledText {
        x:16; y: (34-height)/2
        width: parent.width-32
        text: root.selected ? "Suelta para colocar" : "Distribuciones"
        elide: Text.ElideRight
        color: root.selected ? Colours.palette.m3primary : Colours.palette.m3onSurface
        font: Tokens.font.title.small
    }
    Repeater {
        model: root.cells
        delegate: Rectangle {
            required property rect modelData
            required property int index
            readonly property bool chosen: root.selected === index+1
            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            radius: Math.min(5,height/4)
            color: chosen ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest
            border.width: 1
            border.color: chosen ? Colours.palette.m3primary : Colours.palette.m3outline
            Behavior on color { ColorAnimation { duration: Motion.ms(80) } }
        }
    }
}

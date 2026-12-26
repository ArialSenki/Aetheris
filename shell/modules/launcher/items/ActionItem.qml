import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var modelData
    required property var list

    readonly property bool confirming: !!modelData?.confirming
    readonly property string hint: confirming ? "Vuelve a seleccionar para confirmar" : modelData?.desc ?? ""
    Accessible.role: Accessible.Button
    Accessible.name: modelData?.name ?? ""
    Accessible.description: [hint, modelData?.shortcut ?? ""].join(" ")
    Accessible.onPressAction: modelData?.onClicked(list)

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: root.modelData?.onClicked(root.list)
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        MaterialIcon {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            text: root.modelData?.icon ?? ""
            color: root.modelData?.dangerous ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
        }

        StyledText {
            id: shortcut
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: !!text && parent.width > 330
            text: root.modelData?.selected ? "Activo" : root.modelData?.shortcut ?? ""
            font: Tokens.font.label.medium
            color: Colours.palette.m3primary
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.verticalCenter: icon.verticalCenter

            anchors.right: shortcut.visible ? shortcut.left : parent.right
            anchors.rightMargin: shortcut.visible ? Tokens.spacing.medium : 0
            implicitHeight: name.implicitHeight + desc.implicitHeight

            StyledText {
                id: name

                text: root.modelData?.name ?? ""
                width: parent.width
                elide: Text.ElideRight
                font: Tokens.font.body.medium
            }

            StyledText {
                id: desc

                text: root.hint
                font: Tokens.font.body.small
                color: root.confirming ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant

                elide: Text.ElideRight
                width: parent.width

                anchors.top: name.bottom
            }
        }
    }
}

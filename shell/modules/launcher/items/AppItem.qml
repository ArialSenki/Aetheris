import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.launcher.services

Item {
    id: root

    required property DesktopEntry modelData
    required property ScreenState screenState

    readonly property bool favourite: StartMenu.isPinned(modelData)
    readonly property bool pinnedByRule: StartMenu.managed(StartMenu.favourites, modelData)

    function toggleFavourite(): void {
        StartMenu.togglePin(modelData);
    }

    Accessible.name: modelData?.name ?? ""
    Accessible.description: modelData?.comment ?? ""
    Accessible.role: Accessible.Button
    Accessible.onPressAction: {
        if (modelData && screenState?.launcher) {
            Apps.launch(modelData);
            screenState.launcher = false;
        }
    }

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        anchors.rightMargin: favouriteIcon.width + Tokens.padding.medium
        radius: Tokens.rounding.large
        onClicked: {
            if (!root.screenState?.launcher) return;
            Apps.launch(root.modelData);
            root.screenState.launcher = false;
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        IconImage {
            id: icon

            asynchronous: true
            source: Icons.entryIcon(root.modelData)
            implicitSize: parent.height * 0.8

            anchors.verticalCenter: parent.verticalCenter
        }

        MaterialIcon {
            anchors.centerIn: icon
            text: "apps"
            visible: icon.status === Image.Error || !icon.source.toString()
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.large
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.verticalCenter: icon.verticalCenter

            anchors.right: favouriteIcon.left
            anchors.rightMargin: Tokens.spacing.small
            implicitHeight: name.implicitHeight + (comment.visible ? comment.implicitHeight : 0)

            StyledText {
                id: name

                text: root.modelData?.name ?? ""
                width: parent.width
                elide: Text.ElideRight
                font: Tokens.font.body.medium
            }

            StyledText {
                id: comment

                visible: StartMenu.options.descriptions
                text: (root.modelData?.comment || root.modelData?.genericName || root.modelData?.name) ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3outline

                elide: Text.ElideRight
                width: parent.width

                anchors.top: name.bottom
            }
        }

        IconButton {
            id: favouriteIcon

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            type: IconButton.Text
            isRound: true
            icon: "push_pin"
            disabled: root.pinnedByRule
            label.fill: root.favourite ? 1 : 0
            label.color: root.favourite ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            opacity: root.favourite || hovered || root.ListView.isCurrentItem ? 1 : 0.48
            onClicked: root.toggleFavourite()

            Accessible.role: Accessible.CheckBox
            Accessible.checkable: true
            Accessible.checked: root.favourite
            Accessible.name: root.pinnedByRule ? "Anclada por una regla" : root.favourite ? "Quitar de Inicio" : "Anclar a Inicio"
            Accessible.onPressAction: root.toggleFavourite()
            QQC.ToolTip.text: Accessible.name + (root.pinnedByRule ? "" : " · Ctrl + D")
            QQC.ToolTip.delay: 300
            QQC.ToolTip.visible: hovered && !!root.screenState?.launcher

            Behavior on opacity {
                Anim { type: Anim.DefaultEffects }
            }
        }
    }
}

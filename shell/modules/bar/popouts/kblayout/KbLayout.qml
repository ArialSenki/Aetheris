pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.bar.popouts

ColumnLayout {
    id: root

    function refresh() {
        kb.refresh();
    }

    spacing: Tokens.spacing.small
    width: Tokens.sizes.bar.kbLayoutWidth

    Component.onCompleted: kb.start()

    KbLayoutModel {
        id: kb
    }

    QuickHeader {
        title: "Distribución del teclado"
        description: kb.visibleModel.count ? "Elige la distribución que quieres usar" : "Sin otras distribuciones"
        icon: "keyboard"
    }

    ListView {
        id: list

        model: kb.visibleModel

        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        Layout.topMargin: Tokens.spacing.small

        clip: true
        interactive: true
        implicitHeight: Math.min(contentHeight, 320)
        visible: kb.visibleModel.count > 0
        spacing: Tokens.spacing.small

        add: Transition {
            NumberAnimation {
                properties: "opacity"
                from: 0
                to: 1
                duration: Motion.ms(140)
            }
            NumberAnimation {
                properties: "y"
                duration: Motion.reduced ? 1 : Motion.ms(180)
                easing.type: Easing.OutCubic
            }
        }
        remove: Transition {
            NumberAnimation {
                properties: "opacity"
                to: 0
                duration: Motion.ms(100)
            }
        }
        move: Transition {
            NumberAnimation {
                properties: "y"
                duration: Motion.reduced ? 1 : Motion.ms(180)
                easing.type: Easing.OutCubic
            }
        }
        displaced: Transition {
            NumberAnimation {
                properties: "y"
                duration: Motion.reduced ? 1 : Motion.ms(180)
                easing.type: Easing.OutCubic
            }
        }

        delegate: StyledRect {
            id: kbDelegate

            required property int layoutIndex
            required property string label
            readonly property bool isDisabled: layoutIndex > 3

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.medium
            width: list.width
            height: Math.max(36, rowText.implicitHeight + Tokens.padding.small)
            ToolTip.visible: isDisabled && hover.hovered
            HoverHandler { id: hover }
            ToolTip.text: Tr.tr("XKB limitation: maximum 4 layouts allowed")

            StateLayer {
                id: layer

                onClicked: {
                    if (!kbDelegate.isDisabled)
                        kb.switchTo(kbDelegate.layoutIndex);
                }

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: parent.height - 4
                radius: Tokens.rounding.full
                disabled: kbDelegate.isDisabled
                Accessible.role: Accessible.Button
                Accessible.name: kbDelegate.label
                Accessible.onPressAction: if (!disabled) kb.switchTo(kbDelegate.layoutIndex)
            }

            StyledText {
                id: rowText

                anchors.verticalCenter: layer.verticalCenter
                anchors.left: layer.left
                anchors.right: layer.right
                anchors.leftMargin: Tokens.padding.medium
                anchors.rightMargin: Tokens.padding.extraSmall
                text: kbDelegate.label
                elide: Text.ElideRight
                opacity: kbDelegate.isDisabled ? 0.4 : 1.0
            }
        }
    }

    Rectangle {
        visible: kb.activeLabel.length > 0
        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        Layout.topMargin: Tokens.spacing.small

        implicitHeight: 1
        color: Colours.palette.m3onSurfaceVariant
        opacity: 0.35
    }

    RowLayout {
        id: activeRow

        visible: kb.activeLabel.length > 0
        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        Layout.topMargin: Tokens.spacing.small
        spacing: Tokens.spacing.small

        opacity: 1
        scale: 1

        MaterialIcon {
            text: "check_circle"
            color: Colours.palette.m3primary
        }

        StyledText {
            Layout.fillWidth: true
            text: kb.activeLabel
            elide: Text.ElideRight
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            color: Colours.palette.m3primary
        }

        Connections {
            function onActiveLabelChanged() {
                if (!activeRow.visible || Motion.transition === "none")
                    return;
                popIn.restart();
            }

            target: kb
        }

        SequentialAnimation {
            id: popIn

            running: false

            ParallelAnimation {
                NumberAnimation {
                    target: activeRow
                    property: "opacity"
                    to: 0.0
                    duration: Motion.ms(70)
                }
                NumberAnimation {
                    target: activeRow
                    property: "scale"
                    to: 1 - Motion.distance(0.08)
                    duration: Motion.ms(70)
                }
            }

            ParallelAnimation {
                NumberAnimation {
                    target: activeRow
                    property: "opacity"
                    to: 1.0
                    duration: Motion.ms(160)
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: activeRow
                    property: "scale"
                    to: 1.0
                    duration: Motion.ms(220)
                    easing.type: Motion.smooth ? Easing.OutCubic : Easing.OutBack
                }
            }
        }
    }
}

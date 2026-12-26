pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.utils
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property PickerState picker
    readonly property int rowHeight: Math.max(Tokens.padding.extraLarge * 3, titleMetrics.height + appMetrics.height + Tokens.padding.large)
    readonly property int gutter: Tokens.spacing.extraSmall
    readonly property bool compact: card.width < 540
    property bool entered: false

    FontMetrics { id: titleMetrics; font: Tokens.font.body.medium }
    FontMetrics { id: appMetrics; font: Tokens.font.label.medium }

    focus: true
    Component.onCompleted: {
        forceActiveFocus();
        entered = true;
    }

    Keys.onPressed: event => navigate(event)

    function navigate(event: var): void {
        switch (event.key) {
        case Qt.Key_Escape:
            picker.cancel();
            break;
        case Qt.Key_Enter:
        case Qt.Key_Return:
        case Qt.Key_Space:
            if (!event.isAutoRepeat)
                picker.accept();
            break;
        case Qt.Key_Tab:
            picker.move(event.modifiers & Qt.ShiftModifier ? -1 : 1);
            break;
        case Qt.Key_Backtab:
        case Qt.Key_Up:
        case Qt.Key_Left:
            picker.move(-1);
            break;
        case Qt.Key_Down:
        case Qt.Key_Right:
            picker.move(1);
            break;
        case Qt.Key_Home:
            picker.index = 0;
            break;
        case Qt.Key_End:
            picker.index = Math.max(0, picker.rows.length - 1);
            break;
        default:
            return;
        }
        event.accepted = true;
    }
    Keys.onReleased: event => {
        if (event.key === Qt.Key_Alt && !event.isAutoRepeat && picker.altMode) {
            event.accepted = true;
            picker.releaseAlt();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#59000000"
        opacity: root.entered ? 1 : 0
        Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.FastEffects } }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.picker.cancel()
        }
    }

    StyledRect {
        id: card

        anchors.centerIn: parent
        width: Math.max(0, Math.min(720, parent.width - Tokens.padding.large * 2))
        implicitHeight: header.implicitHeight + list.height + hint.implicitHeight + (Tokens.padding.large + Tokens.spacing.medium) * 2
        radius: Tokens.rounding.extraLargeIncreased
        color: Colours.palette.m3surfaceContainerHigh
        border.color: Colours.palette.m3outlineVariant
        border.width: 1
        scale: root.entered ? 1 : 1 - Motion.distance(0.035)
        opacity: root.entered ? 1 : 0

        Behavior on scale { enabled: !Motion.reduced; NumberAnimation { duration: Motion.ms(156); easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.FastEffects } }

        MouseArea { anchors.fill: parent }

        Item {
            id: body

            anchors.fill: parent
            anchors.margins: Tokens.padding.large

            RowLayout {
                id: header
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                MaterialIcon {
                    text: "window"
                    color: Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.medium
                    fill: 1
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.picker.minimizedOnly ? "Ventanas minimizadas" : "Ventanas"
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }
                StyledText {
                    text: (root.picker.index + 1) + " de " + root.picker.rows.length
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3onSurfaceVariant
                }
                IconButton {
                    icon: "close"
                    isRound: true
                    type: IconButton.Text
                    Accessible.role: Accessible.Button
                    Accessible.name: "Cancelar selección"
                    Accessible.onPressAction: root.picker.cancel()
                    onClicked: root.picker.cancel()
                }
            }

            ListView {
                id: list

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.topMargin: Tokens.spacing.medium
                height: {
                    const room = root.height - header.implicitHeight - hint.implicitHeight - root.Tokens.spacing.medium * 2 - root.Tokens.padding.extraLarge * 4;
                    const fit = Math.max(1, Math.floor((room + root.gutter) / (root.rowHeight + root.gutter)));
                    return Math.max(0, Math.min(root.picker.rows.length, 7, fit) * (root.rowHeight + root.gutter) - root.gutter);
                }
                function reveal(): void {
                    if (currentIndex >= 0 && currentIndex < count)
                        positionViewAtIndex(currentIndex, ListView.Contain);
                }
                Component.onCompleted: Qt.callLater(reveal)
                onCurrentIndexChanged: Qt.callLater(reveal)
                onCountChanged: Qt.callLater(reveal)
                onHeightChanged: Qt.callLater(reveal)
                model: root.picker.rows
                currentIndex: root.picker.index
                keyNavigationEnabled: false
                clip: true
                spacing: root.gutter
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: Motion.reduced ? 0 : Motion.duration(Tokens.anim.durations.expressiveFastEffects)
                Accessible.role: Accessible.List
                Accessible.name: "Ventanas abiertas"

                delegate: StyledRect {
                    id: entry

                    required property int index
                    required property var modelData
                    readonly property bool chosen: root.picker.index === index
                    readonly property var app: modelData.app ? DesktopEntries.heuristicLookup(modelData.app) : null
                    readonly property string label: app?.name || modelData.app || "Aplicación"
                    readonly property string details: [label, modelData.workspace, modelData.monitor, modelData.floating ? "Flotante" : ""].filter(Boolean).join("  ·  ")

                    width: list.width
                    height: root.rowHeight
                    radius: interaction.pressed ? Tokens.rounding.medium : Tokens.rounding.largeIncreased
                    color: chosen ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerLow
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.title
                    Accessible.description: details
                    Accessible.selected: chosen
                    Accessible.onPressAction: root.picker.choose(index)
                    Behavior on radius { Anim { type: Anim.FastEffects } }

                    StateLayer {
                        id: interaction
                        radius: entry.radius
                        onClicked: root.picker.choose(entry.index)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.padding.large
                        anchors.rightMargin: Tokens.padding.large
                        spacing: Tokens.spacing.large

                        Item {
                            implicitWidth: Tokens.padding.largeIncreased * 2
                            implicitHeight: implicitWidth
                            IconImage {
                                id: appIcon
                                anchors.fill: parent
                                asynchronous: true
                                source: Icons.entryIcon(entry.app)
                            }
                            MaterialIcon {
                                anchors.centerIn: parent
                                visible: appIcon.status !== Image.Ready
                                text: "web_asset"
                                color: entry.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                                fontStyle: Tokens.font.icon.medium
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: entry.modelData.title || entry.label
                                color: entry.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                font: Tokens.font.body.medium
                                elide: Text.ElideRight
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: entry.details
                                color: entry.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.label.medium
                                elide: Text.ElideRight
                            }
                        }
                        MaterialIcon {
                            text: "keyboard_return"
                            color: Colours.palette.m3onPrimaryContainer
                            fontStyle: Tokens.font.icon.medium
                            opacity: entry.chosen ? 1 : 0
                            Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.FastEffects } }
                        }
                    }
                }
            }
            StyledRect {
                visible: list.contentHeight > list.height
                width: 3
                height: list.height * list.visibleArea.heightRatio
                anchors.right: list.right
                y: list.y + list.height * list.visibleArea.yPosition
                color: Colours.palette.m3primary
                radius: Tokens.rounding.full
            }
            StyledText {
                id: hint
                anchors.top: list.bottom
                anchors.topMargin: Tokens.spacing.medium
                anchors.left: parent.left
                anchors.right: parent.right
                horizontalAlignment: Text.AlignHCenter
                text: root.compact ? "↑ ↓   Elegir    ·    " + (root.picker.altMode ? "Soltar Alt" : "Intro") + "   Abrir    ·    Esc   Cancelar" :
                    "Tab / Mayús + Tab   Elegir     ·     " + (root.picker.altMode ? "Soltar Alt" : "Intro") + "   Abrir     ·     Esc   Cancelar"
                font: Tokens.font.label.medium
                color: Colours.palette.m3onSurfaceVariant
                wrapMode: Text.WordWrap
            }
        }
    }
}

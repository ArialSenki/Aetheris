pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

StackView {
    id: root

    required property PopoutState popouts
    required property QsMenuHandle trayItem

    readonly property string application: popouts.trayItem?.title || popouts.trayItem?.tooltipTitle || popouts.trayItem?.id || ""
    readonly property SubMenu page: currentItem as SubMenu
    readonly property bool hasContent: !!page && (page.hasChildren || page.isSubMenu)
    implicitWidth: hasContent ? page.implicitWidth : 0
    implicitHeight: hasContent ? page.implicitHeight : 0
    clip: true

    function back(): void {
        if (depth > 1)
            pop(StackView.Immediate);
    }

    initialItem: SubMenu {
        handle: root.trayItem
    }

    Connections {
        target: root.popouts
        function onHasCurrentChanged(): void {
            if (root.popouts.hasCurrent && root.depth > 1)
                root.pop(null, StackView.Immediate);
        }
    }

    TapHandler {
        acceptedButtons: Qt.BackButton
        onTapped: root.back()
    }

    Component {
        id: subMenuComp

        SubMenu {}
    }

    component SubMenu: Item {
        id: menu

        required property QsMenuHandle handle
        readonly property bool hasChildren: menuOpener.children.values.some(e => !e.isSeparator)
        property bool isSubMenu
        property string title
        property real reveal: 1

        implicitWidth: Tokens.sizes.bar.trayMenuWidth + Tokens.padding.small * 2
        implicitHeight: Math.min(backButton.height + (hasChildren ? rows.implicitHeight : empty.implicitHeight),
                                Math.max(100, Screen.height - (Tokens.padding.large + Config.border.thickness) * 2))
        enabled: root.currentItem === this
        opacity: reveal
        transform: Translate { x: Motion.distance(root.popouts.onRight ? -14 : 14) * (1 - menu.reveal) }

        // Immediate stack changes leave Back responsive during rapid navigation.
        // Animate only the live page, never a second interactive menu.
        StackView.onActivating: {
            enter.stop();
            if (Motion.transition === "none")
                reveal = 1;
            else
                enter.start();
        }

        NumberAnimation {
            id: enter
            target: menu
            property: "reveal"
            from: 0
            to: 1
            duration: Motion.ms(135)
            easing.type: Easing.OutCubic
        }

        QsMenuOpener {
            id: menuOpener
            menu: menu.handle
        }

        // Remain reachable while the application builds an empty submenu,
        // and while scrolling a long menu on a smaller display.
        StyledRect {
            id: backButton

            objectName: "trayBack"
            visible: menu.isSubMenu || !!root.application
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? Math.max(36, heading.implicitHeight + Tokens.padding.medium * 2) : 0
            radius: Tokens.rounding.large
            color: menu.isSubMenu ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer

            StateLayer {
                disabled: !menu.isSubMenu
                Accessible.ignored: !menu.isSubMenu
                radius: parent.radius
                color: Colours.palette.m3onSecondaryContainer
                Accessible.role: Accessible.Button
                Accessible.name: "Volver al menú anterior"
                Accessible.onPressAction: if (enabled && visible) root.back()
                onClicked: root.back()
            }

            MaterialIcon {
                id: arrow
                anchors.left: parent.left
                anchors.leftMargin: Tokens.padding.small
                anchors.verticalCenter: parent.verticalCenter
                text: menu.isSubMenu ? "chevron_left" : "apps"
                color: menu.isSubMenu ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
            }

            StyledText {
                id: heading
                anchors.left: arrow.right
                anchors.leftMargin: Tokens.spacing.small
                anchors.right: parent.right
                anchors.rightMargin: Tokens.padding.medium
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: menu.isSubMenu ? menu.title || Tr.trCtx("Back", "button") : root.application
                font: Tokens.font.label.large
                color: menu.isSubMenu ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
            }
        }

        StyledText {
            id: empty

            anchors.top: backButton.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            visible: !menu.hasChildren && menu.isSubMenu
            padding: Tokens.padding.medium
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            text: "Sin opciones disponibles"
            elide: Text.ElideRight
        }

        Flickable {
            id: scroll
            visible: menu.hasChildren

            anchors.top: backButton.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            contentWidth: width
            contentHeight: rows.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            StyledScrollBar.vertical: StyledScrollBar { flickable: scroll }

            Column {
                id: rows
                padding: Tokens.padding.small
                spacing: Tokens.spacing.small

                Repeater {
                    model: menuOpener.children

                    StyledRect {
                        id: item

                        required property QsMenuEntry modelData
                        readonly property bool checkable: modelData.buttonType !== QsMenuButtonType.None
                        readonly property bool checked: checkable && modelData.checkState === Qt.Checked

                        implicitWidth: Tokens.sizes.bar.trayMenuWidth
                        implicitHeight: modelData.isSeparator ? 1 : Math.max(34, controls.implicitHeight)

                        radius: Tokens.rounding.full
                        color: modelData.isSeparator ? Colours.palette.m3outlineVariant : checked ? Colours.palette.m3secondaryContainer : "transparent"

                        Loader {
                            id: controls

                            asynchronous: true
                            anchors.left: parent.left
                            anchors.right: parent.right

                            active: !item.modelData.isSeparator

                            sourceComponent: Item {
                                implicitHeight: Math.max(34, label.implicitHeight + Tokens.padding.small * 2)

                                StateLayer {
                                    Accessible.role: item.modelData.buttonType === QsMenuButtonType.RadioButton ? Accessible.RadioButton
                                        : item.checkable ? Accessible.CheckBox : Accessible.Button
                                    Accessible.name: item.modelData.text
                                    Accessible.checked: item.checked

                                    radius: item.radius
                                    disabled: !item.modelData.enabled

                                    function activateEntry(): void {
                                        const entry = item.modelData;
                                        if (!enabled || !entry?.enabled || root.currentItem !== menu)
                                            return;
                                        if (entry.hasChildren)
                                            root.push(subMenuComp, { handle: entry, isSubMenu: true, title: entry.text }, StackView.Immediate);
                                        else {
                                            // Instant motion can destroy the loader synchronously.
                                            const state = root.popouts;
                                            const selected = state.trayItem;
                                            entry.triggered();
                                            if (state && state.trayItem === selected)
                                                state.hasCurrent = false;
                                        }
                                    }

                                    Accessible.onPressAction: activateEntry()
                                    onClicked: activateEntry()
                                }

                                Loader {
                                    id: icon

                                    asynchronous: true
                                    anchors.left: parent.left

                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: Tokens.padding.small
                                    active: !item.checkable && item.modelData.icon !== ""

                                    sourceComponent: IconImage {
                                        asynchronous: true
                                        implicitSize: label.implicitHeight

                                        source: item.modelData.icon
                                    }
                                }

                                MaterialIcon {
                                    id: check
                                    anchors.left: icon.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: item.checkable
                                    fontStyle: Tokens.font.icon.small
                                    color: item.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                    text: {
                                        if (item.modelData.buttonType === QsMenuButtonType.RadioButton)
                                            return item.checked ? "radio_button_checked" : "radio_button_unchecked";
                                        return item.checked ? "check_box" : item.modelData.checkState === Qt.PartiallyChecked ? "indeterminate_check_box" : "check_box_outline_blank";
                                    }
                                }

                                StyledText {
                                    id: label

                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: item.checkable ? check.right : icon.right
                                    anchors.leftMargin: item.checkable || icon.active ? Tokens.spacing.small : 0

                                    anchors.right: expand.left
                                    anchors.rightMargin: expand.active ? Tokens.spacing.small : 0
                                    textFormat: Text.PlainText
                                    text: item.modelData.text
                                    elide: Text.ElideRight
                                    color: !item.modelData.enabled ? Colours.palette.m3outline :
                                        item.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                                }

                                Loader {
                                    id: expand

                                    asynchronous: true
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.right: parent.right
                                    anchors.rightMargin: Tokens.padding.small
                                    active: item.modelData.hasChildren

                                    sourceComponent: MaterialIcon {
                                        text: "chevron_right"
                                        color: item.modelData.enabled ? Colours.palette.m3onSurface : Colours.palette.m3outline
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

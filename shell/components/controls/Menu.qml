pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import qs.modules.drawers

MouseArea {
    id: root

    enum Side {
        Top,
        Bottom,
        Left,
        Right
    }

    required property Item attachTo
    property int attachSideX: Menu.Right
    property int attachSideY: Menu.Bottom
    property int thisSideX: Menu.Right
    property int thisSideY: Menu.Top
    property real marginX
    property real marginY

    property list<MenuItem> items
    property MenuItem active: items[0] ?? null
    property bool expanded
    property Item restoreFocus: attachTo
    readonly property bool animated: Motion.transition !== "none"
    Accessible.role: Accessible.PopupMenu
    Accessible.name: "Opciones"

    signal itemSelected(item: MenuItem)

    parent: {
        const win = root.attachTo?.QsWindow.window;
        if (!win) return null;
        const contentWin = win as ContentWindow; // If inside the drawer content window, put it inside the interaction wrapper so hover works
        return contentWin ? contentWin.interactionWrapper : (win as QsWindow).contentItem;
    }
    anchors.fill: parent

    property int cursor: -1
    function reveal() {
        const row = repeater.itemAt(cursor);
        if (!row) return;
        viewport.cancelFlick();
        const top = Math.min(row.y, Math.max(viewport.contentY, row.y + row.height - viewport.height));
        viewport.contentY = Math.max(0, Math.min(top,viewport.contentHeight - viewport.height));
    }
    function move(step) {
        if (!items.length) return;
        cursor = (cursor+step+items.length)%items.length;
        reveal();
    }
    function choose(index) {
        const option = items[index];
        if (!expanded || !option || !attachTo?.enabled || !attachTo.visible) return;
        expanded = false;
        itemSelected(option);
        if (option) option.clicked();
    }
    onExpandedChanged: {
        if (expanded) {
            if (!items.length || !attachTo?.visible || !attachTo.enabled) {
                expanded = false;
                return;
            }
            cursor = Math.max(0, items.indexOf(active));
            forceActiveFocus();
            Qt.callLater(reveal);
        } else {
            viewport.cancelFlick();
            if (activeFocus && restoreFocus?.visible && restoreFocus.enabled)
                restoreFocus.forceActiveFocus();
        }
    }
    Connections {
        target: root.attachTo
        function onVisibleChanged() { if (!root.attachTo?.visible) root.expanded = false; }
        function onEnabledChanged() { if (!root.attachTo?.enabled) root.expanded = false; }
    }
    onItemsChanged: {
        if (!expanded) return;
        if (!items.length) { expanded = false; return; }
        cursor = Math.max(0, items.indexOf(active));
        Qt.callLater(reveal);
    }
    Keys.onEscapePressed: expanded = false
    Keys.onUpPressed: move(-1)
    Keys.onDownPressed: move(1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            cursor = event.key === Qt.Key_Home ? 0 : items.length - 1;
            reveal();
            event.accepted = true;
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            expanded = false;
            event.accepted = true;
        }
    }
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) choose(cursor); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) choose(cursor); }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) choose(cursor); }
    visible: expanded || opacity > 0
    enabled: expanded
    hoverEnabled: expanded
    cursorShape: expanded ? Qt.ArrowCursor : undefined
    onClicked: expanded = false

    opacity: expanded ? 1 : 0

    Behavior on opacity {
        enabled: root.animated
        NumberAnimation {
            duration: Motion.ms(root.expanded ? 145 : 95)
            easing.type: Easing.OutQuad
        }
    }

    TransformWatcher {
        id: watcher

        a: root.visible ? root.parent : null
        b: root.visible ? root.attachTo : null
    }

    Elevation {
        id: menu

        x: {
            CUtils.dependency(watcher.transform); // mapToItem is not reactive so this forces updates
            const item = root.attachTo;
            if (!item || !root.parent || !root.visible) return 0;
            let off = root.attachSideX === Menu.Left ? 0 : item.width;
            if (root.thisSideX === Menu.Right)
                off -= width;
            return Math.max(6, Math.min(root.width - width - 6, item.mapToItem(root.parent, off, 0).x + root.marginX));
        }
        y: {
            CUtils.dependency(watcher.transform); // mapToItem is not reactive so this forces updates
            const item = root.attachTo;
            if (!item || !root.parent || !root.visible) return 0;
            let off = root.attachSideY === Menu.Top ? 0 : item.height;
            if (root.thisSideY === Menu.Bottom)
                off -= height;
            return Math.max(6, Math.min(root.height - height - 6, item.mapToItem(root.parent, 0, off).y + root.marginY));
        }

        radius: Tokens.rounding.large
        level: 2

        implicitWidth: Math.min(Math.max(0,root.width - 12), Math.max(200, column.implicitWidth + viewport.anchors.margins * 2))
        implicitHeight: Math.min(Math.max(0,root.height - 12), column.implicitHeight + viewport.anchors.margins * 2)

        // Keep the input mask full-size but only composite the dropdown.
        layer.enabled: root.opacity > 0 && root.opacity < 1
        layer.sourceRect: Qt.rect(-14, -14, width + 28, height + 28)
        transform: Translate {
            y: Motion.distance(root.thisSideY === Menu.Bottom ? 9 : -9) * (1 - root.opacity)
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onWheel: e => e.accepted = true
        }

        StyledRect {
            anchors.fill: parent
            radius: parent.radius
            color: Colours.palette.m3surfaceContainerLow

            Flickable {
                id: viewport
                objectName: "optionsViewport"
                anchors.fill: parent
                anchors.margins: Tokens.padding.extraSmall
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: column.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                ColumnLayout {
                    id: column

                    width: viewport.width
                    spacing: 0

                    Repeater {
                        id: repeater

                        // Hidden menus used to create every row and follow
                        // transforms even during teardown of an unrelated page.
                        model: root.visible ? root.items : []

                        StyledRect {
                            id: item

                            required property int index
                            required property MenuItem modelData
                            readonly property bool active: root.cursor === index

                            Accessible.role: Accessible.MenuItem
                            Accessible.name: modelData?.text ?? ""
                            Accessible.selected: root.active === modelData
                            Accessible.onPressAction: root.choose(index)
                            Layout.fillWidth: true
                            implicitWidth: menuOptionRow.implicitWidth + Tokens.padding.medium * 2
                            implicitHeight: menuOptionRow.implicitHeight + Tokens.padding.medium * 2

                            radius: active ? Tokens.rounding.medium : Tokens.rounding.extraSmall
                            topLeftRadius: index === 0 ? Tokens.rounding.medium : radius
                            topRightRadius: index === 0 ? Tokens.rounding.medium : radius
                            bottomLeftRadius: index === repeater?.count - 1 ? Tokens.rounding.medium : radius
                            bottomRightRadius: index === repeater?.count - 1 ? Tokens.rounding.medium : radius

                            color: Qt.alpha(Colours.palette.m3tertiaryContainer, active ? 1 : 0)

                            Behavior on radius {
                                Anim {}
                            }

                            StateLayer {
                                topLeftRadius: parent.topLeftRadius
                                topRightRadius: parent.topRightRadius
                                bottomLeftRadius: parent.bottomLeftRadius
                                bottomRightRadius: parent.bottomRightRadius

                                color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
                                disabled: !root.expanded
                                onClicked: root.choose(item.index)
                            }

                            RowLayout {
                                id: menuOptionRow

                                anchors.fill: parent
                                anchors.margins: Tokens.padding.medium
                                spacing: Tokens.spacing.small

                                MaterialIcon {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: item.modelData?.icon ?? ""
                                    visible: !!text
                                    color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.fillWidth: true
                                    text: item.modelData?.text ?? ""
                                    elide: Text.ElideRight
                                    Layout.minimumWidth: 0
                                    color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
                                }

                                MaterialIcon {
                                    visible: root.active === item.modelData && !item.modelData?.trailingIcon
                                    Layout.alignment: Qt.AlignVCenter
                                    text: "check"
                                    fontStyle: Tokens.font.icon.small
                                    color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3primary
                                }

                                Loader {
                                    asynchronous: true
                                    Layout.alignment: Qt.AlignVCenter
                                    active: !!item.modelData?.trailingIcon
                                    visible: active

                                    sourceComponent: MaterialIcon {
                                        text: item.modelData?.trailingIcon ?? ""
                                        color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant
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

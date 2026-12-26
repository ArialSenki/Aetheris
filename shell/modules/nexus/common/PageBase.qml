pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.modules.nexus

ColumnLayout {
    id: root

    required property string title
    required property NexusState nState
    property bool isSubPage
    // Pin the section while the outgoing page fades away.
    property int sectionIndex: -1
    Component.onCompleted: sectionIndex = nState?.currentPageIdx ?? -1
    readonly property var section: PageRegistry.pages[sectionIndex]
    property string summary: isSubPage ? (section?.label ?? "") : (section?.description ?? "")
    readonly property int cappedWidth: Math.max(0, Math.min(Tokens.sizes.nexus.maxContentWidth + Tokens.padding.extraLarge * 4, width))
    readonly property alias flickable: flickable
    readonly property real headerHeight: headerArea.height

    property Item actionBar
    property bool showActionBar: false
    default property Item contentChild

    spacing: Tokens.spacing.large

    WindowDragArea { // Keep the flickable's top fade behind the page title.
        id: headerArea
        movable: !!root.nState?.isWindow
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: root.cappedWidth
        z: 1
        implicitWidth: header.implicitWidth
        implicitHeight: header.implicitHeight - Layout.bottomMargin
        Layout.bottomMargin: -flickable.topMargin // Extra height to block clicks on flickable top margin
        onClicked: if (!moveRequested) focus = true

        RowLayout {
            id: header
            width: Math.max(0, parent.width - Tokens.padding.extraLarge * 2)

            spacing: Tokens.spacing.large

            StyledRect {
                visible: !root.isSubPage
                implicitHeight: Tokens.padding.extraLarge * 2
                implicitWidth: implicitHeight
                radius: Tokens.rounding.large
                color: Colours.palette.m3primaryContainer

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.section?.icon ?? "settings"
                    color: Colours.palette.m3onPrimaryContainer
                    fontStyle: Tokens.font.icon.medium
                    fill: root.section?.noFill ? 0 : 1
                }
            }

            Loader {
                visible: active
                active: root.isSubPage
                asynchronous: true
                sourceComponent: IconButton {
                    icon: "arrow_back"
                    Accessible.name: "Volver"
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: clicked()
                    activeFocusOnTab: true
                    border.width: activeFocus ? 2 : 0
                    border.color: Colours.palette.m3primary
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked(); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
                    font: Tokens.font.icon.medium
                    type: IconButton.Tonal
                    isRound: true
                    inactiveColour: Colours.tPalette.m3surfaceContainerHigh
                    inactiveOnColour: Colours.palette.m3onSurfaceVariant
                    onClicked: root.nState?.closeSubPage()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: !!text && text !== root.title
                    text: root.summary
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }
        }
    }

    Connections {
        id: focusWatch
        target: root && root.visible && root.enabled ? root.Window.window : null
        function onActiveFocusItemChanged() {
            if (!root || !root.visible || !root.contentChild || !flickable?.contentItem)
                return;
            const focused = focusWatch.target?.activeFocusItem;
            if (!focused)
                return;
            let ancestor = focused;
            while (ancestor && ancestor !== root.contentChild)
                ancestor = ancestor.parent;
            if (!ancestor || focused.height > flickable.height)
                return;
            const y = focused.mapToItem(flickable.contentItem, 0, 0).y;
            const pad = root.Tokens.padding.small;
            if (y < flickable.contentY + pad)
                flickable.contentY = Math.max(-flickable.topMargin, y - pad);
            else if (y + focused.height > flickable.contentY + flickable.height - pad)
                flickable.contentY = Math.min(flickable.contentHeight + flickable.bottomMargin - flickable.height, y + focused.height - flickable.height + pad);
        }
    }

    VerticalFadeFlickable {
        id: flickable

        Layout.fillWidth: true
        Layout.fillHeight: true

        Layout.topMargin: -topMargin
        fadeAmount: Math.min(0.1, topMargin / Math.max(height, 1))
        topMargin: Tokens.padding.large
        bottomMargin: Tokens.padding.extraLarge

        contentHeight: root.contentChild?.implicitHeight ?? 0
        contentItem.children: [root.contentChild]

        TapHandler {
            onTapped: flickable.focus = true
        }
    }

    Item {
        visible: root.showActionBar && !!root.actionBar
        Layout.preferredWidth: root.cappedWidth
        Layout.alignment: Qt.AlignHCenter
        implicitHeight: root.actionBar?.implicitHeight ?? 0
        children: root.actionBar ? [root.actionBar] : []
    }
}

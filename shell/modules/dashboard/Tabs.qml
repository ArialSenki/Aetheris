pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus
import qs.services

Item {
    id: root

    required property real nonAnimWidth
    required property ScreenState screenState
    required property var tabs
    readonly property alias count: bar.count

    function choose(index: int, focus: bool): void {
        if (!enabled || !screenState?.dashboard || !bar.count)
            return;
        const next = Math.max(0, Math.min(bar.count - 1, index));
        if (screenState.dashboardTab !== next)
            screenState.dashboardTab = next;
        if (focus)
            bar.itemAt(next)?.forceActiveFocus(Qt.TabFocusReason);
    }

    function configurePanel(): void {
        if (!enabled || !screenState?.dashboard) return;
        screenState.dashboard = false;
        WindowFactory.create(null, {initialPage: 7});
    }

    implicitHeight: Math.max(bar.implicitHeight + Tokens.padding.extraSmall * 2, configure.implicitHeight)

    StyledRect {
        id: track

        anchors.left: parent.left
        anchors.right: configure.left
        anchors.rightMargin: Tokens.spacing.medium
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        radius: Tokens.rounding.full
        color: Colours.tPalette.m3surfaceContainer

        StyledRect {
            visible: bar.currentIndex >= 0 && !!bar.currentItem
            x: bar.x + (bar.currentItem?.x ?? 0)
            y: bar.y
            width: bar.currentItem?.width ?? 0
            height: bar.height
            radius: Tokens.rounding.full
            color: Colours.palette.m3secondaryContainer
            Behavior on x { enabled: !Motion.reduced; Anim { type: Anim.FastSpatial } }
            Behavior on width { enabled: !Motion.reduced; Anim { type: Anim.FastSpatial } }
        }

        TabBar {
            id: bar
            anchors.fill: parent
            anchors.margins: Tokens.padding.extraSmall
            // The model is rebuilt when visibility preferences change. Its
            // transient indices must never overwrite the selected page.
            currentIndex: count ? Math.max(0, Math.min(root.screenState?.dashboardTab ?? 0, count - 1)) : -1
            Accessible.role: Accessible.PageTabList
            Accessible.name: "Panel principal"
            implicitHeight: Math.max(38, contentHeight)
            background: null
            contentItem: RowLayout {
                spacing: 0
                Repeater { model: bar.contentModel }
            }

            Repeater {
                model: ScriptModel { values: root.tabs }
                delegate: TabButton {
                    id: tab

                    required property var modelData
                    readonly property bool current: bar.currentItem === this
                    readonly property bool compact: width < 92
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: Math.max(icon.implicitHeight, label.implicitHeight) + Tokens.padding.medium * 2
                    text: modelData.text
                    Accessible.name: text
                    Accessible.role: Accessible.PageTab
                    Accessible.selected: current
                    Accessible.onPressAction: root.choose(tab.TabBar.index, false)
                    activeFocusOnTab: current || activeFocus
                    onClicked: root.choose(tab.TabBar.index, false)
                    Keys.onLeftPressed: root.choose(tab.TabBar.index - 1, true)
                    Keys.onRightPressed: root.choose(tab.TabBar.index + 1, true)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                            root.choose(event.key === Qt.Key_Home ? 0 : bar.count - 1, true);
                            event.accepted = true;
                        }
                    }
                    QQC.ToolTip.visible: stateLayer.containsMouse && (compact || label.truncated)
                    QQC.ToolTip.text: text
                    QQC.ToolTip.delay: 350
                    background: null

                    contentItem: CustomMouseArea {
                        cursorShape: Qt.PointingHandCursor
                        onWheel: event => {
                            if (event.angleDelta.y && bar.count > 0)
                                root.choose(bar.currentIndex - Math.sign(event.angleDelta.y), false);
                        }

                        StateLayer {
                            id: stateLayer
                            radius: Tokens.rounding.full
                            color: tab.current ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                            manualHoverOverride: tab.visualFocus
                            onClicked: root.choose(tab.TabBar.index, false)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: Tokens.spacing.small
                            MaterialIcon {
                                id: icon
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.modelData.iconName
                                color: tab.current ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                fill: tab.current ? 1 : 0
                                scale: stateLayer.pressed && !Motion.reduced ? 0.9 : 1
                                fontStyle: Tokens.font.icon.medium
                                Behavior on fill { Anim { type: Anim.DefaultEffects } }
                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                            }
                            StyledText {
                                id: label
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !tab.compact
                                width: Math.min(implicitWidth, Math.max(0, tab.width - icon.width - parent.spacing - Tokens.padding.medium * 2))
                                text: tab.text
                                font: Tokens.font.label.large
                                color: icon.color
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }

    IconButton {
        id: configure
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        icon: "tune"
        type: IconButton.Tonal
        isRound: true
        QQC.ToolTip.visible: hovered
        QQC.ToolTip.delay: 450
        QQC.ToolTip.text: "Personalizar paneles"
        Accessible.name: "Personalizar paneles"
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (enabled) clicked()
        activeFocusOnTab: true
        stateLayer.manualHoverOverride: activeFocus
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
        onClicked: root.configurePanel()
    }
}

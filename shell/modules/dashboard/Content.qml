pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.filedialog
import qs.services

Item {
    id: root

    required property ScreenState screenState
    signal editingRequested()
    required property FileDialog facePicker

    readonly property var dashboardTabs: {
        const allTabs = [
            {
                component: dashComponent,
                iconName: "dashboard",
                text: Tr.tr("Dashboard"),
                enabled: Config.dashboard.showDashboard
            },
            {
                component: mediaComponent,
                iconName: "queue_music",
                text: Tr.tr("Media"),
                enabled: Config.dashboard.showMedia
            },
            {
                component: performanceComponent,
                iconName: "speed",
                text: Tr.tr("Performance"),
                enabled: Config.dashboard.showPerformance
            },
            {
                component: weatherComponent,
                iconName: "cloud",
                text: Tr.tr("Weather"),
                enabled: Config.dashboard.showWeather
            }
        ];
        return allTabs.filter(tab => tab.enabled);
    }

    readonly property real nonAnimWidth: dashboardTabs.length > 0 ? view.implicitWidth + viewWrapper.anchors.margins * 2 : 0
    readonly property real nonAnimHeight: dashboardTabs.length > 0 ? tabs.implicitHeight + tabs.anchors.topMargin + view.implicitHeight + viewWrapper.anchors.margins * 2 : 0

    implicitWidth: nonAnimWidth
    implicitHeight: nonAnimHeight

    readonly property string currentPanel: dashboardTabs[view.currentIndex]?.iconName ?? ""
    readonly property bool panelOpen: visible && !!screenState?.dashboard && Config.dashboard.enabled
    readonly property bool showPlayer: panelOpen && (currentPanel === "dashboard" || currentPanel === "queue_music")

    onPanelOpenChanged: {
        if (panelOpen)
            Qt.callLater(view.selectPage);
        else
            view.finishMotion();
    }

    Connections {
        target: Motion
        function onTransitionChanged(): void {
            if (root.panelOpen && !view.dragging && Motion.transition !== "slide")
                view.finishMotion();
        }
    }

    // Both pages use the same MPRIS position, even while the pages overlap.
    Timer {
        running: root.showPlayer && !!Players.active?.isPlaying && !!Players.active?.positionSupported
        interval: Math.max(100, GlobalConfig.dashboard.mediaUpdateInterval)
        triggeredOnStart: true
        repeat: true
        onTriggered: Players.active?.positionChanged()
    }

    // The full forecast and summary share a service. Ignore brief edge passes.
    Timer {
        interval: 220
        running: root.panelOpen && (root.currentPanel === "dashboard" || root.currentPanel === "cloud")
        onTriggered: Weather.reload()
    }

    Tabs {
        id: tabs

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: CUtils.clamp(anchors.margins - Config.border.thickness, 0, anchors.margins)
        anchors.margins: Tokens.padding.large

        nonAnimWidth: root.nonAnimWidth - anchors.margins * 2
        screenState: root.screenState
        tabs: root.dashboardTabs
    }

    ClipRect {
        id: viewWrapper

        anchors.top: tabs.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.large

        radius: Tokens.rounding.large
        color: "transparent"

        Flickable {
            id: view

            readonly property int requested: root.dashboardTabs.length
                ? Math.max(0, Math.min(root.screenState?.dashboardTab ?? 0, root.dashboardTabs.length - 1)) : -1
            property int currentIndex: -1
            property int outgoing: -1
            property real dragOrigin
            property bool settling
            readonly property Item currentItem: {
                CUtils.dependency(repeater.count);
                return currentIndex < 0 ? null : repeater.itemAt(currentIndex);
            }

            anchors.fill: parent
            interactive: root.panelOpen && repeater.count > 1
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds

            implicitWidth: currentItem?.implicitWidth ?? 0
            implicitHeight: currentItem?.implicitHeight ?? 0
            contentWidth: row.implicitWidth
            contentHeight: row.implicitHeight

            // Collapse a burst of key, wheel or model changes into a single
            // selection. Never instantiate intermediate pages on a long jump.
            onRequestedChanged: Qt.callLater(selectPage)
            Component.onCompleted: selectPage()

            // Flickable clamps its offset when the viewport is still wider
            // than the last page. Realign after the size animation settles.
            function alignPage(): void {
                if (currentItem && !moving && !slide.running && !settling && Math.abs(contentX - currentItem.x) > 0.5)
                    contentX = currentItem.x;
            }
            onWidthChanged: Qt.callLater(alignPage)
            onContentWidthChanged: Qt.callLater(alignPage)

            function finishMotion(): void {
                slide.stop();
                pageFade.stop();
                opacity = 1;
                outgoing = -1;
                settling = false;
                if (flicking)
                    cancelFlick();
                if (!dragging)
                    contentX = currentItem?.x ?? 0;
            }

            function selectPage(): void {
                if (!root.screenState || !root.screenState.dashboard || dragging)
                    return;
                const next = requested;
                if (next < 0 || !repeater.itemAt(next))
                    return;
                if (root.screenState.dashboardTab !== next)
                    root.screenState.dashboardTab = next;
                const old = currentIndex;
                const change = old >= 0 && next !== old;
                if (!change && old >= 0 && !settling && slide.running)
                    return;
                if (flicking)
                    cancelFlick();
                const interrupted = slide.running;
                const travel = root.panelOpen && Motion.transition === "slide" && !interrupted
                    && ((change && Math.abs(next - old) === 1) || settling);
                slide.stop();
                // Pin the outgoing loader before switching selection. It must
                // not be torn down and rebuilt just to paint its last frames.
                const exposed = old + Math.sign(contentX - (currentItem?.x ?? 0));
                outgoing = travel ? (change ? old : exposed) : -1;
                currentIndex = next;
                settling = false;
                const targetX = currentItem?.x ?? 0;
                if (travel && Math.abs(contentX - targetX) > 0.5) {
                    slide.to = targetX;
                    slide.start();
                } else {
                    outgoing = -1;
                    contentX = targetX;
                    if (change && root.panelOpen && Motion.transition !== "none")
                        pageFade.restart();
                }
            }

            Anim {
                id: slide
                target: view
                property: "contentX"
                type: Anim.DefaultEffects
                onFinished: {
                    view.outgoing = -1;
                    view.contentX = view.currentItem?.x ?? 0;
                }
            }
            Anim {
                id: pageFade
                target: view
                property: "opacity"
                from: 0.72
                to: 1
                type: Anim.FastEffects
            }

            // Commit a drag only on release. Changing index on every
            // contentX change races Qt's kinetic flick and can skip two tabs.
            onDragStarted: {
                dragOrigin = slide.running ? contentX : (currentItem?.x ?? 0);
                slide.stop();
                outgoing = -1;
            }
            onDragEnded: {
                if (!currentItem || !root.screenState || !root.panelOpen)
                    return;
                const delta = contentX - dragOrigin;
                const step = Math.abs(delta) > currentItem.implicitWidth / 10 ? Math.sign(delta) : 0;
                settling = true;
                root.screenState.dashboardTab = Math.max(0, Math.min(currentIndex + step, repeater.count - 1));
                Qt.callLater(selectPage);
            }
            onMovementEnded: {
                if (!dragging && !slide.running && root.panelOpen && currentItem && Math.abs(contentX - currentItem.x) > 0.5) {
                    settling = true;
                    Qt.callLater(selectPage);
                }
            }

            RowLayout {
                id: row

                Repeater {
                    id: repeater

                    model: ScriptModel {
                        values: root.dashboardTabs
                    }

                    onCountChanged: Qt.callLater(view.selectPage)

                    delegate: Item {
                        id: slot
                        required property int index
                        required property var modelData

                        // Geometry of an offscreen slot must not depend on its Loader.
                        // Otherwise unloading it changes the viewport that activated it.
                        readonly property bool selected: index === view.currentIndex
                        property real reservedWidth: modelData.iconName === "queue_music" ? Tokens.sizes.dashboard.mediaTabWidth : 840
                        Layout.alignment: Qt.AlignTop
                        enabled: selected && root.panelOpen && !slide.running && !view.dragging
                        onXChanged: {
                            if (selected && !view.moving && !slide.running)
                                view.contentX = x;
                        }
                        implicitWidth: selected && pane.implicitWidth > 0 ? pane.implicitWidth : reservedWidth
                        implicitHeight: pane.implicitHeight
                        onImplicitWidthChanged: {
                            if (selected && implicitWidth > 0)
                                reservedWidth = implicitWidth;
                        }

                        Loader {
                            id: pane
                            active: slot.selected || slot.index === view.outgoing || ((view.dragging || view.settling)
                                && slot.x < view.contentX + view.width && slot.x + slot.reservedWidth > view.contentX)
                            sourceComponent: slot.modelData.component
                        }
                    }
                }
            }

            Component {
                id: dashComponent

                Dash {
                    selected: root.panelOpen && root.currentPanel === "dashboard"
                    tabs: root.dashboardTabs
                    screenState: root.screenState
                    facePicker: root.facePicker
                    onEditingRequested: root.editingRequested()
                }
            }

            Component {
                id: mediaComponent

                Media {
                    selected: root.panelOpen && root.currentPanel === "queue_music"
                    screenState: root.screenState
                }
            }

            Component {
                id: performanceComponent

                Performance {
                    selected: root.panelOpen && root.currentPanel === "speed"
                    availableHeight: Math.max(260, (root.screenState?.modelData?.height || 900) - tabs.implicitHeight - Tokens.padding.large * 4 - 88)
                    onConfigure: tabs.configurePanel()
                }
            }

            Component {
                id: weatherComponent

                WeatherTab {}
            }
        }
    }

    Behavior on implicitWidth {
        enabled: root.panelOpen && Motion.transition === "slide"
        Anim { type: Anim.DefaultEffects }
    }

    Behavior on implicitHeight {
        enabled: root.panelOpen && Motion.transition === "slide"
        Anim { type: Anim.DefaultEffects }
    }
}

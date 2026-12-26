pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.services

LazyListView {
    id: root

    property string filterApp: ""
    required property Props props
    required property Flickable container
    required property ScreenState screenState

    anchors.left: parent?.left
    anchors.right: parent?.right
    implicitHeight: contentHeight

    spacing: Tokens.spacing.small
    readyDelay: 1
    cacheBuffer: 400
    asynchronous: true

    onViewportAdjustNeeded: d => {
        const target = Math.max(0, (contentYAnim.running ? contentYAnim.to : container.contentY) + d);
        contentYAnim.stop();
        if (Motion.reduced || container.dragging || container.flicking) {
            container.contentY = target;
            return;
        }
        contentYAnim.to = target;
        contentYAnim.start();
    }

    useCustomViewport: true
    viewport: Qt.rect(0, container.contentY, width, container.height)

    removeDuration: Motion.duration(Tokens.anim.durations.normal)

    // Build one shared index instead of scanning the entire history per card.
    readonly property var byApp: {
        const map = new Map();
        for (const n of Notifs.list) {
            if (!map.has(n.appName))
                map.set(n.appName, []);
            map.get(n.appName).push(n);
        }
        return map;
    }

    model: ScriptModel {
        values: {
            const map = new Map();
            for (const n of Notifs.notClosed)
                map.set(n.appName, null);
            for (const app of root.byApp.keys())
                map.set(app, null);
            return root.filterApp ? [...map.keys()].filter(name => name === root.filterApp) : [...map.keys()];
        }
    }

    delegate: Component {
        MouseArea {
            id: notif

            required property int index
            required property string modelData

            readonly property bool closed: notifInner.notifCount === 0
            property int startY
            property bool swiped

            function closeAll(): void {
                if (!closed)
                    Notifs.clearSnapshot(root.byApp.get(modelData) ?? []);
                x = 0;
            }

            LazyListView.trackViewport: !notifInner.expanded && notifInner.nonAnimHeight < notifInner.implicitHeight
            LazyListView.preferredHeight: closed ? 0 : notifInner.nonAnimHeight
            LazyListView.visibleHeight: notifInner.implicitHeight
            implicitHeight: notifInner.implicitHeight

            opacity: LazyListView.removing || closed || LazyListView.adding ? 0 : 1
            scale: LazyListView.removing || closed || LazyListView.adding ? 1 - Motion.distance(0.06) : 1

            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : undefined
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            preventStealing: true
            enabled: !closed

            drag.target: this
            drag.axis: Drag.XAxis
            drag.onActiveChanged: if (drag.active) swiped = true

            onPressed: event => {
                startY = event.y;
                swiped = false;
                if (event.button === Qt.RightButton)
                    notifInner.toggleExpand(!notifInner.expanded);
                else if (event.button === Qt.MiddleButton)
                    closeAll();
            }
            onPositionChanged: event => {
                if (pressed) {
                    const diffY = event.y - startY;
                    if (Math.abs(diffY) > Config.notifs.expandThreshold)
                        notifInner.toggleExpand(diffY > 0);
                }
            }
            onCanceled: x = 0
            onReleased: event => {
                if (event.button !== Qt.LeftButton || !swiped || Math.abs(x) < width * Config.notifs.clearThreshold)
                    x = 0;
                else
                    closeAll();
            }

            NotifGroup {
                id: notifInner

                modelData: notif.modelData
                notifs: root.byApp.get(notif.modelData) ?? []
                onDismissGroup: notif.closeAll()
                props: root.props
                container: root.container
                screenState: root.screenState
            }

            Behavior on y {
                enabled: notif.LazyListView.ready && !Motion.reduced

                Anim {}
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on scale {
                Anim {}
            }

            Behavior on x {
                enabled: !notif.pressed && !Motion.reduced
                Anim {}
            }
        }
    }

    Anim {
        id: contentYAnim

        target: root.container
        property: "contentY"
    }
}

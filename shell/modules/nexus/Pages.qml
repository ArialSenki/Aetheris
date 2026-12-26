import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus

Item {
    id: root

    required property NexusState nState

    property int lastPageIdx: 5
    property int animOff
    property Item currentItem
    property int loadId: 0
    property bool leaving: false

    function loadSelected(): void {
        lastPageIdx = nState.currentPageIdx;
        loadPage(lastPageIdx);
        leaving = false;
    }

    function loadPage(idx: int): void {
        const request = ++loadId;
        if (currentItem) {
            currentItem.visible = false;
            currentItem.destroy();
            currentItem = null;
        }

        const comp = PageCompRegistry.pageComps[idx] ?? PageCompRegistry.placeholderComp;
        const incubator = comp.incubateObject(container, {
            nState
        });

        const attach = () => {
            // A second navigation can finish while this component is incubating.
            if (request !== root.loadId || idx !== nState.currentPageIdx) {
                incubator.object.destroy();
                return;
            }
            incubator.object.anchors.fill = container;
            currentItem = incubator.object;
        };

        const completed = status => {
            if (status === Component.Ready)
                attach();
            else if (status === Component.Error && request === root.loadId && idx === nState.currentPageIdx) {
                currentItem = PageCompRegistry.placeholderComp.createObject(container, { nState });
                currentItem.anchors.fill = container;
            }
        };
        if (incubator.status === Component.Loading)
            incubator.onStatusChanged = completed;
        else
            completed(incubator.status);
    }

    Item {
        id: container

        objectName: "PageContainer"
        anchors.fill: parent
        enabled: !root.leaving && opacity > 0
        layer.enabled: opacity > 0 && opacity < 1
        Component.onCompleted: {
            root.lastPageIdx = root.nState.currentPageIdx;
            root.loadPage(root.lastPageIdx);
        }
    }

    Connections {
        function onCurrentPageIdxChanged(): void {
            if (root.loadId === 0)
                return;
            // While the old page fades, only the last requested destination
            // should be created. Completing the entire sequence here used to
            // instantiate the same destination twice on rapid navigation.
            if (root.leaving)
                return;
            switchAnim.complete();
            root.leaving = true;
            if (Motion.transition === "none") {
                // Coalesce a burst of keyboard/page changes in this event turn.
                container.opacity = 1;
                container.anchors.topMargin = 0;
                container.anchors.bottomMargin = 0;
                Qt.callLater(root.loadSelected);
                return;
            }
            root.animOff = Motion.distance(root.Tokens.padding.extraLarge) * (PageRegistry.order.indexOf(root.nState.currentPageIdx) > PageRegistry.order.indexOf(root.lastPageIdx) ? 1 : -1);
            switchAnim.start();
        }

        function onSectionReselected(): void {
            if (root.currentItem?.loadFailed)
                root.loadPage(root.nState.currentPageIdx);
        }
        target: root.nState
    }

    SequentialAnimation {
        id: switchAnim

        Anim {
            target: container
            property: "opacity"
            to: 0
            type: Anim.FastEffects
        }
        ScriptAction {
            script: root.loadSelected()
        }
        PropertyAction {
            target: container.anchors
            property: "topMargin"
            value: root.animOff
        }
        PropertyAction {
            target: container.anchors
            property: "bottomMargin"
            value: -root.animOff
        }
        ParallelAnimation {
            Anim {
                target: container
                property: "opacity"
                from: 0
                to: 1
                type: Anim.SlowEffects
            }
            Anim {
                target: container.anchors
                properties: "topMargin,bottomMargin"
                to: 0
                type: Anim.SlowEffects
            }
        }
    }
}

import QtQuick
import QtQuick.Controls
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus

StackView {
    id: root

    required property NexusState nState
    default property list<Component> pages
    property int sectionIndex: -1
    readonly property int animMovement: Motion.distance(Tokens.padding.extraExtraLarge)
    readonly property bool instant: Motion.transition === "none"

    function revealCurrent(): void {
        // A previous animated push may have left this item at opacity 0.
        if (currentItem) {
            currentItem.x = 0;
            currentItem.opacity = 1;
        }
    }

    function openSubPage(idx: int, immediate: bool): void {
        const page = pages[idx];
        if (page) {
            push(page, {
                nState
            }, immediate || instant ? StackView.Immediate : StackView.PushTransition);
        } else {
            console.warn(logCat, "Attempted to open invalid sub-page index", idx);
            nState.closeSubPage();
        }
    }

    clip: busy

    Component.onCompleted: {
        sectionIndex = nState.currentPageIdx;
        openSubPage(0, true);
        for (const page of nState.subPageIdxStack)
            openSubPage(page, true);
    }

    pushEnter: Transition {
        SequentialAnimation {
            PropertyAction {
                property: "opacity"
                value: 0
            }
            PauseAnimation {
                duration: Motion.duration(Tokens.anim.durations.expressiveFastEffects)
            }
            ParallelAnimation {
                Anim {
                    property: "opacity"
                    to: 1
                    type: Anim.DefaultEffects
                }
                Anim {
                    property: "x"
                    from: root.animMovement
                    to: 0
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    pushExit: Transition {
        Anim {
            property: "opacity"
            to: 0
            type: Anim.FastEffects
        }
    }

    popEnter: Transition {
        SequentialAnimation {
            PropertyAction {
                property: "opacity"
                value: 0
            }
            PauseAnimation {
                duration: Motion.duration(Tokens.anim.durations.expressiveFastEffects)
            }
            ParallelAnimation {
                Anim {
                    property: "opacity"
                    to: 1
                    type: Anim.DefaultEffects
                }
                Anim {
                    property: "x"
                    from: -root.animMovement
                    to: 0
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    popExit: Transition {
        Anim {
            property: "opacity"
            to: 0
            type: Anim.FastEffects
        }
    }

    LoggingCategory {
        id: logCat

        name: "caelestia.nexus"
        defaultLogLevel: LoggingCategory.Info
    }

    Connections {
        enabled: root.sectionIndex === root.nState.currentPageIdx
        function onSubPageOpened(idx: int): void {
            root.openSubPage(idx, false);
        }

        function onSectionReselected(): void {
            if (root.depth > 1) {
                root.pop(null, root.instant ? StackView.Immediate : StackView.PopTransition);
                if (root.instant) root.revealCurrent();
            }
            const view = root.currentItem?.flickable;
            if (view) {
                view.cancelFlick();
                view.contentY = -view.topMargin;
            }
        }

        function onSubPageClosed(): void {
            if (root.depth < root.nState.subPageIdxStack.length) {
                console.log(logCat, "Attempted to close page while depth < stack depth. Ignoring.");
                return;
            }
            if (root.depth <= 1)
                return;
            if (root.instant) {
                root.pop(StackView.Immediate);
                root.revealCurrent();
            } else {
                root.pop();
            }
        }

        target: root.nState
    }
}

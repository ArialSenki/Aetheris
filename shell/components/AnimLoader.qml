import QtQuick
import qs.services

Loader {
    id: root

    property Component sourceComp
    property bool isComplete
    property int outAnimType: Anim.FastEffects
    property int inAnimType: Anim.DefaultEffects

    readonly property bool animateChange: active && visible && Motion.transition !== "none"
    asynchronous: true
    Component.onCompleted: {
        isComplete = true;
        sourceComponent = sourceComp;
    }
    onSourceCompChanged: {
        if (isComplete) Qt.callLater(applySource);
    }
    function applySource(): void {
        if (sourceComponent === sourceComp && !anim.running) return;
        if (animateChange && sourceComponent !== sourceComp) {
            anim.restart();
        } else {
            anim.stop();
            sourceComponent = sourceComp;
            opacity = 1;
        }
    }

    onAnimateChangeChanged: if (!animateChange && anim.running) applySource()

    SequentialAnimation {
        id: anim

        running: false

        Anim {
            target: root
            property: "opacity"
            to: 0
            type: root.outAnimType
        }
        ScriptAction {
            script: root.sourceComponent = root.sourceComp
        }
        Anim {
            target: root
            property: "opacity"
            to: 1
            type: root.inAnimType
        }
    }
}

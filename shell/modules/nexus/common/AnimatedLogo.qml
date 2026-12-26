import QtQuick
import qs.components
import qs.services
import qs.utils

Logo {
    id: root

    interactive: true
    activated: hover.hovered
    HoverHandler { id: hover }

    implicitWidth: 100
    implicitHeight: 100
    property bool skipIntroAnimation: false
    readonly property bool presented: visible && width > 0 && height > 0 && !!Window.window?.visible
    readonly property bool animate: presented && !skipIntroAnimation && Motion.transition !== "none" && !Motion.gameReduced
    signal animationCompleted

    // StackView creates the page before its width is assigned. Wait for
    // layout and coalesce the show, resize and selection signals.
    function showMark(): void {
        if (!presented)
            return;
        if (!animate) {
            reveal = 1;
            animationCompleted();
            return;
        }
        if (intro.running || orbitProgress > 0)
            return;
        intro.start();
        playOrbit();
    }

    Component.onCompleted: Qt.callLater(showMark)
    onPresentedChanged: if (presented) Qt.callLater(showMark)
    onAnimateChanged: if (!animate && intro.running) intro.complete()
    Connections {
        target: SysInfo
        function onLogoChoiceChanged(): void { Qt.callLater(root.showMark); }
    }

    NumberAnimation {
        id: intro
        target: root
        property: "reveal"
        from: 0
        to: 1
        duration: Motion.ms(Motion.reduced ? 215 : 480)
        easing.type: Easing.InOutSine
        onFinished: root.animationCompleted()
    }
}

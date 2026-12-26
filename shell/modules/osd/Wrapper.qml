pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property bool sidebarOrSessionVisible

    property bool hovered
    readonly property Brightness.Monitor monitor: Brightness.getMonitorForScreen(root.screen) ?? null
    readonly property bool shouldBeActive: !!screen && !!screenState?.osd && Config.osd.enabled && !(screenState.utilities && Config.utilities.enabled)
    property real reveal: shouldBeActive ? 1 : 0
    // Keep the grab region closed when hidden, even in fade-only profiles.
    readonly property real offsetScale: opacity <= 0 ? 1 : Motion.distance(1 - opacity)
    property real sidebarOffset: sidebarOrSessionVisible ? 12 : 0

    readonly property real volume: Audio.volume
    readonly property bool muted: Audio.muted
    readonly property real sourceVolume: Audio.sourceVolume
    readonly property bool sourceMuted: Audio.sourceMuted
    readonly property real brightness: monitor?.brightness ?? 0
    readonly property bool microphoneVisible: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !monitor || !screenState?.session)

    function show(): void {
        if (!screen || !screenState || !Config.osd.enabled || (screenState.utilities && Config.utilities.enabled))
            return;
        screenState.osd = true;
        if (!holding)
            timer.restart();
    }

    onScreenStateChanged: {
        timer.stop();
        hovered = false;
    }
    readonly property bool holding: hovered || !!(content.item as Content)?.interacting
    onShouldBeActiveChanged: if (!shouldBeActive) timer.stop()
    onHoldingChanged: {
        if (holding)
            timer.stop();
        else if (shouldBeActive)
            timer.restart();
    }

    visible: !!screen && !!screenState && reveal > 0
    anchors.rightMargin: (-implicitWidth - 5 - sidebarOffset) * offsetScale
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    opacity: Math.max(0, Math.min(1, reveal))

    Behavior on reveal {
        enabled: !!root.screenState && Motion.transition !== "none"
        Anim { type: root.shouldBeActive && !Motion.reduced ? Anim.DefaultSpatial : Anim.FastEffects }
    }

    Connections {
        target: Audio
        enabled: !!root.screenState && !!root.screen && root.Config.osd.enabled
        function onMutedChanged(): void { root.show(); }
        function onVolumeChanged(): void { root.show(); }
        function onSourceMutedChanged(): void {
            if (root.microphoneVisible && Audio.source?.audio)
                root.show();
        }
        function onSourceVolumeChanged(): void {
            if (root.microphoneVisible && Audio.source?.audio)
                root.show();
        }
    }

    Connections {
        target: root.monitor
        enabled: !!root.screenState && !!root.screen && root.Config.osd.enabled && root.Config.osd.enableBrightness
        function onBrightnessChanged(): void { root.show(); }
    }

    Timer {
        id: timer

        interval: Math.max(100, root.Config.osd.hideDelay)
        onTriggered: {
            if (root.screenState && !root.holding)
                root.screenState.osd = false;
        }
    }

    Loader {
        id: content

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left

        asynchronous: true
        enabled: root.shouldBeActive
        active: !!root.screen && !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            monitor: root.monitor
            screenState: root.screenState
            volume: root.volume
            muted: root.muted
            sourceVolume: root.sourceVolume
            sourceMuted: root.sourceMuted
            brightness: root.brightness
        }
    }
}

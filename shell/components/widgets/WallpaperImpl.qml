pragma ComponentBehavior: Bound
import QtQuick
import Caelestia
import Caelestia.Config
import Caelestia.Multimedia
import Caelestia.Shaders
import Caelestia.State
import qs.services

Item {
    id: root

    readonly property transitionShader shader: {
        CUtils.dependency(Config.background.wallpaperTransition);
        let transition = CUtils.enumToString(Config.background, "wallpaperTransition");
        if (!transition)
            return Shaders.crossfade;

        transition = transition[0].toLowerCase() + transition.slice(1);
        return Shaders[transition] ?? Shaders.crossfade;
    }

    property string source: Wallpapers.current
    property bool playing: true
    property bool initialized: false
    property bool switching: false
    readonly property bool instant: GameLoad.conserve || Motion.transition === "none"

    function direct() {
        switching = false;
        live.source = source;
    }

    onInstantChanged: if (initialized && instant) direct()
    onSourceChanged: {
        if (!initialized) return;
        if (!live.source || instant || !live.ready) {
            direct();
            return;
        }
        if (switching) effect.item?.capture();
        else switching = true;
    }
    Component.onCompleted: {
        live.source = source;
        initialized = true;
    }

    Visual {
        id: live
        anchors.fill: parent
        playing: PersistentState.wallpaperPlaying && root.playing
        unloadDelay: 10000
        animate: false
        layer.enabled: root.switching
        onReadyChanged: if (ready && source === root.source) effect.item?.start()
    }

    // Only keep snapshots and the shader alive during an actual transition.
    // Once the animation ends the live image is drawn directly on each output.
    Loader {
        id: effect
        anchors.fill: parent
        active: root.switching
        onLoaded: item.capture()
        sourceComponent: Item {
            id: frames
            property real progress: 1
            property ShaderEffectSource previous: first
            property bool waiting: false

            function capture() {
                if (waiting) return;
                animation.stop();
                waiting = true;
                const next = previous === first ? second : first;
                next.sourceItem = progress < 1 ? shaderView.item : live;
                next.visible = true;
                next.scheduleUpdate();
            }

            function commit(snapshot) {
                if (!root.switching || !waiting) return;
                waiting = false;
                snapshot.visible = false;
                previous = snapshot;
                progress = 0;
                live.source = root.source;
                if (live.ready) start();
            }

            function start() {
                if (progress === 0 && !waiting && !animation.running) animation.start();
            }

            NumberAnimation on progress {
                id: animation
                running: false
                duration: root.shader.duration * Tokens.anim.durations.scale
                easing: root.shader.easing
                to: 1
                onFinished: root.switching = false
            }

            component Snapshot: ShaderEffectSource {
                anchors.fill: parent
                live: false
                visible: false
                onScheduledUpdateCompleted: frames.commit(this)
            }
            Snapshot { id: first }
            Snapshot { id: second }

            Loader {
                id: shaderView
                anchors.fill: parent
                active: frames.progress < 1
                sourceComponent: ShaderEffect {
                    property Item from: frames.previous
                    property Item to: live
                    property real progress: frames.progress
                    vertexShader: Shaders.passthrough
                    fragmentShader: root.shader.url
                }
            }

            // An unsupported or removed file must not pin the old frame.
            Timer { interval: 8000; running: true; onTriggered: root.direct() }
        }
    }
}

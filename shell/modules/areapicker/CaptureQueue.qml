pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Services
import Caelestia.State
import qs.services

Singleton {
    id: root

    // Only one user-initiated operation can be pending across all outputs.
    property ShellScreen display
    property int remaining
    property bool selecting
    property bool locking
    property bool video
    property bool region
    property bool sound
    property bool edit
    property bool frozen
    property int videoDelay
    property string geometry
    signal pickVideo()
    readonly property bool blocked: locking || SessionManager.locked || RuntimeState.gameMode
    // Timer.running can still be true inside onTriggered, even after stop().
    // Hand ownership to the picker synchronously by releasing display first.
    readonly property bool pending: !!display
    signal pick(bool freeze, bool copy, string output)

    function cancel(): void {
        countdown.stop();
        settle.stop();
        display = null;
        remaining = 0;
        geometry = "";
    }

    function available(screen: ShellScreen): bool {
        return !blocked && !!screen && Screens.screens.includes(screen);
    }

    function request(screen: ShellScreen, delay: int, record: bool, area: bool, audio: bool, annotate: bool, freeze: bool): bool {
        if (pending || selecting || !available(screen) || ![0, 3, 5, 10].includes(delay) ||
                (record && (Recorder.busy || Recorder.running)))
            return false;
        display = screen;
        // Select the region before timing a video. No external picker should
        // keep a keyboard grab through a screen lock or screen removal.
        videoDelay = record && area ? delay : 0;
        remaining = record && area ? 0 : delay;
        video = record;
        region = area;
        sound = audio;
        edit = annotate;
        frozen = freeze;
        if (remaining) countdown.restart();
        else settle.restart();
        return true;
    }

    function confirmRegion(screen: ShellScreen, rect: rect): bool {
        if (!selecting || !video || !region || !available(screen) || pending ||
                Recorder.busy || Recorder.running || rect.width < 2 || rect.height < 2 ||
                rect.x < 0 || rect.y < 0 || rect.x + rect.width > screen.width || rect.y + rect.height > screen.height)
            return false;
        display = screen;
        remaining = videoDelay;
        geometry = rect.width + "x" + rect.height + "+" + (screen.x + rect.x) + "+" + (screen.y + rect.y);
        if (remaining) countdown.restart();
        else settle.restart();
        return true;
    }

    function execute(): void {
        const output = display;
        if (!available(output) || selecting) {
            cancel();
            return;
        }
        const target = output.name;
        const bounds = geometry;
        cancel();
        if (video && region && !bounds) {
            pickVideo();
        } else if (video) {
            const args = region ? ["--region", bounds] : ["--monitor", target];
            if (sound) args.push("-s");
            Recorder.start(args);
        } else {
            pick(frozen && region, !edit, region ? "" : target);
        }
    }

    onBlockedChanged: if (blocked) cancel()
    onDisplayChanged: if (!display && (countdown.running || settle.running)) cancel()
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.locking = true; root.cancel(); }
        function onLockedChanged(): void { if (!SessionManager.locked) root.locking = false; }
    }
    Timer {
        id: countdown
        repeat: true
        interval: 1000
        onTriggered: {
            if (!root.available(root.display)) root.cancel();
            else if (--root.remaining <= 0) {
                stop();
                settle.restart();
            }
        }
    }
    Timer {
        id: settle
        // Hide the panel and the countdown before requesting the first frame.
        interval: Math.max(120, Motion.ms(210))
        onTriggered: root.execute()
    }
}

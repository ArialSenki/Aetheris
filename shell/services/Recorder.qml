pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Services
import qs.services
import qs.utils

Singleton {
    id: root

    property bool running
    property bool paused
    property real elapsed
    property string source
    property bool sound
    property int refCount: 0
    property bool stopping
    property bool locking
    readonly property bool busy: action.running
    readonly property bool blocked: locking || SessionManager.locked

    function start(extraArgs = []): void {
        if (running || busy || blocked) return;
        action.exec(["aetheris", "record", "--start", ...extraArgs]);
    }

    function stop(): void {
        if (!busy) action.exec(["aetheris", "record", "--stop"]);
    }

    function togglePause(): void {
        if (running && !busy && !blocked) action.exec(["aetheris", "record", "-p"]);
    }

    function secure(): void {
        if (locking) return;
        locking = true;
        // The CLI verifies ownership and never turns a stale Stop into Start.
        if (busy) stopping = true;
        else stop();
    }

    function refresh(): void {
        if (!busy && !query.running) query.running = true;
    }

    Component.onCompleted: refresh()
    onRefCountChanged: if (refCount > 0) refresh()

    Connections {
        target: SessionManager
        function onLockRequested(): void { root.secure(); }
        function onLockedChanged(): void {
            if (SessionManager.locked) {
                if (!root.locking) root.secure();
            } else root.locking = false;
        }
    }

    Process {
        id: query
        command: ["aetheris", "record", "--status"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim() || root.busy) return;
                try {
                    const state = JSON.parse(text);
                    root.running = state.running === true;
                    root.paused = root.running && state.paused === true;
                    root.elapsed = Math.max(0, Number(state.elapsed) || 0);
                    root.source = state.source || "";
                    root.sound = state.sound === true;
                } catch (_) {
                    // Ignore incomplete output during a CLI update.
                }
            }
        }
    }

    Process {
        id: action
        onExited: {
            if (root.stopping) {
                root.stopping = false;
                Qt.callLater(root.stop);
            } else Qt.callLater(root.refresh);
        }
    }

    FileView {
        path: Paths.state + "/record/session.json"
        watchChanges: true
        printErrors: false
        onFileChanged: root.refresh()
    }

    // Reconcile after an external stop or process crash while the panel is open.
    Timer {
        interval: 4000
        running: root.refCount > 0 && !root.busy && !root.blocked
        repeat: true
        onTriggered: root.refresh()
    }

    Connections {
        enabled: root.running && !root.paused && root.refCount > 0
        target: Time
        function onSecondsChanged(): void { root.elapsed++; }
    }
}

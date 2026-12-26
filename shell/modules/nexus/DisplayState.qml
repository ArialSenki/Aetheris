pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Owned by the shell, so navigating away cannot interrupt a preview or
// restart its deadline. The independent Python watchdog still owns rollback.
Singleton {
    id: root

    readonly property bool available: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    readonly property string backend: "@AETHERIS@/lib/mantenimiento/display.py"
    property var snapshot: null
    property string signature
    property double checkedAt: 0
    property double deadline: 0
    property int secondsLeft: 0
    property bool reread: false
    property bool settling: false
    readonly property bool running: action.running || settling
    readonly property bool reading: reader.running

    signal identify()
    signal feedback(string text, bool failed)
    signal updated(var data, bool afterAction)

    function refresh(force = false) {
        if (!available || (!force && Date.now() - checkedAt < 2000))
            return;
        if (reader.running || action.running) {
            reread = force || reread;
            return;
        }
        reread = false;
        reader.running = true;
    }

    function request(args) {
        if (!available || running)
            return;
        action.command = ["/usr/bin/python", "-I", backend, ...args];
        action.running = true;
    }

    function receive(data) {
        const afterAction = settling;
        settling = false;
        if (!Array.isArray(data?.monitors)) {
            feedback(data?.error || "No se pudo leer la configuración de pantalla.", true);
            return;
        }
        checkedAt = Date.now();
        const key = JSON.stringify([data.monitors, data.primary, data.testing]);
        const next = Math.max(0, data.left || 0);
        const until = checkedAt + next * 1000;
        deadline = next ? (deadline && secondsLeft ? Math.min(until, deadline) : until) : 0;
        secondsLeft = next ? Math.max(0, Math.ceil((deadline - checkedAt) / 1000)) : 0;
        if (signature === key && !afterAction)
            return;
        signature = key;
        snapshot = data;
        updated(data, afterAction);
    }

    Process {
        id: reader
        command: ["/usr/bin/python", "-I", root.backend, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                // A background read that predates a command must never undo it.
                if (action.running || root.reread)
                    return;
                let data;
                try { data = JSON.parse(text); } catch (e) { data = null; }
                root.receive(data);
            }
        }
        onExited: if (root.reread && !action.running) debounce.restart()
    }
    Process {
        id: action
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try { data = JSON.parse(text); }
                catch (e) { data = {error: "No se pudo comprobar el cambio de pantalla."}; }
                root.feedback(data.error || data.message || "", !!data.error);
                root.settling = !data.error || action.command[3] !== "test";
                root.reread = true;
            }
        }
        onExited: debounce.restart()
    }
    Timer {
        id: debounce
        interval: 120
        onTriggered: root.refresh(true)
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.secondsLeft > 0
        onTriggered: {
            root.secondsLeft = Math.max(0, Math.min(root.secondsLeft - 1, Math.ceil((root.deadline - Date.now()) / 1000)));
            if (!root.secondsLeft) {
                root.settling = true;
                debounce.restart();
            }
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { debounce.restart(); }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event: HyprlandEvent): void {
            if (["configreloaded", "monitoradded", "monitorremoved", "monitorlayoutchanged"].includes(event.name))
                debounce.restart();
        }
    }
}

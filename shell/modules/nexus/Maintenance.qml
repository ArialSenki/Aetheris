pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string backend: "@AETHERIS@/lib/mantenimiento/gestion"
    readonly property string folder: home + "/.local/state/aetheris-respaldo"
    property var data: ({})
    property double lastCheck: 0
    function refresh() {
        if (!busy && (!lastCheck || Date.now() - lastCheck > 3000))
            run("estado");
    }
    property string message
    property string action
    property bool failed: false
    property var job: ({})
    property string sentToken
    readonly property bool updating: job.status === "running" || job.status === "question"
    readonly property bool busy: process.running || updating
    readonly property bool responding: process.running || sentToken === job.token
    readonly property var history: data.history || []
    readonly property var packages: data.query?.packages ?? []
    readonly property bool checked: !!data.query?.date
    readonly property bool review: !!data.pending || !!data.health?.startsWith("Revisión")
    function run(mode, arg) {
        if (process.running || (updating && mode !== "responder"))
            return;
        action = mode;
        if (mode !== "estado") {
            failed = false;
            message = "";
        }
        process.command = arg ? [backend, mode, arg] : [backend, mode];
        process.running = true;
    }
    function openFolder(id) {
        Quickshell.execDetached(["xdg-open", folder + (id ? "/" + id : "")]);
    }
    function respond(accept) {
        if (responding || job.status !== "question")
            return;
        sentToken = job.token;
        run("responder", job.token + (accept ? ":yes" : ":no"));
    }
    Timer {
        interval: root.job.status === "question" && !root.responding ? 6000 : 1100
        repeat: true
        running: root.updating
        onTriggered: if (!progress.running && !process.running) progress.running = true
    }
    Process {
        id: progress
        command: [root.backend, "progreso"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (process.running)
                    return;
                try {
                    const next = JSON.parse(text);
                    if (next.status !== "question" || root.job.token !== next.token)
                        root.job = next;
                    if (!root.updating)
                        root.run("estado");
                } catch (e) {
                    root.failed = true;
                    root.sentToken = "";
                    root.message = "No se pudo leer el progreso. Se volverá a intentar.";
                }
            }
        }
    }
    Process {
        id: process
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (reply.data) {
                        root.lastCheck = Date.now();
                        root.data = reply.data;
                        const next = reply.data.job || {};
                        if (next.status !== "question" || root.job.token !== next.token)
                            root.job = next;
                    }
                    if (reply.error)
                        root.sentToken = "";
                    if (reply.error || root.action !== "estado" || root.failed) {
                        root.failed = !!reply.error;
                        root.message = reply.error || reply.message || "";
                    }
                } catch (e) {
                    root.failed = true;
                    root.sentToken = "";
                    root.message = "No se pudo leer el estado. Vuelve a intentarlo.";
                }
                clearNotice.restart();
            }
        }
    }
    Timer {
        id: clearNotice
        interval: 10000
        onTriggered: {
            if (!root.failed)
                root.message = "";
        }
    }
}

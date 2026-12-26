pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Services
import Caelestia.Config
import qs.services

Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property var positions: ({})
    property var handles: []
    property bool locking: false
    property bool paused: false

    function update(message: string): void {
        if (message.trim()==="-") {
            paused = true;
            return;
        }
        const items = {};
        for (const line of message.trim().split("\n")) {
            const parts = line.split(" ");
            if (parts.length!==6 || !/^[0-9a-f]{1,16}$/i.test(parts[1])) continue;
            const output = Quickshell.screens.find(s => s.name===parts[0]);
            if (!output) continue;
            const [x,y,w,h] = parts.slice(2).map(Number);
            if (![x,y,w,h].every(Number.isInteger) || x<0 || y<0 || w<42 || w>108 ||
                    h!==10 || x+w>output.width || y+h>output.height) continue;
            items[parts[0]+"/"+parts[1]] = {output:output, x:x, y:y, w:w, h:h};
        }
        const keys = Object.keys(items);
        positions = items;
        if (keys.length!==handles.length || keys.some((key,i) => key!==handles[i])) handles = keys;
        paused = false;
    }

    function regions(line: string): void {
        // Only geometry and compositor IDs may enter a dispatcher. Never
        // supply titles, paths or accessibility strings to the Lua evaluator.
        const value = line.trim();
        if (value.length > 6400 || (value !== "-" && !/^[0-9a-fA-F |]+$/.test(value))) return;
        Hypr.extras.batchMessage(['eval aetheris_barras("' + value + '")']);
    }
    Process {
        id: worker
        command: ["/usr/bin/python", "-I", "@AETHERIS@/lib/mantenimiento/barras.py"]
        running: !!root.session && !root.locking && !SessionManager.locked
        stdout: SplitParser {
            onRead: line => {
                if (!root.locking && !SessionManager.locked) root.regions(line)
            }
        }
        onExited: root.regions("-")
    }

    FileView {
        id: source
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-agarres-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.update(text())
        onLoadFailed: root.update("")
    }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.locking = true; }
        function onLockedChanged(): void { if (!SessionManager.locked) root.locking = false; }
    }
    // QScreen can finish a scale change after the compositor has
    // published the new rectangles, without adding/removing any screen.
    readonly property var outputSizes: Quickshell.screens.map(s => [s.name, s.width, s.height])
    onOutputSizesChanged: Qt.callLater(applyLayout)
    function applyLayout(): void {
        if (root.session)
            root.update(source.text())
    }
    Variants {
        model: root.locking || SessionManager.locked ? [] : root.handles
        PanelWindow {
            id: handle
            required property string modelData
            readonly property var pos: root.positions[modelData]
            screen: pos?.output ?? null
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "aetheris-agarre"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.left: true
            margins.top: pos?.y ?? 0
            margins.left: pos?.x ?? 0
            implicitWidth: pos?.w ?? 1
            implicitHeight: pos?.h ?? 1
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(42, parent.width*.44)
                height: 2
                radius: 1
                color: Qt.alpha(Colours.palette.m3primary,.8)
                opacity: root.paused || !handle.pos ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: root.paused ? 0 : Motion.ms(85) } }
            }
        }
    }
}

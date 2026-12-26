pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Services
import qs.services

Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property var controls: ({})
    property var keys: []
    property bool locking: false
    readonly property bool blocked: locking || SessionManager.locked

    function update(message: string): void {
        const data = {};
        for (const row of message.trim().split("\n")) {
            const parts = row.split(" ");
            if ((parts.length!==9 && parts.length!==10) || !/^[0-9a-f]{1,16}$/i.test(parts[1])) continue;
            const output = Quickshell.screens.find(s => s.name===parts[0]);
            const [pid,x,y,w,h,shown,max,style=0] = parts.slice(2).map(Number);
            if (!output || ![pid,x,y,w,h,shown,max,style].every(Number.isInteger) || pid<=0 || pid>2147483647
                || x<0 || y<0 || x+w>output.width || y+h>output.height || w!==(style===0 ? 102 : 96) || h<16 || h>36
                || ![0,1].includes(shown) || ![0,1].includes(max) || style<0 || style>2) continue;
            data[parts[0]+"/"+parts[1]] = {output:output, id:parts[1], pid:pid, x:x, y:y, w:w, h:h, fixed:shown===1, maximized:max===1, style:style};
        }
        const items = Object.keys(data);
        controls = data;
        if (items.length!==keys.length || items.some((key,i) => key!==keys[i])) keys = items;
    }
    function run(row: var, operation: string): void {
        if (blocked || !row || !["min","max","close"].includes(operation)) return;
        Hypr.extras.batchMessage(['eval aetheris_control("' + row.id + '",' + row.pid + ',"' + operation + '")']);
    }
    FileView {
        id: file
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-controles-" + root.session : ""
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
            root.update(file.text())
    }
    Variants {
        model: root.blocked ? [] : root.keys
        PanelWindow {
            id: surface
            required property string modelData
            readonly property var location: root.controls[modelData]
            // The close request can outlive the last frame of a Wine window.
            // Hide both pixels and input immediately. Re-enable only if the
            // same client still exists (e.g. cancelling a confirmation).
            visible: !!location && !closing.running
            Timer { id: closing; interval: 1250 }
            screen: location?.output ?? null
            color: "transparent"
            mask: Region {
                item: buttons.hitArea
                topRightRadius: buttons.flushRight && buttons.expanded ? 15 : 0
                bottomLeftRadius: !buttons.fixedRow && buttons.expanded ? 15 : 0
            }
            WlrLayershell.namespace: "aetheris-controles"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.left: true
            margins.top: location?.y ?? 0
            margins.left: location?.x ?? 0
            implicitWidth: location?.w ?? 1
            implicitHeight: location?.h ?? 1
            WindowButtons {
                id: buttons
                anchors.fill: parent
                fixedRow: surface.location?.fixed ?? false
                maximized: surface.location?.maximized ?? false
                compact: (surface.location?.style ?? 0) > 0
                flushRight: surface.location?.style === 1
                onAction: operation => {
                    if (closing.running) return;
                    if (operation === "close" || operation === "min") closing.start();
                    root.run(surface.location,operation);
                }
            }
        }
    }
}

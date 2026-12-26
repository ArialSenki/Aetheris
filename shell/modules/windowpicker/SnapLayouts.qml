pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Services

Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property ShellScreen display
    property rect bounds
    property int active
    property var cells: []
    property string signature

    function update(value: string): void {
        const parts = value.trim().split(" ");
        const output = Quickshell.screens.find(s => s.name === parts[0]);
        const [x,y,w,h,selection] = parts.slice(1,6).map(Number);
        if (!output || SessionManager.locked || parts.length < 7 || parts.length > 40 ||
                ![x,y,w,h,selection].every(Number.isInteger) || x<0 || y<0 || w<200 || h<60 ||
                x+w>output.width+1 || y+h>output.height+1) {
            display=null;
            return;
        }
        const items=parts.slice(6);
        const key=[w,h,...items].join(" ");
        if (key !== signature) {
            const boxes=[];
            for (const item of items) {
                const [l,t,width,height]=item.split(",").map(Number);
                if (![l,t,width,height].every(Number.isInteger) || l<0 || t<0 || width<1 ||
                        height<1 || l+width>w || t+height>h) {
                    display=null;
                    return;
                }
                boxes.push(Qt.rect(l,t,width,height));
            }
            signature=key;
            cells=boxes;
        }
        active=selection;
        bounds=Qt.rect(x,y,w,h);
        display=output;
        expiry.restart();
    }

    FileView {
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-distribuciones-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.update(text())
        onLoadFailed: root.display=null
    }
    Timer { id: expiry; interval: 30000; onTriggered: root.display=null }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.display=null; }
    }

    LazyLoader {
        active: !!root.display && !SessionManager.locked
        PanelWindow {
            screen: root.display
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "aetheris-distribuciones"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.left: true
            anchors.top: true
            margins.left: root.bounds.x
            margins.top: root.bounds.y
            implicitWidth: root.bounds.width
            implicitHeight: root.bounds.height
            LayoutOptions {
                anchors.fill: parent
                cells: root.cells
                selected: root.active
            }
        }
    }
}

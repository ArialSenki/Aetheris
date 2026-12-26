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
    property ShellScreen display
    property rect target
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")

    function update(value: string): void {
        const fields = value.trim().split(" ");
        const output = Quickshell.screens.find(s => s.name === fields[0]);
        if (fields.length !== 5 || !output || SessionManager.locked) {
            root.display = null;
            return;
        }
        const [x,y,w,h] = fields.slice(1).map(Number);
        if (![x,y,w,h].every(Number.isFinite) || x < 0 || y < 0 || w < 40 || h < 40
                || x + w > output.width + 1 || y + h > output.height + 1) {
            root.display = null;
            return;
        }
        root.target = Qt.rect(x,y,w,h);
        root.display = output;
        expire.restart();
    }

    FileView {
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-encaje-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.update(text())
        onLoadFailed: root.display = null
    }
    Timer {
        id: expire
        interval: 6000
        onTriggered: root.display = null
    }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.display = null; }
    }
    LazyLoader {
        active: !!root.display && !SessionManager.locked
        PanelWindow {
            screen: root.display
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "aetheris-encaje"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.left: true
            anchors.bottom: true
            anchors.right: true
            Rectangle {
                x: root.target.x
                y: root.target.y
                width: root.target.width
                height: root.target.height
                radius: 22
                color: Qt.alpha(Colours.palette.m3primary, 0.18)
                border.color: Qt.alpha(Colours.palette.m3primary, 0.85)
                border.width: 2
                NumberAnimation on opacity {
                    from: 0
                    to: 1
                    duration: Motion.ms(95)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}

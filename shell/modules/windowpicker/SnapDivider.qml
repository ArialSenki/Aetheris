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
    property var regions: []
    property bool locking: false

    function apply(value: string): void {
        const strips = [];
        for (const line of value.trim().split("\n")) {
            if (!line) continue;
            const parts = line.split(" ");
            const screen = Quickshell.screens.find(s => s.name === parts[0]);
            const [x,y,w,h] = parts.slice(1).map(Number);
            if (!screen || parts.length !== 5 || ![x,y,w,h].every(Number.isFinite)
                    || x < 0 || y < 0 || w < 1 || h < 40 || x+w > screen.width+1 || y+h > screen.height+1)
                continue;
            strips.push({output:screen, x:x, y:y, w:w, h:h});
        }
        regions = strips;
    }

    FileView {
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-divisor-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.apply(text())
        onLoadFailed: root.regions = []
    }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.locking = true; }
        function onLockedChanged(): void { if (!SessionManager.locked) root.locking = false; }
    }

    Variants {
        model: root.locking || SessionManager.locked ? [] : root.regions

        PanelWindow {
            id: strip
            required property var modelData
            screen: modelData.output
            color: "transparent"
            WlrLayershell.namespace: "aetheris-divisor"
            // Only unobstructed gaps are published by the compositor.
            // Keep the handle above background windows but below the picker.
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.left: true
            margins.top: modelData.y
            margins.left: modelData.x
            implicitWidth: modelData.w
            implicitHeight: modelData.h

            MouseArea {
                id: handle
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                Accessible.role: Accessible.Separator
                Accessible.name: "Arrastra para repartir el ancho. Doble clic para igualar."
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(4, parent.width)
                    height: Math.min(76, parent.height)
                    y: Math.max(0, Math.min(parent.height-height, handle.mouseY-height/2))
                    radius: width/2
                    color: Colours.palette.m3primary
                    opacity: handle.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.ms(96) } }
                }
            }
        }
    }
}

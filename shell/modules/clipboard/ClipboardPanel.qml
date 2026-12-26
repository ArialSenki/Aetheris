pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Services
import qs.components.containers
import qs.services

Scope {
    id: root
    property ShellScreen display
    property bool locking
    property bool removing
    readonly property bool locked: locking || SessionManager.locked

    function close() { display = null; }
    function toggle(remove) {
        if (display || locked) { close(); return; }
        ShellState.dismissMenus(null);
        removing = remove;
        display = Quickshell.screens.find(s => Hyprland.monitorFor(s) === Hyprland.focusedMonitor)
            ?? Quickshell.screens[0] ?? null;
    }
    Connections {
        target: SessionManager
        function onLockRequested() { root.locking = true; root.close(); }
        function onLockedChanged() { root.close(); if (!SessionManager.locked) root.locking = false; }
    }
    Connections {
        target: Hyprland
        enabled: !!root.display
        function onRawEvent(event: HyprlandEvent) {
            if (["sessionlock", "monitorremoved", "workspace", "workspacev2"].includes(event.name))
                root.close();
        }
    }
    IpcHandler {
        target: "clipboard"
        function toggle(remove: bool): void { root.toggle(remove); }
        function close(): void { root.close(); }
    }
    LazyLoader {
        active: !!root.display && !root.locked
        StyledWindow {
            name: "clipboard"
            screen: root.display
            visible: !!root.display && !root.locked
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            ClipboardView {
                anchors.fill: parent
                removing: root.removing
                onDismissed: root.close()
            }
        }
    }
}

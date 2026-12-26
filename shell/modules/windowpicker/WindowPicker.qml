pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Services
import qs.components.containers
import qs.components.misc
import qs.services

Scope {
    id: root

    property bool locking: false
    property ShellScreen display
    property bool altHeld: false

    signal starting()

    function start(delta: int, byKey: bool): void {
        if (controller.locked)
            return;
        root.starting();
        if (!controller.active) {
            root.display = Quickshell.screens.find(s => Hyprland.monitorFor(s) === Hyprland.focusedMonitor) ?? Quickshell.screens[0] ?? null;
            if (!root.display)
                return;
            controller.waitForHold = byKey && delta !== 0;
        }
        controller.begin(delta);
    }

    onDisplayChanged: if (!display) controller.cancel()

    Connections {
        target: Hypr
        function onRequestMinimized(): void {
            if (controller.locked) return;
            controller.cancel();
            controller.minimizedOnly = true;
            root.start(0, false);
        }
    }
    PickerState {
        id: controller

        locked: SessionManager.locked || root.locking
        monitors: Hyprland.monitors.values

        onRequested: token => {
            Hypr.extras.batchRequest(["j/locked", "j/clients", "j/activewindow"], (lockState, clients, focused) => {
                controller.present(token, lockState, clients, focused);
            });
        }
        onSelected: (token, address, pid) => {
            // Release keyboard focus before changing workspaces. Recheck both the
            // compositor lock and the exact client, never dispatch titles or classes.
            Hypr.extras.batchRequest(["j/locked", "j/clients"], (lockState, clients) => {
                if (controller.validTarget(token, address, pid, lockState, clients)) {
                    controller.remember(address, pid);
                    if (/^0x[0-9a-f]{1,16}$/i.test(address) && Number.isInteger(pid) && pid>0)
                        Hypr.extras.batchMessage([`eval aetheris_front("${address}",${pid})`]);
                }
            });
        }
    }

    Connections {
        target: SessionManager
        function onLockRequested(): void {
            root.locking = true;
            controller.cancel();
        }
        function onLockedChanged(): void {
            controller.cancel();
            if (!SessionManager.locked)
                root.locking = false;
        }
    }

    Connections {
        target: Hyprland
        enabled: controller.opened
        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "monitorremoved" || event.name === "sessionlock") {
                controller.cancel();
                return;
            }
            if (["openwindow", "closewindow", "movewindow", "changefloatingmode", "togglegroup", "moveintogroup", "moveoutofgroup"].includes(event.name))
                refresh.start();
        }
    }

    Timer {
        id: refresh
        interval: 100
        onTriggered: if (controller.opened) controller.requested(++controller.serial)
    }

    Timer {
        interval: 1800
        running: controller.loading
        onTriggered: controller.cancel()
    }

    // Load the list immediately but avoid creating an exclusive, full-screen
    // surface for a tap. Releasing Alt still selects immediately while loading.
    Timer {
        id: holdDelay
        // A tap can span 100–190 ms. Delay only the surface.
        interval: WindowPreferences.values.selector
        running: controller.active && controller.waitForHold && !controller.locked
        onTriggered: controller.checkHold(root.altHeld)
    }

    LazyLoader {
        active: controller.showPanel && !!root.display

        StyledWindow {
            id: surface
            name: "window-picker"
            screen: root.display
            visible: controller.opened && !controller.locked
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            PickerPanel {
                anchors.fill: parent
                picker: controller
            }
        }
    }

    CustomShortcut {
        name: "windowPickerOpen"
        description: "Mostrar las ventanas abiertas"
        onPressed: root.start(0, false)
    }
    CustomShortcut {
        name: "windowPickerNext"
        description: "Seleccionar la ventana siguiente"
        onPressed: root.start(1, true)
    }
    CustomShortcut {
        name: "windowPickerPrevious"
        description: "Seleccionar la ventana anterior"
        onPressed: root.start(-1, true)
    }
    CustomShortcut {
        name: "windowPickerReleaseAlt"
        description: "Confirmar al soltar Alt"
        onPressed: root.altHeld = true
        onReleased: {
            root.altHeld = false;
            controller.releaseAlt();
        }
    }

    IpcHandler {
        target: "windowPicker"
        function open(): void { root.start(0, false); }
        function next(): void { root.start(1, false); }
        function previous(): void { root.start(-1, false); }
        function releaseAlt(): void { controller.releaseAlt(); }
        function accept(): void { controller.accept(); }
        function cancel(): void { controller.cancel(); }
    }
}

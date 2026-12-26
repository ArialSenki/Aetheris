pragma Singleton

import QtQuick
import Quickshell
import Caelestia
import qs.components
import qs.services

Singleton {
    property ShellRoot shellRoot

    readonly property bool anyMenu: components.instances.some(c => !!c?.rootWindow?.menuOpen)

    function dismissMenus(except: var): void {
        for (const c of components.instances) {
            const win = c?.rootWindow;
            if (win && win !== except && win.menuOpen) win.dismissMenus();
        }
    }

    function anySidebarOpen(): bool {
        return states.instances.some(s => !!s?.modelData && s.sidebar);
    }

    function forScreen(screen: ShellScreen): ScreenState {
        if (!screen)
            return null;
        for (const s of states.instances)
            if (s?.modelData === screen)
                return s;
        return null;
    }

    function forActive(): ScreenState {
        const mon = Hypr.focusedMonitor;
        if (!mon)
            return null;
        for (const s of states.instances)
            if (s?.modelData && Hypr.monitorFor(s.modelData) === mon)
                return s;
        return null;
    }

    function componentsFor(screen: ShellScreen): Components {
        if (!screen)
            return null;
        for (const c of components.instances)
            if (c?.modelData === screen)
                return c;
        return null;
    }

    function componentsForActive(): Components {
        const mon = Hypr.focusedMonitor;
        if (!mon)
            return null;
        for (const c of components.instances)
            if (c?.modelData && Hypr.monitorFor(c.modelData) === mon)
                return c;
        return null;
    }

    Variants {
        id: states

        model: Screens.screens

        ScreenState {}
    }

    Variants {
        id: components

        model: Screens.screens

        Components {}
    }

    component Components: QtObject {
        required property ShellScreen modelData

        property var background
        property var rootWindow
        property var interactionWrapper
        property var bar
        property var panels

        function find(name: string, rootItem: Item): var {
            const parent = rootItem ?? rootWindow?.contentItem;
            return parent ? CUtils.findChild(parent, name) : null;
        }

        function findAll(name: string, rootItem: Item): var {
            const parent = rootItem ?? rootWindow?.contentItem;
            return parent ? CUtils.findChildren(parent, name) : [];
        }

        function findMatching(pattern: string, rootItem: Item): var {
            const parent = rootItem ?? rootWindow?.contentItem;
            return parent ? CUtils.findChildrenMatching(parent, pattern) : [];
        }
    }

    component ComponentRef: QtObject {
        required property ShellScreen screen
        required property string slot
        required property var component

        readonly property QtObject target: ShellState.componentsFor(screen)

        property QtObject registered

        function unregister(): void {
            if (registered && registered[slot] === component)
                registered[slot] = null;
            registered = null;
        }
        onTargetChanged: {
            unregister();
            registered = target;
            if (registered)
                registered[slot] = component;
        }
        Component.onDestruction: unregister()
    }
}

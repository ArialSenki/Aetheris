import QtQuick
import QtQuick.Controls
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.components.controls
import qs.modules.bar as Bar
import qs.modules.bar.popouts as BarPopouts

CustomMouseArea {
    id: root

    required property ShellScreen screen
    required property BarPopouts.Wrapper popouts
    required property ScreenState screenState
    required property Panels panels
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property bool fullscreen

    readonly property bool ready: !!screen && !!screenState && !!panels && !!bar && !!popouts
    readonly property var preferences: EdgeSettings.profile(screen)
    readonly property bool reverse: !!bar?.rightSide
    function onRail(x: real): bool {
        return ready && (reverse ? x >= width - bar.implicitWidth : x < bar.implicitWidth);
    }
    function railDistance(x: real): real { return reverse ? width - x : x; }

    onReverseChanged: {
        cancelOpen();
        releaseHover();
        corridor.stop();
        overBar = false;
        if (ready) { if (!popouts.isDetached) popouts.close(); bar.isHovered = false; bar.closeTray(); }
    }
    property point dragStart
    // Per surface. A queued hover must never migrate to another screen.
    property string pendingEdge
    property string hoverPanel
    property bool overBar
    property bool gameFocused
    readonly property bool blocked: !ready || fullscreen || gameFocused || popouts.isDetached || holdPopout
    readonly property int triggerWidth: Config.border.clampedThickness

    // Longer dwell only on the part of an edge shared with another screen.
    function sharedEdge(x: real, y: real, outputs: var): bool {
        if (!screen) return false;
        const gx = screen.x + x;
        const gy = screen.y + y;
        for (const other of outputs) {
            if (!other || other === screen) continue;
            if (gy >= other.y && gy < other.y + other.height
                && ((x < triggerWidth && Math.abs(other.x + other.width - screen.x) <= 1)
                    || (x >= width - triggerWidth && Math.abs(other.x - screen.x - width) <= 1)))
                return true;
            if (gx >= other.x && gx < other.x + other.width
                && ((y < triggerWidth && Math.abs(other.y + other.height - screen.y) <= 1)
                    || (y >= height - triggerWidth && Math.abs(other.y - screen.y - height) <= 1)))
                return true;
        }
        return false;
    }

    function edgeAt(x: real, y: real): string {
        if (blocked || screenState.session || screenState.launcher || x < 0 || y < 0 || x >= width || y >= height)
            return "";
        if (railDistance(x) < triggerWidth && !bar.disabled && bar.hoverReveal && !bar.shouldBeVisible)
            return "bar";
        if (!preferences.edges) return "";
        if (railDistance(x) >= width - triggerWidth && Config.sidebar.enabled && Config.sidebar.showOnHover
            && y <= Math.max(Config.sidebar.minHoverThreshold, panels.notifications.y + panels.notifications.height + borderThickness))
            return "sidebar";
        if (screenState.sidebar)
            return "";
        // Corners take priority when launcher and utilities overlap on a small display.
        if (y >= height - triggerWidth) {
            if (Config.utilities.showOnHover && panels.utilities.hasCards && withinPanelWidth(panels.utilities, x, y))
                return "utilities";
            if (Config.launcher.enabled && Config.launcher.showOnHover && withinPanelWidth(panels.launcher, x, y))
                return "launcher";
        }
        if (y < triggerWidth && Config.dashboard.enabled && Config.dashboard.showOnHover && withinPanelWidth(panels.dashboard, x, y))
            return "dashboard";
        if (railDistance(x) >= width - triggerWidth && Config.osd.enabled && Config.osd.showOnHover
            && !screenState.utilities && withinPanelHeight(panels.osdWrapper, x, y))
            return "osd";
        return "";
    }

    function inside(name: string, x: real, y: real): bool {
        if (!ready || !name || !screenState[name]) return false;
        if (name === "dashboard") return inTopPanel(panels.dashboard, x, y);
        if (name === "utilities") return inBottomPanel(panels.utilities, x, y, true);
        if (name === "sidebar")
            return inRightPanel(panels.sidebar, x, y) || inRightPanel(panels.sessionWrapper, x, y)
                || inRightPanel(panels.utilities, x, y) || edgeAt(x, y) === "sidebar";
        return name === "osd" && inRightPanel(panels.osdWrapper, x, y);
    }

    function cancelOpen(): void {
        if (!pendingEdge) return;
        openDelay.stop();
        pendingEdge = "";
    }

    function forgetHover(name: string): void {
        if (name !== hoverPanel) return;
        closeDelay.stop();
        hoverPanel = "";
        if (name === "osd" && panels) panels.osd.hovered = false;
    }

    function releaseHover(): void {
        const name = hoverPanel;
        if (name && ready) {
            if (name === "osd") panels.osd.hovered = false;
            // Keep ownership until the panel is closed. Otherwise briefly
            // treating it as a shortcut causes an unnecessary focus grab.
            if (screenState[name] && !(name === "osd" && panels.osd.holding))
                screenState[name] = false;
        }
        forgetHover(name);
    }

    function updateHover(x: real, y: real): void {
        if (hoverPanel && !screenState[hoverPanel])
            hoverPanel = "";
        if (inside(hoverPanel, x, y)) {
            if (closeDelay.running) closeDelay.stop();
            cancelOpen();
            return;
        }
        if (hoverPanel && !closeDelay.running) closeDelay.start();
        const name = edgeAt(x, y);
        if (!name || (name !== "bar" && screenState[name])) {
            cancelOpen();
            return;
        }
        if (name === pendingEdge) return;
        pendingEdge = name;
        openDelay.interval = preferences.guard && sharedEdge(x, y, Quickshell.screens)
            ? Math.max(145, preferences.delay + 65) : preferences.delay;
        openDelay.restart();
    }

    readonly property bool holdPopout: ready && (popouts.pinnedPreview || (popouts.hasCurrent && popouts.currentName === "wirelesspassword"))

    function leaveBar(): void {
        if (!ready || popouts.isDetached || holdPopout) return;
        if (!popouts.currentName.startsWith("traymenu") || ((popouts.current as StackView)?.depth ?? 0) <= 1) {
            popouts.hasCurrent = false;
            bar.closeTray();
            bar.isHovered = false;
        }
    }

    Timer {
        id: openDelay
        onTriggered: {
            const name = root.pendingEdge;
            root.pendingEdge = "";
            if (!name || root.blocked || root.pressed || !root.containsMouse || name !== root.edgeAt(root.mouseX, root.mouseY))
                return;
            root.releaseHover();
            if (name === "bar") {
                root.bar.isHovered = true;
                return;
            }
            if (root.screenState[name]) return;
            // Inicio takes keyboard focus. Let its own dismissal handle typing.
            if (name !== "launcher") root.hoverPanel = name;
            root.screenState[name] = true;
            if (name === "osd") root.panels.osd.hovered = true;
        }
    }

    Timer {
        id: closeDelay
        interval: 115
        onTriggered: {
            if (!root.containsMouse || !root.inside(root.hoverPanel, root.mouseX, root.mouseY))
                root.releaseHover();
        }
    }

    Timer {
        id: corridor
        interval: Math.max(100, root.preferences.delay)
        onTriggered: if (!root.blocked && root.overBar && !root.pressed && root.containsMouse
                       && root.onRail(root.mouseX) && root.bar.shouldBeVisible)
            root.bar.checkPopout(root.mouseY)
    }

    Timer {
        id: barDelay
        interval: 120
        onTriggered: {
            if (!root.ready || root.popouts.isDetached) return;
            if (root.containsMouse && (root.onRail(root.mouseX) || root.inLeftPanel(root.panels.popoutsWrapper,root.mouseX,root.mouseY)))
                return;
            root.leaveBar();
        }
    }

    function withinPanelHeight(panel: Item, x: real, y: real): bool {
        const panelY = root.borderThickness + panel.y;
        return y >= panelY - Config.border.rounding && y <= panelY + panel.height + Config.border.rounding;
    }

    function withinPanelWidth(panel: Item, x: real, y: real): bool {
        const panelX = panels.x + panel.x;
        return x >= panelX - Config.border.rounding && x <= panelX + panel.width + Config.border.rounding;
    }

    function inLeftPanel(panel: Item, x: real, y: real): bool {
        // The pointer can travel faster than the clip grows. Use the final
        // footprint only for keeping an already-open menu alive.
        const endX = bar.implicitWidth + Math.max(panel.width, popouts.nonAnimWidth);
        const startY = root.borderThickness + panel.y;
        return railDistance(x) < endX && y >= startY - Config.border.rounding
            && y <= startY + Math.max(panel.height, popouts.nonAnimHeight) + Config.border.rounding;
    }

    function inRightPanel(panel: Item, x: real, y: real): bool {
        const outside = reverse ? x <= Math.max(Config.border.minThickness, panels.x + panel.x + panel.width)
                                : x >= Math.min(width - Config.border.minThickness, panels.x + panel.x);
        return outside && withinPanelHeight(panel, x, y);
    }

    function inTopPanel(panel: Item, x: real, y: real): bool {
        const panelHeight = panel.height * (1 - (panel.offsetScale ?? 0)); // qmllint disable missing-property
        return y < Math.max(Config.border.minThickness, Config.border.thickness + panelHeight) && withinPanelWidth(panel, x, y);
    }

    function inBottomPanel(panel: Item, x: real, y: real, isCorner = false): bool {
        const panelHeight = panel.height * (1 - (panel.offsetScale ?? 0)); // qmllint disable missing-property
        return y > height - Math.max(Config.border.minThickness, Config.border.thickness + panelHeight) - (isCorner ? Config.border.rounding : 0) && withinPanelWidth(panel, x, y);
    }

    function onWheel(event: WheelEvent): void {
        if (!ready || fullscreen)
            return;
        if (onRail(event.x)) {
            bar.handleWheel(event.y, event.angleDelta);
        }
    }

    anchors.fill: parent
    acceptedButtons: !ready || fullscreen ? Qt.NoButton : Qt.AllButtons
    hoverEnabled: ready

    onScreenChanged: cancelOpen()
    onScreenStateChanged: {
        cancelOpen();
        closeDelay.stop();
        barDelay.stop();
        hoverPanel = "";
        overBar = false;
    }
    onBlockedChanged: if (blocked) {
        cancelOpen();
        releaseHover();
        barDelay.stop();
        overBar = false;
        if (ready && (fullscreen || gameFocused)) leaveBar();
    }

    onPressed: event => {
        cancelOpen();
        corridor.stop();
        dragStart = Qt.point(event.x, event.y);
    }
    onContainsMouseChanged: {
        if (!containsMouse) {
            cancelOpen();
            if (!ready) return;
            if (hoverPanel) closeDelay.restart();
            if (panels.osd.hovered && hoverPanel !== "osd") panels.osd.hovered = false;
            if (overBar || popouts.hasCurrent || bar.isHovered) barDelay.restart();
            overBar = false;
        }
    }

    onPositionChanged: event => {
        if (!ready || popouts.isDetached || holdPopout)
            return;
        const x = event.x;
        const y = event.y;
        if (screenState.osd && hoverPanel !== "osd") {
            const overOsd = inRightPanel(panels.osdWrapper, x, y);
            if (panels.osd.hovered !== overOsd)
                panels.osd.hovered = overOsd;
        }
        if (fullscreen) return;
        if (!gameFocused && !pressed && !event.buttons)
            updateHover(x, y);
        else
            cancelOpen();

        if (onRail(x) && bar.shouldBeVisible && !pressed && !event.buttons && !gameFocused) {
            barDelay.stop();
            const wasInside = overBar;
            overBar = true;
            // Do not open a preview while simply crossing the seam.
            if (!wasInside && !popouts.hasCurrent && preferences.guard
                    && sharedEdge(reverse ? width - 1 : 0, y, Quickshell.screens)) {
                corridor.restart();
            } else if (!corridor.running) bar.checkPopout(y);
        } else if (popouts.hasCurrent && inLeftPanel(panels.popoutsWrapper, x, y)) {
            barDelay.stop();
        } else if ((overBar || popouts.hasCurrent || bar.isHovered) && !barDelay.running) {
            overBar = false;
            barDelay.start();
        }
        if (!pressed) return;
        const dragX = railDistance(x) - railDistance(dragStart.x);
        const dragY = y - dragStart.y;

        // Show/hide bar on drag
        if (!bar.disabled && railDistance(dragStart.x) < bar.clampedWidth) {
            if (dragX > Config.bar.dragThreshold)
                screenState.bar = true;
            else if (dragX < -Config.bar.dragThreshold)
                screenState.bar = false;
        }

        const sidebarClosed = panels.sidebar.offsetScale === 1;
        const outOfSidebar = sidebarClosed || railDistance(x) < width - panels.sidebar.width * (1 - panels.sidebar.offsetScale);

        // Give the session panel first choice of a drag only when enabled.
        const sessionDrag = Config.session.enabled && outOfSidebar
            && inRightPanel(panels.sessionWrapper, dragStart.x, dragStart.y)
            && withinPanelHeight(panels.sessionWrapper, x, y);
        if (sessionDrag) {
            if (dragX < -Config.session.dragThreshold)
                screenState.session = true;
            else if (dragX > Config.session.dragThreshold)
                screenState.session = false;
        }

        if (Config.sidebar.enabled) {
            if (sidebarClosed) {
                const fromEdge = railDistance(dragStart.x) > width - Math.max(triggerWidth,borderThickness);
                if (fromEdge && (!sessionDrag || panels.session.offsetScale <= 0) && dragX < -Config.sidebar.dragThreshold)
                    screenState.sidebar = true;
            } else if (inRightPanel(panels.sidebar, dragStart.x, dragStart.y) && dragX > Config.sidebar.dragThreshold) {
                screenState.sidebar = false;
            }
        }

        if (Config.launcher.enabled && dragStart.y >= height - Math.max(triggerWidth, 10) && inBottomPanel(panels.launcher, dragStart.x, dragStart.y) && withinPanelWidth(panels.launcher, x, y)) {
            if (dragY < -Config.launcher.dragThreshold)
                screenState.launcher = true;
            else if (dragY > Config.launcher.dragThreshold)
                screenState.launcher = false;
        }

        // Show/hide dashboard on drag (for touchscreen devices)
        if (Config.dashboard.enabled && inTopPanel(panels.dashboard, dragStart.x, dragStart.y) && withinPanelWidth(panels.dashboard, x, y)) {
            if (dragY > Config.dashboard.dragThreshold)
                screenState.dashboard = true;
            else if (dragY < -Config.dashboard.dragThreshold)
                screenState.dashboard = false;
        }
    }

    // Only the menu opened by this surface's hover timer belongs to it.
    // Keyboard shortcuts and clicks must survive unrelated pointer movement.
    Connections {
        target: root.ready ? root.screenState : null
        function onDashboardChanged() { if (!root.screenState?.dashboard) root.forgetHover("dashboard"); }
        function onUtilitiesChanged() { if (!root.screenState?.utilities) root.forgetHover("utilities"); }
        function onSidebarChanged() { if (!root.screenState?.sidebar) root.forgetHover("sidebar"); }
        function onOsdChanged() { if (!root.screenState?.osd) root.forgetHover("osd"); }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus
import qs.modules.windowinfo

Item {
    id: root

    required property ShellScreen screen
    required property real offsetScale

    readonly property alias content: content
    readonly property alias winfo: winfo
    readonly property alias nexus: nexus

    readonly property Item activePanel: children.find(c => c.shouldBeActive) ?? children.find(c => c.active) ?? null
    readonly property real nonAnimWidth: activePanel?.implicitWidth ?? content.implicitWidth
    readonly property real nonAnimHeight: activePanel?.implicitHeight ?? content.implicitHeight
    readonly property Item current: hasCurrent && !isDetached ? (content.item as Content)?.current ?? null : null
    readonly property bool isDetached: detachedMode.length > 0

    property alias currentName: popoutState.currentName
    property alias hasCurrent: popoutState.hasCurrent
    property Item anchorItem
    property alias trayItem: popoutState.trayItem
    property alias task: popoutState.task
    readonly property bool onRight: !!screen && EdgeSettings.profile(screen).right
    onTaskChanged: if (!task && currentName === "task" && !isDetached) hasCurrent = false
    readonly property real currentCenter: {
        if (!anchorItem)
            return 0;
        // mapToItem does not subscribe to the position of its ancestors.
        // Track the vertical layout when pins or tray entries are reordered.
        for (let item = anchorItem; item; item = item.parent) {
            if (!Number.isFinite(item.y)) return 0;
        }
        return anchorItem.mapToItem(null, 0, anchorItem.height / 2).y;
    }

    // A monitor keeps its own last focused window when the pointer leaves it.
    readonly property HyprlandMonitor monitor: screen ? Hypr.monitorFor(screen) : null
    readonly property HyprlandToplevel client: {
        const ws = Hypr.specialWorkspaceFor(monitor) ?? monitor?.activeWorkspace;
        if (!ws || Hypr.isMinimized(ws.name))
            return null;
        return windowForWorkspace(ws, Hypr.activeToplevel);
    }
    property HyprlandToplevel detailClient

    function windowForWorkspace(ws: var, focused: var): var {
        if (focused && focused.workspace === ws)
            return focused;

        const last = ws.lastIpcObject?.lastwindow;
        let best = null;
        let rank = Infinity;
        for (const window of ws.toplevels.values) {
            const info = window.lastIpcObject;
            if (info?.hidden || info?.mapped === false)
                continue;
            if (last && last === info?.address)
                return window;
            const score = info?.focusHistoryID >= 0 ? info.focusHistoryID : Number.MAX_SAFE_INTEGER;
            if (score < rank) {
                best = window;
                rank = score;
            }
        }
        return best;
    }

    onTrayItemChanged: if (!trayItem && currentName === "traymenu" && !isDetached) hasCurrent = false
    onScreenChanged: if (!screen) close()
    onAnchorItemChanged: if (!anchorItem && !isDetached) hasCurrent = false
    // Explicit previews outlive a pointer leave. During a focus transfer,
    // Quickshell may report no active client for a single IPC update.
    property bool keepPreview: false
    readonly property bool pinnedPreview: keepPreview && hasCurrent && (currentName === "activewindow" || currentName === "task") && !isDetached
    onHasCurrentChanged: if (!hasCurrent) keepPreview = false
    onCurrentNameChanged: keepPreview = false
    onClientChanged: {
        if (client) lostClient.stop();
        else if (hasCurrent && currentName === "activewindow" && !isDetached) lostClient.restart();
    }
    Timer {
        id: lostClient
        interval: 220
        onTriggered: if (!root.client && root.currentName === "activewindow" && !root.isDetached) root.hasCurrent = false
    }
    onDetailClientChanged: if (!detailClient && detachedMode === "winfo") close()

    property string detachedMode
    property string queuedMode

    // Dummy object so Tokens attached prop resolves to global config
    // Anim configs are not per-monitor
    readonly property QtObject dummy: QtObject {}
    property bool detaching
    // Never use an overshooting spatial spring for the input mask. Effects
    // curves retain the selected speed without exposing the neighbouring edge.
    readonly property string animType: detaching ? "expressiveSlowEffects" : "expressiveDefaultEffects"
    readonly property int animLength: Motion.duration(dummy.Tokens.anim.durations[animType])
    readonly property var animCurve: Motion.smooth ? dummy.Tokens.anim.standard : dummy.Tokens.anim[animType]

    function detach(mode: string): void {
        if (!screen) return;
        if (mode === "winfo" && !client) {
            close();
            return;
        }
        detaching = true;
        if (mode === "winfo") {
            detailClient = client;
            detachedMode = mode;
        } else {
            queuedMode = mode;
            detachedMode = "any";
        }
        detaching = false;
    }

    function close(): void {
        hasCurrent = false;
        detachedMode = "";
    }

    implicitWidth: nonAnimWidth
    implicitHeight: nonAnimHeight

    focus: hasCurrent || isDetached
    Keys.onEscapePressed: {
        if (currentName === "traymenu" && current && current.depth > 1) {
            current.back();
            return;
        }
        // Forward escape to password popout if active, otherwise close
        if (currentName === "wirelesspassword" && content.item) {
            const passwordPopout = (content.item as Content)?.current;
            if (passwordPopout && typeof passwordPopout.closeDialog === "function") {
                passwordPopout.closeDialog();
                return;
            }
        }
        close();
    }

    Keys.onPressed: event => {
        // Don't intercept keys when password popout is active - let it handle them
        if (currentName === "wirelesspassword") {
            event.accepted = false;
        }
    }

    PopoutState {
        id: popoutState
        client: root.client
        onRight: root.onRight
        audioControl: root.currentName === "audio" ? root.anchorItem?.modelData?.id ?? "" : ""

        onDetachRequested: mode => root.detach(mode)
    }

    // The drawer surface owns keyboard focus and outside presses for
    // all panels, including window details and Wi-Fi authentication.

    PopoutLoader {
        id: content

        shouldBeActive: !!root.screen && root.hasCurrent && !root.detachedMode
        anchors.fill: parent

        sourceComponent: Content {
            popouts: popoutState
        }
    }

    PopoutLoader {
        id: winfo

        shouldBeActive: !!root.screen && root.detachedMode === "winfo"
        anchors.centerIn: parent

        sourceComponent: WindowInfo {
            screen: root.screen
            client: root.detailClient
        }
    }

    PopoutLoader {
        id: nexus

        shouldBeActive: !!root.screen && root.detachedMode === "any"
        anchors.centerIn: parent

        sourceComponent: ClipRect {
            radius: Tokens.rounding.extraLarge
            implicitWidth: nexusInner.implicitWidth
            implicitHeight: nexusInner.implicitHeight

            Nexus {
                id: nexusInner

                anchors.fill: parent
                nState.screen: root.screen
                nState.animatingContainer: nexus.opacity < 1
                nState.currentPageIdx: ["appearance", "network", "bluetooth", "audio"].indexOf(root.queuedMode)
                onClose: root.close()
            }
        }
    }

    Behavior on implicitWidth {
        enabled: !Motion.reduced && root.offsetScale < 1 && (root.hasCurrent || root.isDetached)

        Anim {
            duration: root.animLength
            easing: root.animCurve
        }
    }

    Behavior on implicitHeight {
        enabled: !Motion.reduced && root.offsetScale < 1 && (root.hasCurrent || root.isDetached)

        Anim {
            duration: root.animLength
            easing: root.animCurve
        }
    }
}

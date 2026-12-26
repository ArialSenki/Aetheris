pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Services
import qs.services

Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property string token
    property string source
    property var available: []
    property var rows: []
    property var positions: [0]
    property rect target
    property ShellScreen display
    property int serial
    property bool locking: false
    property bool holding: false
    property bool refreshPending: false
    readonly property bool blocked: locking || SessionManager.locked
    readonly property bool opened: token !== "" && rows.length > 0 && !!display && !blocked

    function reset(): void {
        ++serial;
        refreshPending = false;
        holding = false;
        refresh.stop();
        handoff.stop();
        handoff.selection = null;
        positions = [0];
        deadline.stop();
        token = "";
        rows = [];
        available = [];
        display = null;
    }

    function respond(key, address, pid, position = 0) {
        if (!/^[0-9]+-[0-9]+$/.test(key) || (address !== "" && !/^0x[0-9a-f]{1,16}$/i.test(address))
                || !Number.isInteger(pid) || pid > 2147483647 || (address === "" ? pid !== 0 : pid <= 0)
                || !Number.isInteger(position) || position < 0 || position > 4)
            return;
        // No labels or titles enter Lua. Zero keeps the original full-slot action.
        const cmd = 'aetheris_pair("' + key + '","' + address + '",' + pid + (position ? ',' + position : '') + ')';
        Hypr.extras.batchMessage(["eval " + cmd]);
    }

    function cancel(): void {
        const key = token;
        reset();
        if (key) respond(key, "", 0);
    }

    function update(value: string): void {
        const parts = value.trim().split(" ");
        if (!value.trim() || blocked || parts.length < 9) {
            reset();
            return;
        }
        const output = Quickshell.screens.find(s => s.name === parts[1]);
        const [x,y,w,h] = parts.slice(2,6).map(Number);
        const id = parts[6] + ":" + parts[7];
        const safe = /^0x[0-9a-f]{1,16}:[1-9][0-9]{0,9}$/i;
        if (!/^[0-9]+-[0-9]+$/.test(parts[0]) || !output || !safe.test(id)
                || ![x,y,w,h].every(Number.isFinite) || x < 0 || y < 0 || w < 260 || h < 240
                || x+w > output.width+1 || y+h > output.height+1) {
            reset();
            return;
        }
        if (token === parts[0]) return;
        reset();
        token = parts[0];
        source = id;
        // Old offers omit zones entirely. Only expose splits approved by the compositor.
        positions = parts[8] === "zones:12" ? [0,1,2] : parts[8] === "zones:34" ? [0,3,4] : [0];
        available = parts.slice(8).filter(v => safe.test(v) && v !== id && Number(v.split(":")[1]) <= 2147483647);
        if (!available.length) {
            reset();
            return;
        }
        target = Qt.rect(x,y,w,h);
        display = output;
        deadline.restart();
        fetch();
    }

    function minimizedOn(c: var): string {
        const ws = c?.workspace;
        return /^special:aetheris-min-([1-9][0-9]*)-[01]$/.exec(ws?.address || ws?.name || "")?.[1] ?? "";
    }
    function valid(c: var): bool {
        if ((c?.acceptsInput === false && !minimizedOn(c)) || (c?.class === "steam" &&
                (/^(notificationtoasts_|steamwebhelper$|about:blank\?createflags=)/i.test(c.title || "") ||
                 /^notificationtoasts_/i.test(c.initialTitle || "")))) return false;
        return !!c?.mapped && !c.hidden && !(c.tags ?? []).includes("aetheris-mo2-dialog") && !c.pinned && c.fullscreen < 2 && c.pid > 0
            && !/^(?:polkit-|pinentry|gamescope$)/i.test(c.class || "")
            && (!/^steam_app_/i.test(c.class || "") || Hypr.isOrganizer(c))
            && (c.class !== "steam_proton" || (c.xwayland && /Mod Organizer 2: Revamped v[0-9]/.test(c.title || "")
                && !(c.tags ?? []).some(t => ["aetheris-dialog","game","game*"].includes(t))));
    }
    function keyOf(c: var): string { return c.address + ":" + c.pid; }

    // Keep the grab on the same delegate from press through release.
    // Rebuilding a layer in that interval would discard its click. A lock
    // or workspace change still closes it immediately, even while pressed.
    function scheduleRefresh(): void {
        if (!token) return;
        if (holding) {
            refreshPending = true;
            return;
        }
        refreshPending = false;
        refresh.restart();
    }

    function hold(value: bool): void {
        holding = value;
        if (!value && refreshPending) scheduleRefresh();
    }

    function fetch(): void {
        if (!token || blocked) return;
        if (holding) {
            refreshPending = true;
            return;
        }
        const id = ++serial;
        Hypr.extras.batchRequest(["j/locked", "j/clients"], (lock,clients) => {
            if (id !== serial) return;
            if (root.blocked || lock?.locked !== false || typeof clients?.filter !== "function") {
                root.cancel();
                return;
            }
            if (root.holding) {
                root.refreshPending = true;
                return;
            }
            const list = Array.from(clients).filter(c => root.valid(c));
            const anchor = list.find(c => root.keyOf(c) === root.source);
            if (!anchor) {
                root.cancel();
                return;
            }
            const sourceWorkspace = String(anchor.workspace?.id ?? anchor.workspace?.name ?? "");
            const allowed = new Set(root.available);
            const result = list.filter(c => !c.fullscreen && allowed.has(root.keyOf(c)) &&
                (!root.minimizedOn(c) || root.minimizedOn(c) === sourceWorkspace)).map(c => {
                const app = c.class || c.initialClass || "Aplicación";
                const label = (c.title || c.initialTitle || app).replace(/[\r\n\t]+/g, " ").slice(0,240);
                const elsewhere = c.monitor !== anchor.monitor;
                const name = elsewhere ? (Hyprland.monitors.values.find(m => m.id === c.monitor)?.name || "Otra pantalla") : "";
                return {address:c.address, pid:c.pid, app:app, title:label, screen:name, minimized:!!root.minimizedOn(c),
                        rank:(elsewhere ? 100000 : 0) + (c.focusHistoryID >= 0 ? c.focusHistoryID : 99999)};
            }).sort((a,b) => a.rank-b.rank);
            if (!result.length) {
                root.cancel();
                return;
            }
            // Distinguish windows with identical labels, even on the same display.
            const duplicates = new Map();
            for (const row of result) {
                const key = JSON.stringify([row.app, row.title, row.screen, row.minimized]);
                const matches = duplicates.get(key) || [];
                matches.push(row);
                duplicates.set(key, matches);
            }
            for (const matches of duplicates.values()) {
                if (matches.length > 1)
                    matches.forEach((row, i) => row.ordinal = i + 1);
            }
            const unchanged = result.length === root.rows.length && result.every((row,i) => {
                const old = root.rows[i];
                return root.keyOf(row) === root.keyOf(old) &&
                    row.title === old.title && row.screen === old.screen && row.app === old.app && row.minimized === old.minimized;
            });
            if (!unchanged) root.rows = result;
        });
    }

    function choose(index, position = 0) {
        const row = rows[index];
        if (!opened || !Number.isInteger(index) || !row || !positions.includes(position)) return;
        const key = token;
        reset();
        // Release the layer and keyboard grab before changing the
        // geometry of the same clients. A new snap or lock cancels this job.
        handoff.selection = {key:key, address:row.address, pid:row.pid, position:position, id:serial};
        handoff.restart();
    }

    function place(row: var): void {
        if (!row || row.id !== serial || blocked) return;
        const id = row.id, key = row.key;
        Hypr.extras.batchRequest(["j/locked", "j/clients"], (lock, clients) => {
            if (id !== serial || root.blocked || lock?.locked !== false || typeof clients?.filter !== "function")
                return;
            const candidate = Array.from(clients).find(c => c.address === row.address && c.pid === row.pid);
            if (root.valid(candidate))
                root.respond(key, row.address, row.pid, row.position);
            else
                root.respond(key, "", 0);
        });
    }

    FileView {
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-pareja-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.update(text())
        onLoadFailed: root.reset()
    }
    Timer {
        id: handoff
        property var selection
        interval: 8
        onTriggered: {
            const row = selection;
            selection = null;
            root.place(row);
        }
    }
    Timer { id: refresh; interval: 90; onTriggered: root.fetch() }
    Timer { id: deadline; interval: 30000; onTriggered: root.cancel() }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.locking = true; root.cancel(); }
        function onLockedChanged(): void {
            root.cancel();
            if (!SessionManager.locked) root.locking = false;
        }
    }
    Connections {
        target: Hyprland
        enabled: !!root.token
        function onRawEvent(event: HyprlandEvent): void {
            if (["monitorremoved", "monitoradded", "workspace", "workspacev2", "sessionlock", "activespecial"].includes(event.name))
                root.cancel();
            else if (["openwindow", "closewindow", "movewindow", "changefloatingmode", "fullscreen"].includes(event.name)) {
                root.scheduleRefresh();
            }
        }
    }

    LazyLoader {
        active: root.opened
        PanelWindow {
            id: surface
            screen: root.display
            color: "transparent"
            WlrLayershell.namespace: "aetheris-pareja"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors.top: true
            anchors.left: true
            margins.top: root.target.y
            margins.left: root.target.x
            implicitWidth: root.target.width
            implicitHeight: root.target.height
            SnapChoices {
                anchors.fill: parent
                rows: root.rows
                positions: root.positions
                slot: Qt.rect(root.target.x / Math.max(1, root.display?.width ?? 1),
                              root.target.y / Math.max(1, root.display?.height ?? 1),
                              root.target.width / Math.max(1, root.display?.width ?? 1),
                              root.target.height / Math.max(1, root.display?.height ?? 1))
                onChosen: (index, position) => root.choose(index, position)
                onHeld: pressed => root.hold(pressed)
                onCancelled: root.cancel()
            }
        }
    }
}

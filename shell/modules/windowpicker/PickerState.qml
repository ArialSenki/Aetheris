pragma ComponentBehavior: Bound

import QtQuick

// No window objects survive dismissal. Each reply belongs to exactly one request.
QtObject {
    id: root

    required property bool locked
    property var monitors: []
    property int serial: 0
    // A layershell overlay may restore focus to the window under the pointer
    // before Hyprland activates our choice. Preserve only the last ID pair.
    property string sourceId
    property string lastTarget
    property string lastSource

    function remember(address: string, pid: int): void {
        const id = address + "/" + pid;
        if (sourceId && sourceId !== id) {
            lastSource = sourceId;
            lastTarget = id;
        }
    }
    property bool minimizedOnly: false
    property bool loading: false
    property bool opened: false
    property bool altMode: false
    property bool waitForHold: false
    readonly property bool showPanel: opened && !waitForHold && !locked
    property int steps: 0
    property bool acceptOnLoad: false
    property var rows: []
    property int index: 0
    readonly property bool active: loading || opened

    signal requested(int token)
    signal selected(int token, string address, int pid)

    onLockedChanged: if (locked) {
        sourceId = lastSource = lastTarget = "";
        cancel();
    }

    function cancel(): void {
        ++serial;
        opened = false;
        loading = false;
        minimizedOnly = false;
        altMode = false;
        waitForHold = false;
        acceptOnLoad = false;
        steps = 0;
        index = 0;
        rows = [];
    }

    function begin(delta: int): void {
        if (locked)
            return;
        if (opened) {
            move(delta);
            return;
        }
        if (loading) {
            steps += delta;
            return;
        }
        steps = delta;
        altMode = delta !== 0;
        loading = true;
        requested(++serial);
    }

    function move(delta: int): void {
        if (!locked && opened && rows.length)
            index = ((index + delta) % rows.length + rows.length) % rows.length;
    }

    function releaseAlt(): void {
        if (altMode)
            accept();
    }

    function checkHold(held: bool): void {
        if (!waitForHold || !active || locked || !altMode || acceptOnLoad)
            return;
        if (held) waitForHold = false;
        else releaseAlt();
    }

    function accept(): void {
        if (locked)
            return;
        if (loading) {
            acceptOnLoad = true;
            return;
        }
        if (opened)
            choose(index);
    }

    function choose(i: int): void {
        const row = rows[i];
        if (!row || !opened || locked)
            return;
        cancel();
        selected(serial, row.address, row.pid);
    }

    // HyprExtras passes JSON arrays as Qt sequence wrappers (QVariantList).
    // They implement array methods but Array.isArray() returns false.
    function clientList(value: var): var {
        return typeof value?.filter === "function" ? Array.from(value) : [];
    }

    // Hyprland marks normal windows underneath fullscreen as unable to
    // receive pointer input. Keyboard activation can still bring them back.
    function workspaceKey(c) {
        const ws = c?.workspace?.id ?? c?.workspace?.name;
        return ws != null && c?.monitor != null ? c.monitor + "/" + ws : "";
    }

    function covers(clients) {
        return new Set(clients.filter(c => c?.mapped && !c.hidden && c.fullscreen >= 1)
            .map(workspaceKey).filter(Boolean));
    }

    function eligible(client, covered) {
        const minimized = /^special:aetheris-min-[1-9][0-9]*-[01]$/.test(client?.workspace?.name || "") && client.pid > 0;
        if (client?.acceptsInput === false && !minimized && !(client.visible === false &&
                !client.allowedOverFullscreen && !client.fullscreen && client.pid > 0 &&
                covered?.has(workspaceKey(client)))) return false;
        if ((client?.class === "steam" &&
                (/^(notificationtoasts_|steamwebhelper$|about:blank\?createflags=)/i.test(client.title || "") ||
                 /^notificationtoasts_/i.test(client.initialTitle || "")))) return false;
        if (minimizedOnly && !minimized) return false;
        return !!client?.mapped && !client.hidden && /^0x[0-9a-f]+$/i.test(client.address) &&
            !!(client.class || client.initialClass || client.title);
    }

    function present(token: int, lockState: var, clients: var, activeWindow: var): void {
        if (token !== serial || !active)
            return;
        if (locked || lockState?.locked !== false) {
            cancel();
            return;
        }

        // Preserve the order while navigating, even if a title or workspace changes.
        const existing = new Map(rows.map((row, i) => [row.address, i]));
        const current = rows[index]?.address ?? activeWindow?.address;
        if (!opened) {
            sourceId = activeWindow?.address ? activeWindow.address + "/" + (Number(activeWindow.pid) || 0) : "";
            if (sourceId !== lastTarget) lastSource = lastTarget = "";
        }
        const candidates = clientList(clients);
        const covered = covers(candidates);
        const items = candidates.filter(c => eligible(c, covered)).map(c => {
            const ws = c.workspace?.name || c.workspace?.address || c.workspace?.id;
            const mini = /^special:aetheris-min-([0-9]+)-[01]$/.exec(String(ws));
            const app = c.class || c.initialClass || "";
            return {
                address: c.address,
                pid: Number(c.pid) || 0,
                app: app,
                title: (c.title || c.initialTitle || app).replace(/[\r\n\t]+/g, " "),
                workspace: mini ? "Minimizada · Escritorio " + mini[1] : !ws ? "" : /^special:/.test(ws) ? "Especial · " + String(ws).slice(8) : "Escritorio " + ws,
                monitor: monitors.length > 1 ? monitors.find(m => m.id === c.monitor)?.name ?? "" : "",
                floating: !!c.floating,
                rank: existing.get(c.address) ?? (existing.size + (c.address === activeWindow?.address ? -2 :
                    !opened && c.address + "/" + (Number(c.pid) || 0) === lastSource ? -1 :
                    Number.isInteger(c.focusHistoryID) && c.focusHistoryID >= 0 ? c.focusHistoryID : clients.length))
            };
        }).sort((a, b) => a.rank - b.rank);
        if (!items.length) {
            cancel();
            return;
        }

        const position = items.findIndex(row => row.address === current);
        // From an empty workspace, the first forward step selects the most recent window.
        const initial = position >= 0 ? position : !opened && steps > 0 ? -1 : Math.min(index, items.length - 1);
        rows = items;
        index = ((initial + steps) % items.length + items.length) % items.length;
        steps = 0;
        if (acceptOnLoad) {
            const choice = items[index];
            cancel();
            selected(serial, choice.address, choice.pid);
            return;
        }
        opened = true;
        loading = false;
    }

    function validTarget(token: int, address: string, pid: int, lockState: var, clients: var): bool {
        if (token !== serial || active || locked || lockState?.locked !== false) return false;
        const candidates = clientList(clients);
        const target = candidates.find(c => c?.address === address && (Number(c.pid) || 0) === pid);
        return !!target && eligible(target, covers(candidates));
    }
}

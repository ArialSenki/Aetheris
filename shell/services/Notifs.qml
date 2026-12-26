pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.State
import qs.components.misc
import qs.services
import qs.utils

Singleton {
    id: root

    property list<NotifData> list: []
    readonly property list<NotifData> notClosed: list.filter(n => !n.closed)
    readonly property list<NotifData> popups: notClosed.filter(n => n.popup)

    property bool loaded
    property double now: Date.now()

    // One shared clock, including restored notifications. No timer per age label.
    Timer {
        interval: 30000
        triggeredOnStart: true
        repeat: true
        running: root.list.length > 0
        onTriggered: root.now = Date.now()
    }

    // Multiple delegates can finish their exit animations in the same frame.
    // Detach all unlocked entries together, then dismiss the native objects.
    function releaseClosed(): void {
        const released = [];
        const keep = [];
        for (const n of list) {
            if (n.closed && !n.locks.size)
                released.push(n);
            else
                keep.push(n);
        }
        if (!released.length)
            return;
        list = keep;
        for (const n of released) {
            if (n.notification?.tracked)
                n.notification.dismiss();
            n.destroy();
        }
    }

    // Keep an accepted batch alive when the drawer closes or changes screen.
    // The snapshot excludes messages arriving after the user's first click.
    readonly property bool clearing: clearBatch.running
    function clearSnapshot(snapshot: var): void {
        const queued = new Set(clearBatch.pending.slice(clearBatch.cursor));
        for (const n of snapshot)
            if (n && !n.closed)
                queued.add(n);
        clearBatch.cursor = 0;
        clearBatch.pending = [...queued];
        if (queued.size && !clearBatch.running)
            clearBatch.start();
    }

    Timer {
        id: clearBatch
        property var pending: []
        property int cursor
        interval: 20
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const end = Math.min(pending.length, cursor + 12);
            for (let i = cursor; i < end; i++) {
                const n = pending[i];
                if (n && !n.closed)
                    n.close();
            }
            cursor = end;
            if (cursor === pending.length) {
                stop();
                pending = [];
                cursor = 0;
            }
        }
    }

    function requestSave(): void {
        if (loaded && !saveTimer.running)
            saveTimer.start();
    }

    function hasFullscreen(): bool {
        for (const monitor of Hypr.monitors.values) {
            if (monitor?.activeWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1))
                return true;
        }
        return false;
    }

    function shouldShowPopup(): bool {
        if (PersistentState.doNotDisturb || ShellState.anySidebarOpen())
            return false;
        if (GlobalConfig.notifs.fullscreen === NotifsFullscreen.Off && hasFullscreen())
            return false;
        return true;
    }

    onListChanged: requestSave()

    Connections {
        function onDoNotDisturbChanged(): void {
            if (PersistentState.doNotDisturb)
                root.popups.slice().forEach(n => n.popup = false);

            if (!GlobalConfig.utilities.toasts.dndChanged)
                return;

            if (PersistentState.doNotDisturb)
                Toaster.toast(Tr.tr("Do not disturb enabled"), Tr.tr("Popup notifications are now disabled"), "do_not_disturb_on");
            else
                Toaster.toast(Tr.tr("Do not disturb disabled"), Tr.tr("Popup notifications are now enabled"), "do_not_disturb_off");
        }

        target: PersistentState
    }

    Timer {
        id: saveTimer

        interval: 1000
        onTriggered: storage.setText(JSON.stringify(root.notClosed.map(n => ({
                    time: n.time,
                    notificationId: n.notificationId,
                    summary: n.summary,
                    body: n.body,
                    appIcon: n.appIcon,
                    appName: n.appName,
                    image: n.image,
                    expireTimeout: n.expireTimeout,
                    urgency: n.urgency,
                    resident: n.resident
                }))))
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            notif.tracked = true;

            const comp = notifComp.createObject(root, {
                popup: root.shouldShowPopup(),
                notification: notif
            });
            if (comp) root.list = [comp, ...root.list];
        }
    }

    FileView {
        id: storage

        printErrors: false
        path: `${Paths.state}/notifs.json`
        onLoaded: {
            let data;
            try {
                data = JSON.parse(text() || "[]");
            } catch (_) {
                // Keep the unreadable file untouched. Live notices still work.
                console.warn("No se pudo leer el historial de notificaciones.");
                return;
            }
            if (!Array.isArray(data)) {
                console.warn("Formato de historial de notificaciones desconocido.");
                return;
            }

            // Actions need a live D-Bus sender. Never recreate dead buttons
            // or popups from the history, and publish the restored list once.
            const restored = [];
            for (const entry of data) {
                if (!entry || typeof entry !== "object")
                    continue;
                const when = new Date(entry.time);
                if (!Number.isFinite(when.getTime()))
                    continue;
                const properties = {
                    time: when,
                    notificationId: String(entry.notificationId ?? entry.id ?? "")
                };
                for (const key of ["summary", "body", "appIcon", "appName", "image"])
                    if (typeof entry[key] === "string")
                        properties[key] = entry[key];
                if (Number.isInteger(entry.urgency))
                    properties.urgency = entry.urgency;
                if (Number.isFinite(entry.expireTimeout))
                    properties.expireTimeout = entry.expireTimeout;
                properties.resident = !!entry.resident;
                const item = notifComp.createObject(root, properties);
                if (item) restored.push(item);
            }
            const receivedWhileLoading = root.list.length > 0;
            root.list = [...root.list, ...restored].sort((a, b) => b.time - a.time);
            root.loaded = true;
            if (receivedWhileLoading)
                root.requestSave();
        }
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) {
                root.loaded = true;
                root.requestSave();
            }
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "clearNotifs"
        description: "Clear all notifications"
        onPressed: {
            for (const notif of root.list.slice())
                notif.close();
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "toggleDnd"
        description: "Toggle do not disturb"
        onPressed: {
            PersistentState.doNotDisturb = !PersistentState.doNotDisturb;
        }
    }

    IpcHandler {
        function clear(): void {
            for (const notif of root.list.slice())
                notif.close();
        }

        function isDndEnabled(): bool {
            return PersistentState.doNotDisturb;
        }

        function toggleDnd(): void {
            PersistentState.doNotDisturb = !PersistentState.doNotDisturb;
        }

        function enableDnd(): void {
            PersistentState.doNotDisturb = true;
        }

        function disableDnd(): void {
            PersistentState.doNotDisturb = false;
        }

        target: "notifs"
    }

    Component {
        id: notifComp

        NotifData {}
    }
}

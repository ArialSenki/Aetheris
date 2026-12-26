pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.services
import qs.utils

QtObject {
    id: notif

    property bool popup
    property bool closed
    property var locks: new Set()

    property date time: new Date()
    readonly property int ageMins: Math.max(0, Math.floor((Notifs.now - time.getTime()) / 60000))
    readonly property string timeStr: {
        if (ageMins < 1)
            return Tr.tr("now");

        const h = Math.floor(ageMins / 60);
        const d = Math.floor(h / 24);

        if (d > 0)
            return Tr.trCtx("%1d", "abbreviated notification age, days").arg(d);
        if (h > 0)
            return Tr.trCtx("%1h", "abbreviated notification age, hours").arg(h);
        return Tr.trCtx("%1m", "abbreviated notification age, minutes").arg(ageMins);
    }

    property Notification notification
    property string notificationId
    property string summary
    property string body
    property string appIcon
    property string appName
    property string image
    property var hints // Hints are not persisted across restarts
    property real expireTimeout: GlobalConfig.notifs.defaultExpireTimeout
    property int urgency: NotificationUrgency.Normal
    property bool resident
    property bool hasActionIcons
    property list<var> actions

    readonly property bool hasFullscreen: {
        const monitor = Hypr.focusedMonitor;
        const specialWs = Hypr.focusedSpecialWorkspace;
        if (specialWs)
            return specialWs.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1);
        return monitor?.activeWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false;
    }

    readonly property Timer timer: Timer {
        running: notif.popup && !notif.closed
        interval: notif.expireTimeout > 0 ? notif.expireTimeout : notif.hasFullscreen ? GlobalConfig.notifs.fullscreenExpireTimeout : GlobalConfig.notifs.defaultExpireTimeout
        onTriggered: {
            // Always expire if the active workspace has a fullscreen window
            if (GlobalConfig.notifs.expire || notif.hasFullscreen)
                notif.popup = false;
        }
    }

    readonly property LazyLoader dummyImageLoader: LazyLoader {
        active: false

        // qmllint disable uncreatable-type
        PanelWindow {
            // qmllint enable uncreatable-type
            implicitWidth: TokenConfig.sizes.notifs.image
            implicitHeight: TokenConfig.sizes.notifs.image
            color: "transparent"
            mask: Region {}

            Image {
                property bool saving: false
                function tryCache(): void {
                    if (saving || !notif || notif.closed)
                        return;
                    if (status !== Image.Ready || width != TokenConfig.sizes.notifs.image || height != TokenConfig.sizes.notifs.image)
                        return;

                    const cacheKey = notif.appName + notif.summary + notif.notificationId + notif.image;
                    let h1 = 0xdeadbeef, h2 = 0x41c6ce57, ch;
                    for (let i = 0; i < cacheKey.length; i++) {
                        ch = cacheKey.charCodeAt(i);
                        h1 = Math.imul(h1 ^ ch, 2654435761);
                        h2 = Math.imul(h2 ^ ch, 1597334677);
                    }
                    h1 = Math.imul(h1 ^ (h1 >>> 16), 2246822507);
                    h1 ^= Math.imul(h2 ^ (h2 >>> 13), 3266489909);
                    h2 = Math.imul(h2 ^ (h2 >>> 16), 2246822507);
                    h2 ^= Math.imul(h1 ^ (h1 >>> 13), 3266489909);
                    const hash = (h2 >>> 0).toString(16).padStart(8, 0) + (h1 >>> 0).toString(16).padStart(8, 0);

                    const cache = `${Paths.notifimagecache}/${hash}.png`;
                    const original = notif.image;
                    saving = true;
                    CUtils.saveItem(this, Qt.resolvedUrl(cache), () => {
                        if (!notif || notif.closed) return;
                        if (original === notif.image) {
                            notif.image = cache;
                            Notifs.requestSave();
                        }
                        notif.dummyImageLoader.active = false;
                        if (original !== notif.image && notif.image !== cache)
                            notif.maybeTriggerDummyImageLoader();
                    });
                }

                anchors.fill: parent
                source: Qt.resolvedUrl(notif.image)
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
                opacity: 0

                onStatusChanged: {
                    if (status === Image.Error)
                        notif.dummyImageLoader.active = false;
                    else
                        tryCache();
                }
                onWidthChanged: tryCache()
                onHeightChanged: tryCache()
            }
        }
    }

    readonly property Connections conn: Connections {
        function onClosed(): void {
            // Quickshell may retain a destroyed notification until our exit
            // animation finishes. Detach now so cleanup cannot dismiss it again.
            notif.notification = null;
            notif.actions = [];
            notif.close();
        }

        function onSummaryChanged(): void {
            notif.summary = notif.notification.summary;
            Notifs.requestSave();
        }

        function onBodyChanged(): void {
            notif.body = notif.notification.body;
            Notifs.requestSave();
        }

        function onAppIconChanged(): void {
            notif.appIcon = notif.notification.appIcon;
            Notifs.requestSave();
        }

        function onAppNameChanged(): void {
            notif.appName = notif.notification.appName;
            Notifs.requestSave();
        }

        function onImageChanged(): void {
            notif.image = notif.notification.image;
            Notifs.requestSave();
            notif.maybeTriggerDummyImageLoader();
        }

        function onExpireTimeoutChanged(): void {
            notif.expireTimeout = notif.notification.expireTimeout;
            Notifs.requestSave();
        }

        function onUrgencyChanged(): void {
            notif.urgency = notif.notification.urgency;
            Notifs.requestSave();
        }

        function onResidentChanged(): void {
            notif.resident = notif.notification.resident;
            Notifs.requestSave();
        }

        function onHasActionIconsChanged(): void {
            notif.hasActionIcons = notif.notification.hasActionIcons;
        }

        function onActionsChanged(): void {
            notif.actions = (notif.notification.actions as Array).map(a => ({
                        identifier: a.identifier,
                        text: a.text,
                        invoke: () => a.invoke()
                    }));
        }

        function onHintsChanged(): void {
            notif.hints = notif.notification.hints;
        }

        target: notif.notification
    }

    function maybeTriggerDummyImageLoader(): void {
        if (image && !image.startsWith("image://icon/") && !image.startsWith(Paths.notifimagecache))
            dummyImageLoader.active = true;
    }

    function lock(item: Item): void {
        locks.add(item);
    }

    function unlock(item: Item): void {
        locks.delete(item);
        if (closed && locks.size === 0)
            Qt.callLater(Notifs.releaseClosed);
    }

    function close(): void {
        if (closed)
            return;
        closed = true;
        popup = false;
        timer.stop();
        if (locks.size === 0)
            Qt.callLater(Notifs.releaseClosed);
    }

    Component.onCompleted: {
        if (!notification)
            return;

        notificationId = notification.id;
        summary = notification.summary;
        body = notification.body;
        appIcon = notification.appIcon;
        appName = notification.appName;
        image = notification.image;
        maybeTriggerDummyImageLoader();
        expireTimeout = notification.expireTimeout;
        hints = notification.hints;
        urgency = notification.urgency;
        resident = notification.resident;
        hasActionIcons = notification.hasActionIcons;

        actions = (notification.actions as Array).map(a => ({
                    identifier: a.identifier,
                    text: a.text,
                    invoke: () => a.invoke()
                }));
    }
}

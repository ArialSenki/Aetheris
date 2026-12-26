pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.modules.launcher.services as Launcher
import qs.modules.windowpicker as Picker
import qs.services
import qs.utils

StyledRect {
    id: root

    required property Item bar
    required property int maxHeight
    readonly property var monitor: bar.screen ? Hypr.monitorFor(bar.screen) : null
    readonly property int cell: Math.max(34, Math.min(44, bar.profile.width))
    readonly property int inset: 3
    readonly property alias items: icons
    readonly property var groups: {
        if (eligibility.locked || bar.fullscreen || !monitor) return new Map();
        const clients = Hypr.toplevels.values.map(t => t.lastIpcObject);
        const origins = new Map();
        for (const ws of Hypr.workspaces.values) {
            const info = ws.lastIpcObject;
            if (info?.id > 0) origins.set(String(info.id), info.monitorID ?? ws.monitor?.id);
        }
        return collect(clients, monitor.id, origins, Hypr.activeToplevel?.lastIpcObject?.address);
    }
    readonly property var keys: [...groups.keys()]
    readonly property int capacity: Math.max(0, Math.floor((maxHeight - inset * 2) / cell))
    readonly property int nonAnimHeight: Math.min(capacity, keys.length) * cell + (capacity && keys.length ? inset * 2 : 0)

    // Match Alt+Tab's coverage and minimized-window rules. No polling, title
    // history, screenshots or shell processes are needed for this model.
    Picker.PickerState {
        id: eligibility
        locked: SessionManager.locked
    }

    function collect(clients, output, origins, focused) {
        const grouped = new Map();
        for (const id of TaskPins.visibleIds)
            grouped.set("app:" + id, { entry: TaskPins.applications.get(id), windows: [] });
        const covered = eligibility.covers(clients);
        const resolved = new Map();
        for (const c of clients) {
            if (!eligibility.eligible(c, covered) || !(c.pid > 0) || !c.class ||
                c.tags?.some(tag => /^xwl_popup|^aetheris-(mo2-)?dialog/.test(tag)) ||
                /^(pinentry|polkit-|org\.freedesktop\.impl\.portal)/.test(c.class)) continue;
            const ws = String(c.workspace?.name ?? c.workspace?.id ?? "");
            const minimized = /^(?:special:)?aetheris-min-([0-9]+)-[01]$/.exec(ws);
            if ((minimized ? origins.get(minimized[1]) ?? c.monitor : c.monitor) !== output) continue;

            const organizer = Hypr.isOrganizer(c);
            const lookup = (organizer ? "mo2:" : "class:") + c.class;
            if (!resolved.has(lookup)) resolved.set(lookup, TaskPins.resolve(c.class, organizer));
            const entry = resolved.get(lookup);
            const key = entry ? "app:" + entry.id : "class:" + c.class;
            if (!grouped.has(key)) grouped.set(key, { entry: entry, windows: [] });
            const label = minimized ? minimized[1] : ws;
            grouped.get(key).windows.push({
                address: c.address, pid: c.pid, stable: String(c.stableId ?? ""),
                identity: [c.address, c.pid, c.stableId].join("/"),
                app: c.class, title: (c.title || c.initialTitle || c.class).replace(/[\r\n\t]+/g, " "),
                workspace: label.startsWith("special:") ? "Especial · " + label.slice(8) : "Escritorio " + label,
                focused: !minimized && c.address === focused, minimized: !!minimized,
                canMinimize: !minimized && c.fullscreen !== 2 && !label.startsWith("special:") && !c.pinned
                    && c.contentType !== "game" && !["org.quickshell", "gamescope"].includes(c.class)
                    && (!/^steam_(app_|proton)/.test(c.class) || Hypr.isOrganizer(c))
            });
        }
        return grouped;
    }

    function reveal(item: Item): void {
        if (!item || !item.parent || viewport.height <= 0) return;
        // The target position may still be animating after a pin moves.
        const position = keys.indexOf(item.modelData);
        if (position < 0) return;
        const top = position * cell;
        viewport.contentY = Math.max(0, Math.min(top, Math.max(top + cell - viewport.height, viewport.contentY)));
    }
    function wheel(delta: real): void {
        if (!delta || viewport.contentHeight <= viewport.height || root.bar.popouts.pinnedPreview) return;
        viewport.contentY = Math.min(viewport.contentHeight - viewport.height,
                                    Math.max(0, viewport.contentY + (delta < 0 ? cell : -cell)));
    }

    implicitWidth: bar.profile.width
    implicitHeight: nonAnimHeight
    Behavior on implicitHeight {
        enabled: !Motion.reduced && !root.bar.fullscreen
        NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic }
    }
    radius: Math.min(width, height) / 2
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 1
        radius: 2
        width: 2
        height: Math.max(8, viewport.height * viewport.height / Math.max(1, viewport.contentHeight))
        y: root.inset + viewport.contentY * (viewport.height - height) / Math.max(1, viewport.contentHeight - viewport.height)
        visible: viewport.height > 0 && viewport.contentHeight > viewport.height
        color: Colours.palette.m3primary
        opacity: .7
        z: 1
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.topMargin: root.inset
        anchors.bottomMargin: root.inset
        clip: true
        interactive: false
        contentWidth: width
        contentHeight: icons.implicitHeight
        function clampPosition(): void {
            contentY = Math.max(0, Math.min(contentY, contentHeight - height));
        }
        onContentHeightChanged: clampPosition()
        onHeightChanged: clampPosition()
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: icons
            width: viewport.width
            move: Transition {
                enabled: !Motion.reduced
                NumberAnimation { property: "y"; duration: Motion.ms(150); easing.type: Easing.OutCubic }
            }
            add: Transition {
                enabled: Motion.transition !== "none"
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.ms(105) }
            }
            Repeater {
                model: ScriptModel { values: root.keys }
                delegate: Item {
                    id: task
                    required property string modelData
                    readonly property var group: root.groups.get(modelData)
                    readonly property var entry: group?.entry ?? null
                    readonly property var windows: group?.windows ?? []
                    readonly property string label: entry?.name ?? windows[0]?.app ?? ""
                    readonly property int screenWidth: root.bar.screen?.width ?? 0
                    readonly property int screenHeight: root.bar.screen?.height ?? 0
                    readonly property int ordinal: entry ? TaskPins.visibleIds.indexOf(entry.id) : -1
                    readonly property bool pinned: ordinal >= 0
                    readonly property bool canPin: !!entry && TaskPins.writable
                    readonly property bool canMoveUp: canPin && ordinal > 0
                    readonly property bool canMoveDown: canPin && pinned && ordinal < TaskPins.visibleIds.length - 1
                    readonly property bool running: windows.length > 0
                    readonly property bool focused: windows.some(w => w.focused)
                    readonly property bool minimized: running && windows.every(w => w.minimized)
                    readonly property string iconUrl: entry?.icon ? Icons.entryIcon(entry)
                        : Icons.getAppIcon(windows[0]?.app ?? "", "application-x-executable")
                    readonly property string issue: TaskPins.issue
                    readonly property bool previewed: root.bar.selectedItem === task

                    function dismiss(): void {
                        if (previewed) root.bar.popouts.close();
                    }
                    function preview(explicit = false) {
                        if (!group || eligibility.locked) return;
                        root.bar.popouts.task = task;
                        root.bar.showPopout("task", task);
                        if (explicit) root.bar.popouts.keepPreview = true;
                    }
                    function launch(): void {
                        if (!entry || eligibility.locked) return;
                        dismiss();
                        Launcher.Apps.launch(entry);
                    }
                    function activate(row, toggle): void {
                        if (!row || eligibility.locked || !windows.some(w => w.identity === row.identity)) return;
                        dismiss();
                        const address = row.address, pid = row.pid, stable = row.stable;
                        if (!/^0x[0-9a-f]{1,16}$/i.test(address) || !Number.isInteger(pid) || pid <= 0 ||
                            !/^[0-9a-f]{1,16}$/i.test(stable)) return;
                        const minimize = toggle && row.focused && row.canMinimize;
                        Hypr.extras.batchRequest(["j/locked", "j/clients"], (lock, clients) => {
                            if (SessionManager.locked || lock?.locked !== false || !clients?.some(c =>
                                c.address === address && c.pid === pid && String(c.stableId) === stable && c.mapped && !c.hidden)) return;
                            Hypr.extras.batchMessage([minimize
                                ? 'eval aetheris_task_minimize("' + address + '",' + pid + ',"' + stable + '")'
                                : 'eval aetheris_front("' + address + '",' + pid + ')']);
                        });
                    }
                    function primary(): void {
                        if (!running) launch();
                        else if (windows.length === 1) activate(windows[0], true);
                        else preview(true);
                    }
                    function togglePin(): void {
                        if (!canPin) return;
                        if (pinned && !running) dismiss();
                        else if (previewed) root.bar.popouts.keepPreview = true;
                        TaskPins.toggle(entry.id);
                    }
                    function movePin(step): void {
                        if (!canPin) return;
                        if (previewed) root.bar.popouts.keepPreview = true;
                        TaskPins.move(entry.id, step);
                        Qt.callLater(() => root.reveal(task));
                    }

                    objectName: "taskIcon-" + modelData
                    width: icons.width
                    height: root.cell
                    Accessible.role: Accessible.Button
                    Accessible.name: label + (minimized ? " · Minimizada" : focused ? " · Activa" :
                        !running ? " · Anclada" : windows.length > 1 ? " · " + windows.length + " ventanas" : " · Abierta")
                    Accessible.description: "Botón derecho para ver ventanas y opciones"
                    Accessible.onPressAction: primary()
                    onFocusedChanged: if (focused) Qt.callLater(() => root.reveal(task))

                    StyledRect {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: task.focused ? Colours.palette.m3secondaryContainer : Colours.palette.m3primary
                        opacity: task.focused ? 1 : task.previewed ? .13 : 0
                        radius: height / 2
                        Behavior on opacity {
                            enabled: Motion.transition !== "none"
                            NumberAnimation { duration: Motion.ms(100) }
                        }
                    }
                    StateLayer {
                        id: hit
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        radius: height / 2
                        onClicked: event => {
                            if (event.button === Qt.RightButton) task.preview(true);
                            else if (event.button === Qt.MiddleButton && task.entry) task.launch();
                            else task.primary();
                        }
                    }
                    Item {
                        anchors.centerIn: parent
                        width: Math.round(Math.min(parent.width, parent.height) * .54)
                        height: width
                        opacity: task.minimized ? .66 : 1
                        scale: 1 + Motion.distance(hit.pressed ? -.09 : hit.containsMouse ? .06 : 0)
                        Behavior on scale { Anim { type: Anim.FastSpatial } }
                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: icon.status !== Image.Ready
                            text: "apps"
                            color: Colours.palette.m3onSurfaceVariant
                        }
                        IconImage {
                            id: icon
                            anchors.fill: parent
                            source: task.iconUrl
                            asynchronous: true
                        }
                    }
                    StyledRect {
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.bar.profile.right ? parent.width - width - 2 : 2
                        width: 3
                        height: task.focused ? 16 : task.minimized ? 4 : 8
                        visible: task.running
                        radius: 2
                        color: task.focused ? Colours.palette.m3primary : Colours.palette.m3outline
                        Behavior on height { enabled: !Motion.reduced; Anim { type: Anim.FastSpatial } }
                    }
                    StyledRect {
                        visible: task.windows.length > 1
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 1
                        color: Colours.palette.m3primary
                        radius: height / 2
                        width: Math.max(height, count.implicitWidth + 6)
                        height: 15
                        StyledText {
                            id: count
                            anchors.centerIn: parent
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Colours.palette.m3onPrimary
                            text: task.windows.length > 99 ? "99+" : String(task.windows.length)
                        }
                    }
                }
            }
        }
    }
}

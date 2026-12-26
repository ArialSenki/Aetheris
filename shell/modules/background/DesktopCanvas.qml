pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Services
import Caelestia.State
import qs.components
import qs.services
import qs.utils

Item {
    id: root
    required property ShellScreen screen
    required property Item wallpaper
    property string connector: screen?.name ?? ""
    property string previousConnector
    readonly property var preferences: DesktopSettings.profile(connector)
    readonly property var edge: EdgeSettings.profile(screen)
    readonly property var monitor: screen ? Hypr.monitorFor(screen) : null
    readonly property bool suspended: !screen || SessionManager.locked || RuntimeState.gameMode ||
        (!!monitor && Hypr.hasFullscreenWindow(monitor))
    readonly property bool covered: suspended || (monitor?.activeWorkspace?.toplevels.values.some(t =>
        !t.lastIpcObject?.hidden && t.lastIpcObject?.fullscreen === 1) ?? false)
    readonly property bool editing: DesktopSettings.editing(connector)
    readonly property bool menuOpen: !!connector && DesktopSettings.menuScreen === connector
    readonly property int rail: Strings.testRegexList(Config.bar.excludedScreens, connector)
        ? 0 : edge.width + Math.max(Tokens.padding.small, Config.border.thickness)
    readonly property int inset: Math.max(Config.border.thickness, Tokens.padding.extraLargeIncreased)
    readonly property var elements: {
        if (suspended || preferences.clean) return [];
        const ids = DesktopSettings.widgets.filter(id => preferences[id]);
        if (preferences.icons) {
            for (const link of preferences.shortcuts)
                ids.push(DesktopSettings.shortcutKey(link.type,link.value));
        }
        return ids;
    }

    enabled: !suspended
    clip: true
    function dismiss(): void {
        if (menuOpen) DesktopSettings.menuScreen = "";
    }
    function finish(): void {
        dismiss();
        DesktopSettings.edit(connector, false);
    }
    function clearConnector(name) {
        if (!name) return;
        if (DesktopSettings.menuScreen === name) DesktopSettings.menuScreen = "";
        DesktopSettings.edit(name,false);
    }
    onConnectorChanged: {
        if (previousConnector !== connector) clearConnector(previousConnector);
        previousConnector = connector;
    }
    onSuspendedChanged: if (suspended) finish()
    Component.onDestruction: clearConnector(previousConnector)
    Connections {
        target: Hypr
        function onActiveToplevelChanged(): void { root.dismiss(); }
        function onFocusedWorkspaceChanged(): void { root.dismiss(); }
    }
    Connections {
        target: ShellState
        function onAnyMenuChanged(): void { if (ShellState.anyMenu) root.dismiss(); }
    }

    function showMenu(point, tile) {
        if (suspended || !connector) return;
        menu.origin = point;
        menu.targetId = tile;
        menu.section = "";
        DesktopSettings.menuScreen = connector;
    }

    // Reject overlaps when enabling widgets or changing screen geometry.
    // Saved coordinates take precedence; unplaced items use nearby free slots.
    function arrange(width, height, rows, clockPosition, positions) {
        const placed = [];
        const output = new Map();
        const gap = 12;
        const anchors = {
            calendar:[1,0], performance:[1,.5], media:[1,1],
            clock:[clockPosition.endsWith("left") ? 0 : clockPosition.endsWith("right") ? 1 : .5,
                   clockPosition.startsWith("top") ? 0 : clockPosition.startsWith("bottom") ? 1 : .5]
        };
        // Preserve the model order even when delegates finish asynchronous
        // loading in a different order on each monitor.
        const ordered = rows.filter(r => positions[r.key]).concat(rows.filter(r => !positions[r.key]));
        for (const row of ordered) {
            if (!(row.w > 0 && row.h > 0)) continue;
            const maxX = Math.max(0, width - row.w), maxY = Math.max(0, height - row.h);
            const seed = positions[row.key] || anchors[row.key] || [0,0];
            const base = { x:Math.round(maxX * seed[0]), y:Math.round(maxY * seed[1]) };
            let best = null, cost = Infinity;
            function trySlot(x,y) {
                if (x < 0 || y < 0 || x > maxX || y > maxY) return;
                const d = (x - base.x)**2 + (y - base.y)**2;
                if (d >= cost || placed.some(p => x < p.x + p.w + gap && x + row.w + gap > p.x &&
                        y < p.y + p.h + gap && y + row.h + gap > p.y)) return;
                best = { x,y,w:row.w,h:row.h };
                cost = d;
            }
            trySlot(base.x,base.y);
            if (!best) {
                for (const p of placed) {
                    const x = Math.min(maxX,p.x), y = Math.min(maxY,p.y);
                    trySlot(x,p.y+p.h+gap);
                    trySlot(x,p.y-gap-row.h);
                    trySlot(p.x+p.w+gap,y);
                    trySlot(p.x-gap-row.w,y);
                }
                trySlot(0,0); trySlot(maxX,0); trySlot(0,maxY); trySlot(maxX,maxY);
            }
            if (best) {
                placed.push(best);
                output.set(row.key,best);
            }
        }
        return output;
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton) root.showMenu(Qt.point(event.x, event.y), "");
            else {
                root.dismiss();
                if (root.editing) root.finish();
            }
        }
    }

    Item {
        id: field
        anchors.fill: parent
        anchors.margins: root.inset
        anchors.leftMargin: root.inset + (root.edge.right ? 0 : root.rail)
        anchors.rightMargin: root.inset + (root.edge.right ? root.rail : 0)
        readonly property var positions: {
            const rows = [];
            for (let i=0; i<tiles.count; ++i) {
                const child = tiles.itemAt(i);
                if (child) rows.push({key:child.modelData,w:child.width,h:child.height});
            }
            return root.arrange(width,height,rows,root.Config.background.desktopClock.position,root.preferences.positions);
        }

        Repeater {
            id: tiles
            model: ScriptModel { values: root.elements }
            delegate: Item {
                id: tile
                required property string modelData
                readonly property var location: field.positions.get(modelData)
                readonly property var link: root.preferences.shortcuts.find(link => DesktopSettings.shortcutKey(link.type,link.value) === modelData) ?? null
                property bool displayed: false
                onVisibleChanged: {
                    if (visible) Qt.callLater(() => { if (visible) displayed = true; });
                    else displayed = false;
                }
                opacity: displayed ? 1 : 0
                Behavior on opacity {
                    enabled: Motion.transition !== "none"
                    NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic }
                }
                property bool dragging: false
                readonly property bool moving: dragging && root.editing
                property point pointerOrigin
                property point initial
                property point dragged
                readonly property real fit: Math.min(1, field.width / Math.max(1, content.width), field.height / Math.max(1, content.height))
                objectName: "desktopTile-" + modelData
                width: Math.ceil(content.width * fit)
                height: Math.ceil(content.height * fit)
                visible: !!location && content.status === Loader.Ready
                x: moving ? dragged.x : location?.x ?? 0
                y: moving ? dragged.y : location?.y ?? 0
                z: moving ? 2 : 1
                Behavior on x { enabled: !tile.moving && tile.displayed && !Motion.reduced; NumberAnimation { duration: Motion.ms(175); easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !tile.moving && tile.displayed && !Motion.reduced; NumberAnimation { duration: Motion.ms(175); easing.type: Easing.OutCubic } }
                Loader {
                    id: content
                    asynchronous: true
                    scale: tile.fit
                    transformOrigin: Item.TopLeft
                    enabled: !root.editing && !root.menuOpen
                    sourceComponent: tile.modelData === "clock" ? clock : card
                }
                Component {
                    id: clock
                    DesktopClock {
                        wallpaper: root.wallpaper
                        absX: tile.x + field.x
                        absY: tile.y + field.y
                    }
                }
                Component {
                    id: card
                    DesktopCard {
                        kind: tile.modelData
                        sampling: !root.covered
                        link: tile.link
                        screen: root.screen
                    }
                }
                StyledRect {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: Tokens.rounding.extraLarge
                    color: Qt.alpha(Colours.palette.m3primary, tile.moving ? .13 : .04)
                    border.width: 2
                    border.color: Colours.palette.m3primary
                    opacity: root.editing ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { enabled: Motion.transition !== "none"; NumberAnimation { duration: Motion.ms(120) } }
                    MaterialIcon {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 7
                        text: "drag_indicator"
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.small
                    }
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    acceptedButtons: root.editing ? Qt.LeftButton | Qt.RightButton : Qt.RightButton
                    cursorShape: root.editing ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                    onPressed: event => {
                        tile.pointerOrigin = mapToItem(field,event.x,event.y);
                        const at = tile.location;
                        tile.initial = Qt.point(at?.x ?? 0, at?.y ?? 0);
                        tile.dragged = tile.initial;
                        tile.dragging = event.button === Qt.LeftButton && root.editing;
                    }
                    onPositionChanged: event => {
                        if (!root.editing || !(pressedButtons & Qt.LeftButton)) return;
                        const p = mapToItem(field,event.x,event.y);
                        const x = tile.initial.x + p.x - tile.pointerOrigin.x;
                        const y = tile.initial.y + p.y - tile.pointerOrigin.y;
                        tile.dragged = Qt.point(Math.round(Math.min(Math.max(0,x),field.width - tile.width)),
                                                Math.round(Math.min(Math.max(0,y),field.height - tile.height)));
                    }
                    onCanceled: tile.dragging = false
                    onReleased: event => {
                        tile.dragging = false;
                        if (event.button !== Qt.LeftButton || !root.editing) return;
                        DesktopSettings.place(root.connector,tile.modelData,
                            tile.dragged.x / Math.max(1,field.width - tile.width),
                            tile.dragged.y / Math.max(1,field.height - tile.height));
                    }
                    onClicked: event => {
                        if (event.button === Qt.RightButton)
                            root.showMenu(mapToItem(root,event.x,event.y),tile.modelData);
                    }
                }
            }
        }
    }

    StyledRect {
        id: editBar
        anchors.horizontalCenter: field.horizontalCenter
        anchors.bottom: field.bottom
        visible: root.editing
        radius: height / 2
        color: Colours.palette.m3surfaceContainerHigh
        width: controls.implicitWidth + 32
        height: 46
        RowLayout {
            id: controls
            anchors.centerIn: parent
            spacing: 14
            MaterialIcon { text: "open_with"; color: Colours.palette.m3primary }
            StyledText { text: "Arrastra para colocar"; font: Tokens.font.label.large }
            StyledRect {
                implicitWidth: 76
                implicitHeight: 34
                radius: 17
                color: Colours.palette.m3primaryContainer
                StyledText { anchors.centerIn: parent; text: "Listo"; color: Colours.palette.m3onPrimaryContainer }
                StateLayer {
                    Accessible.role: Accessible.Button
                    Accessible.name: "Terminar edición"
                    Accessible.onPressAction: root.finish()
                    onClicked: root.finish()
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.menuOpen
        acceptedButtons: Qt.AllButtons
        onClicked: event => {
            if (event.button === Qt.RightButton) root.showMenu(Qt.point(event.x,event.y),"");
            else root.dismiss();
        }
    }
    DesktopMenu {
        id: menu
        desktop: root
        area: field
    }
}

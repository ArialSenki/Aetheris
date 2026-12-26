pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.nexus
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root
    title: "Pantalla"
    summary: screens.length > 1 ? screens.length + " pantallas · Arrastra las pantallas para ordenarlas" : "Resolución, frecuencia y brillo"
    readonly property var proc: DisplayState
    property bool warning: false
    readonly property bool internal: /^(eDP|LVDS)/.test(screenInfo.name || "")
    readonly property bool hasLight: !!light && (light.isDdc || light.isAppleDisplay || internal)
    readonly property string currentMode: screenInfo.mode ?? ""
    function rateLabel(value: string): string {
        const rate = Number(value.split("@")[1]);
        return Number.isFinite(rate) ? rate.toLocaleString(Qt.locale("es_ES"), "f", 2) + " Hz" : "—";
    }
    property var screens: []
    property var screenInfo: ({})
    property string mode: ""
    property real factor: 1
    property int rotationIndex: 0
    property int adaptive: 0
    readonly property int secondsLeft: DisplayState.secondsLeft
    property string notice: ""
    readonly property var light: Brightness.getMonitor(screenInfo.name || "active")
    readonly property string res: mode.split("@")[0]
    readonly property var modes: screenInfo.modes || []
    property string savedPrimary: ""
    property string primary: ""
    readonly property string effectivePrimary: {
        const chosen = diagram.items.find(m => m.name === primary);
        return (chosen || diagram.items.find(m => m.x === 0 && m.y === 0) || diagram.items[0])?.name || "";
    }
    readonly property bool dirty: !!screenInfo.name && (screenDirty || primary !== savedPrimary)
    readonly property bool screenDirty: !!screenInfo.name && (side !== "keep" || mode !== screenInfo.mode || factor !== screenInfo.scale || rotationIndex !== screenInfo.rotation || adaptive !== screenInfo.vrr)
    readonly property var rates: modes.filter(m => m.startsWith(res + "@")).sort((a,b) => Number(a.split("@")[1]) - Number(b.split("@")[1]))
    property string reference: ""
    property string side: "keep"
    property string alignment: "start"
    readonly property var peers: screens.filter(m => m.name !== screenInfo.name && m.mirror === "none")
    readonly property bool moving: side !== "keep" && side !== "mirror"
    readonly property bool horizontal: side === "left" || side === "right"
    readonly property var diagram: {
        const boxes = screens.map((m,i) => {
            const here = m.name === screenInfo.name;
            const size = (here ? mode : m.mode).split("@")[0].split("x").map(Number);
            const scale = here ? factor : m.scale;
            const rotate = (here ? rotationIndex : m.rotation) % 2;
            const xy = m.pos.split("x").map(Number);
            return { id:i, name:m.name, x:xy[0], y:xy[1], w:Math.round(size[rotate]/scale), h:Math.round(size[1-rotate]/scale),
                mirror:here && side !== "keep" ? (side === "mirror" ? reference : "none") : m.mirror };
        });
        const active = boxes.find(b => b.name === screenInfo.name);
        const anchor = boxes.find(b => b.name === reference);
        if (moving && active && anchor) {
            const offset = alignment === "center" ? 0.5 : alignment === "end" ? 1 : 0;
            const delta = alignment.startsWith("offset:") ? Number(alignment.substring(7))
                : Math.round((horizontal ? anchor.h-active.h : anchor.w-active.w)*offset);
            active.x = anchor.x + (horizontal ? (side === "right" ? anchor.w : -active.w) : delta);
            active.y = anchor.y + (!horizontal ? (side === "below" ? anchor.h : -active.h) : delta);
        }
        const items = boxes.filter(b => b.mirror === "none");
        for (const b of items)
            b.label = [b,...boxes.filter(c => c.mirror === b.name)].map(c => String(c.id+1)).join(" + ");
        return boundsOf(items);
    }
    function boundsOf(items) {
        if (!items.length) return {items:[], left:0, top:0, w:1, h:1};
        const left = Math.min(...items.map(b => b.x));
        const top = Math.min(...items.map(b => b.y));
        return {items, left, top, w:Math.max(...items.map(b => b.x+b.w))-left, h:Math.max(...items.map(b => b.y+b.h))-top};
    }
    // The pointer chooses the edge. Preserve its offset inside the grabbed
    // display along the seam, with magnets at both ends and the centre.
    function nearestEdge(item, px, py, x, y, radius) {
        const clamp = (n, lo, hi) => Math.max(lo, Math.min(n, hi));
        let best = null;
        for (const ref of diagram.items) {
            if (ref.name === item.name) continue;
            for (const side of ["left","right","above","below"]) {
                const wide = side === "left" || side === "right";
                const far = side === "right" || side === "below";
                const refSize = wide ? ref.h : ref.w;
                const span = wide ? item.h : item.w;
                const edge = (wide ? ref.x : ref.y) + (far ? (wide ? ref.w : ref.h) : 0);
                const along = wide ? ref.y : ref.x;
                const normal = (wide ? px : py) - edge;
                const pos = (wide ? py : px) - along;
                const score = normal*normal + Math.pow(pos - clamp(pos, 0, refSize), 2);
                if (best && score >= best.score) continue;
                const join = Math.min(80, span, refSize);
                let delta = clamp(Math.round((wide ? y : x) - along), join-span, refSize-join);
                let label = "offset:" + delta;
                const candidates = [[0,"start"],[Math.round((refSize-span)/2),"center"],[refSize-span,"end"]];
                const snap = candidates.sort((a,b) => Math.abs(a[0]-delta)-Math.abs(b[0]-delta))[0];
                if (Math.abs(snap[0]-delta) <= radius) {
                    delta = snap[0];
                    label = snap[1];
                }
                const across = edge - (far ? 0 : (wide ? item.w : item.h));
                best = {score, side, ref:ref.name, align:label,
                        x:wide ? across : along+delta, y:wide ? along+delta : across};
            }
        }
        return best;
    }
    function dropScreen(item, target) {
        if (!target || !item || secondsLeft || proc.running || screenInfo.name !== item.name) return;
        const old = screens[item.id].pos;
        reference = target.ref;
        alignment = target.align;
        side = old === target.x + "x" + target.y ? "keep" : target.side;
        warning = false;
        notice = "";
    }
    function discard() {
        notice = "";
        warning = false;
        primary = savedPrimary;
        select(screenInfo);
    }
    function switchScreen(i) {
        if (secondsLeft || proc.running || !screens[i] || screenInfo.name === screens[i].name) return;
        if (screenDirty) {
            warning = true;
            notice = "Prueba o descarta los cambios antes de seleccionar otra pantalla.";
            flickable.contentY = -flickable.topMargin;
            return;
        }
        notice = "";
        select(screens[i]);
    }
    function select(m) {
        if (!m) return
        screenInfo = m
        mode = m.mode
        factor = m.scale
        rotationIndex = m.rotation
        adaptive = m.vrr
        side = "keep"
        alignment = "start"
        reference = peers.find(p => p.name === m.mirror)?.name || peers[0]?.name || ""
    }
    function previewMode() {
        if (proc.running || secondsLeft || !dirty) return;
        notice = ""
        warning = false
        flickable.contentY = -flickable.topMargin
        send(["test", screenInfo.name, mode, String(factor), String(rotationIndex), String(adaptive), reference, side, alignment, primary])
    }
    function send(args) {
        if (args[0] === "status") DisplayState.refresh(true);
        else DisplayState.request(args);
    }
    function applySnapshot(data, afterAction) {
        if (!data) return;
        const interrupted = dirty && !afterAction && !secondsLeft;
        drag.resetDrag();
        savedPrimary = data.primary || "";
        primary = savedPrimary;
        screens = data.monitors;
        const selected = screens.find(m => m.name === (data.testing || screenInfo.name))
            || screens.find(m => m.name === nState?.screen?.name) || screens[0];
        if (selected) {
            select(selected);
            if (interrupted) {
                warning = true;
                notice = "La configuración ha cambiado. Revisa las pantallas antes de volver a probar.";
                flickable.contentY = -flickable.topMargin;
            }
        } else {
            screenInfo = ({});
            mode = "";
            notice = "Sin pantallas activas";
        }
    }
    Component.onCompleted: {
        applySnapshot(DisplayState.snapshot, false);
        DisplayState.refresh();
    }
    property Connections statusUpdates: Connections {
        target: DisplayState
        function onUpdated(data, afterAction) { root.applySnapshot(data, afterAction); }
        function onFeedback(text, failed) {
            root.warning = failed;
            root.notice = text;
            if (failed) root.flickable.contentY = -root.flickable.topMargin;
        }
    }

    component DisplayButton: TextButton {
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.selected: checked
        Accessible.onPressAction: activate()
        activeFocusOnTab: enabled && !disabled
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        function activate() { if (visible && enabled && !disabled) clicked(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activate(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) activate(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) activate(); }
    }

    showActionBar: dirty || secondsLeft > 0
    actionBar: StyledRect {
        width: parent?.width ?? 0
        implicitHeight: actions.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainerHigh
        RowLayout {
            id: actions
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small
            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.small
                visible: root.cappedWidth > 500
                text: root.secondsLeft ? "¿Conservar los cambios?" : "Confirma en 20 s o se restaurará la configuración"
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                wrapMode: Text.WordWrap
            }
            DisplayButton {
                Layout.fillWidth: root.cappedWidth <= 500
                type: TextButton.Tonal
                isRound: true
                text: root.secondsLeft ? "Revertir ahora" : "Descartar"
                disabled: root.proc.running
                onClicked: root.secondsLeft ? root.send(["undo"]) : root.discard()
            }
            DisplayButton {
                Layout.fillWidth: root.cappedWidth <= 500
                type: TextButton.Filled
                isRound: true
                text: root.secondsLeft ? "Conservar cambios · " + root.secondsLeft + " s" : "Probar cambios"
                disabled: root.proc.running
                onClicked: root.secondsLeft ? root.send(["save"]) : root.previewMode()
            }
        }
    }
    component Choice: SelectRow {
        id: choice
        required property var options
        required property var current
        menuItems: entries.instances
        active: menuItems.find(i => i.value === choice.current) ?? null
        enabled: !root.secondsLeft && !root.proc.running
        Variants {
            id: entries
            model: choice.options
            MenuItem {
                required property var modelData
                text: modelData.label
                value: modelData.key
            }
        }
    }
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        StyledText {
            visible: !!root.notice
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.notice
            color: root.warning ? Colours.palette.m3error : Colours.palette.m3primary
            font: Tokens.font.body.medium
        }
        ConnectedRect {
            first: true
            last: root.screens.length <= 1
            Layout.fillWidth: true
            implicitHeight: info.implicitHeight + Tokens.padding.large * 2
            RowLayout {
                id: info
                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.medium
                StyledRect {
                    visible: root.cappedWidth >= 550
                    implicitWidth: 42
                    implicitHeight: 42
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3primaryContainer
                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.internal ? "laptop" : "desktop_windows"
                        color: Colours.palette.m3onPrimaryContainer
                        fontStyle: Tokens.font.icon.medium
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall
                    StyledText {
                        Layout.fillWidth: true
                        text: root.screenInfo.desc?.replace(/^ASUSTeK COMPUTER INC\.? /i, "ASUS ") || (root.proc.reading ? "Buscando pantallas…" : "Sin pantallas")
                        elide: Text.ElideRight
                        font: Tokens.font.title.small
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: [root.cappedWidth >= 450 ? root.screenInfo.name : "",
                               root.currentMode.split("@")[0].replace("x", " × "),
                               root.cappedWidth < 650 && root.currentMode ? root.rateLabel(root.currentMode) : ""].filter(Boolean).join("  ·  ")
                        elide: Text.ElideRight
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.medium
                    }
                }
                StyledText {
                    visible: root.cappedWidth >= 650
                    text: root.rateLabel(root.currentMode)
                    color: Colours.palette.m3primary
                    font: Tokens.font.title.medium
                }
                DisplayButton {
                    visible: root.screens.length > 1
                    type: TextButton.Tonal
                    isRound: true
                    text: "Identificar"
                    Accessible.name: "Mostrar el número de cada pantalla"
                    onClicked: DisplayState.identify()
                }
                IconButton {
                    icon: "refresh"
                    Accessible.name: "Volver a detectar pantallas"
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: if (!disabled && enabled && visible) clicked()
                    activeFocusOnTab: enabled && !disabled
                    Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    border.width: activeFocus ? 2 : 0
                    border.color: Colours.palette.m3primary
                    isRound: true
                    type: IconButton.Tonal
                    disabled: root.proc.running || root.proc.reading || root.dirty || root.secondsLeft > 0
                    onClicked: {
                        root.notice = "";
                        root.send(["status"]);
                    }
                }
            }
        }
        ConnectedRect {
            id: mapArea
            Layout.fillWidth: true
            implicitHeight: Math.min(196, Math.max(116, root.height * (root.height < 610 ? 0.21 : 0.23)))
            clip: true
            last: true
            visible: root.screens.length > 1
            property bool positioned: false
            Component.onCompleted: Qt.callLater(() => positioned = true)
            readonly property real ratio: Math.max(0, Math.min((width-44)/Math.max(1,root.diagram.w), (height-28)/Math.max(1,root.diagram.h)))
            readonly property real startX: (width-root.diagram.w*ratio)/2
            readonly property real startY: (height-root.diagram.h*ratio)/2
            // Fit the proposed layout to the map while keeping pointer
            // conversion on the original scale throughout the gesture.
            readonly property var projected: drag.moving && drag.item && drag.destination
                ? root.boundsOf(root.diagram.items.map(b => b.name !== drag.item.name ? b :
                    Object.assign({}, b, {x:drag.destination.x, y:drag.destination.y}))) : root.diagram
            readonly property real fit: Math.max(0, Math.min((width-44)/Math.max(1,projected.w),
                                                            (height-28)/Math.max(1,projected.h)))
            Repeater {
                model: root.diagram.items.length
                StyledRect {
                    id: tile
                    required property int index
                    readonly property var modelData: mapArea.projected.items[index] ?? ({x:0,y:0,w:1,h:1,name:"",label:"",id:-1})
                    Behavior on x { enabled: mapArea.positioned; Anim { type: Anim.FastSpatial } }
                    Behavior on y { enabled: mapArea.positioned; Anim { type: Anim.FastSpatial } }
                    Behavior on width { enabled: mapArea.positioned; Anim { type: Anim.FastEffects } }
                    Behavior on height { enabled: mapArea.positioned; Anim { type: Anim.FastEffects } }
                    readonly property bool selected: modelData.name === root.screenInfo.name || modelData.label.split(" + ").includes(String(root.screens.indexOf(root.screenInfo)+1))
                    x: (mapArea.width-mapArea.projected.w*mapArea.fit)/2 + (modelData.x-mapArea.projected.left)*mapArea.fit+2
                    y: (mapArea.height-mapArea.projected.h*mapArea.fit)/2 + (modelData.y-mapArea.projected.top)*mapArea.fit+2
                    width: Math.max(1,modelData.w*mapArea.fit-4)
                    height: Math.max(1,modelData.h*mapArea.fit-4)
                    radius: Math.min(height/4, width/4, Tokens.rounding.medium)
                    color: tile.selected ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHighest
                    border.width: selected ? 2 : 1
                    border.color: tile.selected ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                    clip: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Pantalla " + modelData.label + " · " + modelData.name + (modelData.name === root.effectivePrimary ? " · Principal" : "")
                    Accessible.onPressAction: root.switchScreen(modelData.id)
                    opacity: drag.moving && drag.item?.name === modelData.name ? .82 : 1
                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                    MaterialIcon {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        visible: tile.modelData.name === root.effectivePrimary && tile.width > 68 && tile.height > 44
                        text: "star"
                        color: tile.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.small
                        fill: 1
                    }
                    Column {
                        anchors.centerIn: parent
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.label
                            color: tile.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            font: Tokens.font.title.medium
                        }
                        StyledText {
                            visible: parent.parent.height > 54 && implicitWidth < parent.parent.width-12
                            text: tile.modelData.name
                            color: tile.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.small
                        }
                    }
                }
            }
            StyledRect {
                visible: drag.moving
                x: Math.max(4, Math.min(parent.width-width-4, drag.mouseX-width/2))
                y: Math.max(4, Math.min(parent.height-height-4, drag.mouseY-height/2))
                width: guide.implicitWidth+26
                height: guide.implicitHeight+12
                radius: height/2
                color: Colours.palette.m3primary
                StyledText {
                    id: guide
                    anchors.centerIn: parent
                    color: Colours.palette.m3onPrimary
                    font: Tokens.font.label.medium
                    text: !drag.destination ? "" : (drag.item?.label || "") + "  ·  "
                        + ({left:"Izquierda",right:"Derecha",above:"Arriba",below:"Abajo"})[drag.destination.side]
                        + "  ·  " + (drag.destination.align.startsWith("offset:") ? drag.destination.align.substring(7)+" px"
                            : ({start:"Inicio",center:"Centro",end:"Final"})[drag.destination.align])
                }
            }
            MouseArea {
                id: drag
                objectName: "displayMap"
                anchors.fill: parent
                property var item: null
                property var destination: null
                property real px: 0
                property real py: 0
                property bool moving: false
                preventStealing: true
                scrollGestureEnabled: false
                enabled: !root.secondsLeft && !root.proc.running
                cursorShape: moving ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                function resetDrag() { moving = false; destination = null; item = null; }
                onPressed: mouse => {
                    resetDrag();
                    const x=(mouse.x-mapArea.startX)/mapArea.ratio+root.diagram.left;
                    const y=(mouse.y-mapArea.startY)/mapArea.ratio+root.diagram.top;
                    const hit=root.diagram.items.find(m => x>=m.x && y>=m.y && x<m.x+m.w && y<m.y+m.h);
                    if (!hit) { mouse.accepted=false; return; }
                    root.switchScreen(hit.id);
                    if (root.screenInfo.name !== hit.name) { mouse.accepted=false; return; }
                    px=mouse.x; py=mouse.y; item=hit;
                }
                onPositionChanged: mouse => {
                    if (!pressed || !item || root.diagram.items.length < 2 || !mapArea.ratio) return;
                    const dx=mouse.x-px, dy=mouse.y-py;
                    if (!moving && dx*dx+dy*dy<25) return;
                    moving=true;
                    const ratio=mapArea.ratio;
                    destination=root.nearestEdge(item,
                        (mouse.x-mapArea.startX)/ratio+root.diagram.left,
                        (mouse.y-mapArea.startY)/ratio+root.diagram.top,
                        item.x+dx/ratio,item.y+dy/ratio, Math.min(80,7/ratio));
                }
                onReleased: {
                    if (moving) root.dropScreen(item,destination);
                    resetDrag();
                }
                onCanceled: resetDrag()
            }
        }
        GridLayout {
            visible: root.screens.length > 1
            Layout.fillWidth: true
            Layout.margins: Tokens.spacing.small
            columns: root.cappedWidth < 410 ? 1 : 2
            columnSpacing: Tokens.spacing.small
            Repeater {
                model: root.screens
                DisplayButton {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    required property int index
                    text: (index+1) + " · " + (/^(eDP|LVDS)/.test(modelData.name) ? "Portátil" : "Monitor") + " · " + modelData.name
                    type: TextButton.Tonal
                    checked: root.screenInfo.name === modelData.name
                    isRound: true
                    disabled: root.secondsLeft > 0 || root.proc.running
                    onClicked: root.switchScreen(index)
                }
            }
        }
        SectionHeader { text: "Imagen y movimiento" }
        Choice {
            first: true
            last: true
            label: "Resolución"
            options: [...new Set(root.modes.map(m => m.split("@")[0]))].map(r => ({key:r,label:r.replace("x"," × ")}))
            current: root.res
            subtext: options.length === 1 ? "Única resolución del panel" : ""
            onSelected: i => {
                if (i.value === root.res) return;
                const prev = Number(root.mode.split("@")[1]);
                root.mode = root.modes.filter(m => m.startsWith(i.value+"@")).sort((a,b) => Math.abs(Number(a.split("@")[1])-prev)-Math.abs(Number(b.split("@")[1])-prev))[0];
                if (!i.value.split("x").every(n => Number.isInteger(Number(n)/root.factor))) root.factor = 1;
            }
        }
        SectionHeader {
            text: "Frecuencia de actualización"
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.spacing.small
            Layout.rightMargin: Tokens.spacing.small
            Layout.bottomMargin: Tokens.spacing.small
            TextMetrics {
                id: rateMetrics
                font: Tokens.font.body.small
                text: "000,00 Hz"
            }
            columns: Math.max(1, Math.min(root.rates.length, Math.floor((root.cappedWidth - 2*Layout.leftMargin + columnSpacing)
                / (Math.ceil(rateMetrics.width) + 2*Tokens.padding.small + columnSpacing))))
            columnSpacing: Tokens.spacing.extraSmall
            rowSpacing: Tokens.spacing.extraSmall
            Repeater {
                model: root.rates
                DisplayButton {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    horizontalPadding: Tokens.padding.small
                    text: root.rateLabel(modelData)
                    type: TextButton.Tonal
                    checked: modelData === root.mode
                    isRound: true
                    disabled: root.secondsLeft > 0 || root.proc.running
                    onClicked: {
                        root.mode = modelData
                        root.notice = ""
                    }
                }
            }
        }
        SliderRow {
            last: false
            first: true
            visible: root.hasLight
            icon: "brightness_6"
            label: "Brillo"
            value: root.light?.brightness ?? 0
            valueLabel: Math.round(value * 100) + " %"
            onMoved: v => root.light.setBrightness(Math.max(.05,v))
        }
        Choice {
            first: !root.hasLight
            label: "Escala"
            subtext: "Tamaño del texto y las ventanas"
            options: [...new Set([1,1.25,1.5,1.6,1.75,2,root.screenInfo.scale])].filter(s => s).sort((a,b) => a-b).filter(s => root.res.split("x").every(n => Number.isInteger(Number(n)/s))).map(s => ({key:s,label:Math.round(s*100)+" %"}))
            current: root.factor
            menuOnTop: true
            onSelected: i => root.factor = i.value
        }
        Choice {
            label: "Orientación"
            options: ["Horizontal","90°","180°","270°"].map((t,n) => ({key:n,label:t}))
            current: root.rotationIndex
            menuOnTop: true
            onSelected: i => root.rotationIndex = i.value
            last: !root.screenInfo.cap
        }
        Choice {
            visible: !!root.screenInfo.cap
            last: true
            label: "Frecuencia variable"
            subtext: "Sincronización adaptativa (VRR)"
            options: [{key:0,label:"Desactivada"},{key:1,label:"Activada"}]
            current: root.adaptive
            menuOnTop: true
            onSelected: i => root.adaptive = i.value
        }
        SectionHeader { text: "Distribución"; visible: root.peers.length > 0 }
        Choice {
            visible: root.peers.length > 1
            first: true
            label: "Pantalla de referencia"
            options: root.peers.map(m => ({key:m.name,label:m.name}))
            current: root.reference
            onSelected: i => { root.reference = i.value; root.side = "keep" }
        }
        Choice {
            visible: root.peers.length > 0
            first: root.peers.length === 1
            last: !root.moving
            label: "Posición de " + (root.screenInfo.name || "")
            subtext: root.side === "mirror" ? "Mostrar la misma imagen que " + root.reference : "Respecto a " + root.reference
            options: [{key:"keep",label:root.screenInfo.mirror === "none" ? "Mantener" : "Duplicada"},
                      {key:"left",label:"Izquierda"},{key:"right",label:"Derecha"},
                      {key:"above",label:"Arriba"},{key:"below",label:"Abajo"},
                      {key:"mirror",label:"Duplicar"}].filter(o => o.key !== "mirror" || !root.screens.some(m => m.mirror === root.screenInfo.name))
            current: root.side
            onSelected: i => {
                if (root.alignment.startsWith("offset:")) root.alignment = "start";
                root.side = i.value;
                if (root.side === "mirror" && root.primary === root.screenInfo.name) root.primary = root.reference;
            }
        }
        Choice {
            visible: root.moving && root.peers.length > 0
            last: true
            label: "Alinear por"
            options: [{key:"start",label:root.horizontal ? "Arriba" : "Izquierda"},{key:"center",label:"Centro"},{key:"end",label:root.horizontal ? "Abajo" : "Derecha"}].concat(root.alignment.startsWith("offset:") ? [{key:root.alignment,label:"Personalizada · "+root.alignment.substring(7)+" px"}] : [])
            current: root.alignment
            onSelected: i => root.alignment = i.value
        }
        Choice {
            visible: root.screens.length > 1
            first: true
            last: true
            label: "Pantalla principal"
            menuOnTop: true
            subtext: "Al iniciar sesión y para aplicaciones XWayland"
            options: [{key:"",label:"Automática"}].concat(root.diagram.items.map(m =>
                ({key:m.name,label:m.label + " · " + m.name})))
            current: root.primary && root.diagram.items.some(b => b.name === root.primary) ? root.primary : ""
            onSelected: i => root.primary = i.value
        }
    }
}

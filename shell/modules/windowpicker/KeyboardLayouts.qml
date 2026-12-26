pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Services
import Caelestia.Config
import qs.services
import qs.components

Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property string token
    property ShellScreen display
    property var regions: []
    property int selected: 0
    property int groups: 0
    readonly property int columns: Math.max(1, Math.min(groups, Math.floor(((display?.width ?? 0)-54)/80)))
    readonly property var labels: ["", "Dos mitades", "Arriba y abajo", "Cuatro esquinas", "Mitad izquierda", "Mitad derecha", "Tres columnas", "Izquierda amplia", "Derecha amplia", "Maximizar"]
    function finish(apply: bool): void {
        const key=token;
        const index=apply ? selected+1 : 0;
        token="";
        display=null;
        expire.stop();
        if (!/^[0-9]+-[0-9]+$/.test(key)) return;
        Qt.callLater(() => Hypr.extras.batchMessage(['eval aetheris_layout("' + key + '",' + index + ')']));
    }
    function update(value: string): void {
        const parts=value.trim().split(" ");
        const output=Quickshell.screens.find(s => s.name===parts[1]);
        if (!output || SessionManager.locked || !/^[0-9]+-[0-9]+$/.test(parts[0]) || parts.length<3 || parts.length>40) {
            finish(false);
            return;
        }
        let group=-1, prev=0;
        const list=[];
        for (const raw of parts.slice(2)) {
            const a=raw.split(",").map(Number);
            const [type,slot,l,t,r,b]=a;
            if (a.length!==6 || !a.every(Number.isInteger) || type<1 || type>9 || slot<1 || slot>4 ||
                l<0 || r>6 || t<0 || b>2 || l>=r || t>=b) {
                finish(false);
                return;
            }
            if (prev!==type) ++group;
            list.push({type,slot,l,t,r,b,group});
            prev=type;
        }
        if (token===parts[0]) return;
        ShellState.dismissMenus(null);
        token=parts[0];
        groups=group+1;
        selected=0;
        regions=list;
        display=output;
        expire.restart();
    }
    function advance(step: int): void {
        if (regions.length) selected=(selected+step+regions.length)%regions.length;
    }
    function vertical(step: int): void {
        const c=regions[selected];
        if (!c) return;
        const alternate=regions.findIndex(v=>v.group===c.group && v.l===c.l && v.t===c.t+step);
        if (alternate>=0) selected=alternate;
        else {
            const group=(c.group+step*(groups>columns ? columns : 1)+groups)%groups;
            selected=Math.max(0,regions.findIndex(v=>v.group===group));
        }
    }
    FileView {
        path: root.session ? Quickshell.env("XDG_RUNTIME_DIR") + "/aetheris-teclado-" + root.session : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.update(text())
        onLoadFailed: root.finish(false)
    }
    Timer { id: expire; interval: 30000; onTriggered: root.finish(false) }
    Connections {
        target: SessionManager
        function onLockRequested(): void { root.finish(false); }
    }
    Connections {
        target: Hyprland
        enabled: !!root.token
        function onRawEvent(event: HyprlandEvent): void {
            if (["workspace", "workspacev2", "monitorremoved", "sessionlock", "openwindow"].includes(event.name)) root.finish(false);
        }
    }
    onDisplayChanged: if (!display && token) finish(false)
    LazyLoader {
        active: !!root.display && !SessionManager.locked
        PanelWindow {
            screen: root.display
            color: "transparent"
            WlrLayershell.namespace: "aetheris-atajos"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { left: true; right: true; bottom: true; top: true }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.finish(false) }
            Rectangle {
                id: tray
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.min(78, parent.height*.10)
                width: root.columns*80+22
                height: 54+Math.ceil(root.groups/root.columns)*57
                radius: Tokens.rounding.large
                color: Colours.palette.m3surfaceContainerHigh
                border.color: Colours.palette.m3outlineVariant
                focus: true
                NumberAnimation on opacity { from: 0; to: 1; duration: Motion.ms(112) }
                Keys.onPressed: event => {
                    event.accepted=true;
                    switch (event.key) {
                    case Qt.Key_Escape: root.finish(false); break;
                    case Qt.Key_Left: case Qt.Key_Backtab: root.advance(-1); break;
                    case Qt.Key_Right: case Qt.Key_Tab: root.advance(1); break;
                    case Qt.Key_Up: root.vertical(-1); break;
                    case Qt.Key_Down: root.vertical(1); break;
                    case Qt.Key_Space: case Qt.Key_Enter: case Qt.Key_Return: root.finish(true); break;
                    default:
                        if (event.key>=Qt.Key_1 && event.key<=Qt.Key_9) {
                            const pos=root.regions.findIndex(c=>c.group===event.key-Qt.Key_1);
                            if (pos>=0) root.selected=pos;
                        }
                    }
                }
                MouseArea { anchors.fill: parent }
                StyledText {
                    x: 16; y: 12
                    text: root.labels[root.regions[root.selected]?.type ?? 0]
                    font: Tokens.font.title.small
                    color: Colours.palette.m3primary
                }
                StyledText {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    visible: tray.width>460
                    y: 12
                    text: "Flechas para elegir   ·   Intro para colocar   ·   Esc"
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }
                Repeater {
                    model: root.regions
                    delegate: Rectangle {
                        id: cell
                        required property int index
                        required property var modelData
                        readonly property bool chosen: root.selected===index
                        x: 16+(modelData.group%root.columns)*80+modelData.l*12
                        y: 42+Math.floor(modelData.group/root.columns)*57+modelData.t*24
                        width: (modelData.r-modelData.l)*12-3
                        height: (modelData.b-modelData.t)*24-3
                        radius: Math.min(6,height/4)
                        color: chosen ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest
                        border.color: chosen ? Colours.palette.m3primary : Colours.palette.m3outline
                        Behavior on color { ColorAnimation { duration: Motion.ms(70) } }
                        Accessible.role: Accessible.Button
                        Accessible.name: root.labels[modelData.type] + ", zona " + modelData.slot
                        Accessible.onPressAction: { root.selected=index; root.finish(true); }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.selected=cell.index
                            onClicked: { root.selected=cell.index; root.finish(true); }
                        }
                    }
                }
            }
        }
    }
}

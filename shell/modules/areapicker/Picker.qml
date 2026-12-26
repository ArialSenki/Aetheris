pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia
import Caelestia.I18n
import qs.components
import qs.components.effects
import qs.services

MouseArea {
    id: root

    required property LazyLoader loader
    required property ShellScreen screen

    property bool onClient
    property bool saving
    property bool automatic
    property bool video
    property bool adjusting
    readonly property bool blocked: CaptureQueue.blocked || loader.closing || !screen
    readonly property bool canCommit: !blocked && !loader.capturing && !closeAnim.running
        && captureRect.width >= (video ? 2 : 1) && captureRect.height >= (video ? 2 : 1) && (!loader.freeze || !!screencopy.item?.hasContent)

    // Capture the final bounds, not an intermediate animation frame.
    readonly property rect captureRect: {
        const left = Math.max(0, Math.ceil(Math.min(sx, ex)));
        const top = Math.max(0, Math.ceil(Math.min(sy, ey)));
        const right = Math.min(screen.width, Math.floor(Math.max(sx, ex)));
        const bottom = Math.min(screen.height, Math.floor(Math.max(sy, ey)));
        return Qt.rect(left, top, Math.max(0, right - left), Math.max(0, bottom - top));
    }

    // CUtils scales both rectangle edges when saving on a fractional-scale output.
    readonly property real pixelRatio: (QsWindow.window as QsWindow)?.devicePixelRatio ?? 1
    readonly property size outputSize: scaledSize(captureRect, pixelRatio)
    function scaledSize(area: rect, ratio: real): size {
        return Qt.size(Math.round((area.x + area.width) * ratio) - Math.round(area.x * ratio),
                       Math.round((area.y + area.height) * ratio) - Math.round(area.y * ratio));
    }

    property real realBorderWidth: onClient ? (Hypr.options["general:border_size"] ?? 1) : 2
    property real realRounding: onClient ? (Hypr.options["decoration:rounding"] ?? 0) : 0

    property real ssx
    property real ssy

    property real sx: 0
    property real sy: 0
    property real ex: screen.width
    property real ey: screen.height

    property real rsx: Math.min(sx, ex)
    property real rsy: Math.min(sy, ey)
    property real sw: Math.abs(sx - ex)
    property real sh: Math.abs(sy - ey)

    property list<var> clients: {
        const mon = Hypr.monitorFor(screen);
        if (!mon)
            return [];

        const wsAddress = Hypr.specialWorkspaceFor(mon)?.address ?? mon.activeWorkspace?.address;
        if (!wsAddress)
            return [];

        return Hypr.toplevelsForWs(wsAddress).sort((a, b) => {
            // Pinned first, then fullscreen, then floating, then any other
            const ac = a?.lastIpcObject;
            const bc = b?.lastIpcObject;
            if (!ac || !bc)
                return !ac - !bc; // Missing IPC last
            return (bc.pinned - ac.pinned) || ((bc.fullscreen !== 0) - (ac.fullscreen !== 0)) ||
                (bc.floating - ac.floating) || (ac.focusHistoryID >= 0 ? ac.focusHistoryID : Infinity) -
                (bc.focusHistoryID >= 0 ? bc.focusHistoryID : Infinity);
        });
    }

    function checkClientRects(x: real, y: real): void {
        for (const client of clients) {
            if (!client)
                continue;

            const ipc = client.lastIpcObject;
            if (!ipc?.at || !ipc?.size || ipc.hidden || ipc.mapped === false)
                continue;

            let {
                at: [cx, cy],
                size: [cw, ch]
            } = ipc;
            cx -= screen.x;
            cy -= screen.y;
            if (cx <= x && cy <= y && cx + cw > x && cy + ch > y) {
                onClient = true;
                sx = cx;
                sy = cy;
                ex = cx + cw;
                ey = cy + ch;
                return;
            }
        }
        onClient = false;
        sx = ex = 0;
        sy = ey = 0;
    }

    function failCapture(): void {
        if (!saving || loader.closing)
            return;
        saving = false;
        Quickshell.execDetached(["notify-send", "-a", "Aetheris", "No se pudo capturar la selección", "Vuelve a intentarlo."]);
        closeAnim.start();
    }

    Timer {
        interval: 8000
        running: root.saving && !root.loader.closing
        onTriggered: root.failCapture()
    }

    function save(): void {
        if (blocked || !saving || !captureRect.width || !captureRect.height) return;
        const runtime = Quickshell.env("XDG_RUNTIME_DIR");
        if (!runtime) {
            failCapture();
            return;
        }
        const tmpfile = Qt.resolvedUrl(`${runtime}/aetheris-picker-${Quickshell.processId}-${Date.now()}.png`);
        CUtils.saveItem(screencopy, tmpfile, captureRect, path => {
            if (!root || !root.saving || root.blocked) {
                CUtils.deleteFile(tmpfile);
                return;
            }
            // The reader owns this one temporary image until it finishes.
            const copy = 'wl-copy --type image/png < "$1" && notify-send -a Aetheris "$2" "$3"';
            const edit = 'swappy -f "$1"';
            const cmd = (root.loader.clipboardOnly ? copy : edit) + ' || notify-send -a Aetheris "$4"; rm -f -- "$1"';
            Quickshell.execDetached(["sh", "-c", cmd, "aetheris", path, Tr.tr("Screenshot taken"),
                Tr.tr("Screenshot copied to clipboard"), "No se pudo copiar o editar la captura"]);
            closeAnim.start();
        }, () => { if (root) root.failCapture(); });
    }

    onClientsChanged: if (!automatic && !adjusting && !pressed && !saving && !blocked) checkClientRects(mouseX, mouseY)

    function setSelection(x: real, y: real, w: real, h: real): void {
        if (blocked || loader.capturing) return;
        adjusting = true;
        onClient = false;
        const width = Math.min(screen.width, Math.max(1, w));
        const height = Math.min(screen.height, Math.max(1, h));
        sx = Math.max(0, Math.min(screen.width - width, x));
        sy = Math.max(0, Math.min(screen.height - height, y));
        ex = sx + width;
        ey = sy + height;
    }

    function nudge(dx: int, dy: int, resize: bool): void {
        const area = captureRect;
        if (area.width < 1 || area.height < 1) return;
        if (resize)
            setSelection(area.x, area.y, Math.min(screen.width - area.x, area.width + dx),
                Math.min(screen.height - area.y, area.height + dy));
        else
            setSelection(area.x + dx, area.y + dy, area.width, area.height);
    }

    function commit(): void {
        if (!canCommit) return;
        if (video) {
            if (CaptureQueue.confirmRegion(screen, captureRect)) {
                loader.capturing = true;
                closeAnim.start();
            }
            return;
        }
        loader.capturing = true;
        saving = true;
        if (loader.freeze) {
            save();
        } else {
            overlay.visible = border.visible = false;
            screencopy.visible = false;
            screencopy.active = true;
        }
    }

    anchors.fill: parent
    opacity: 0
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.CrossCursor

    Component.onCompleted: {
        if (automatic) {
            setSelection(0, 0, screen.width, screen.height);
            commit();
            return;
        }
        Hypr.extras.refreshOptions();

        // Break binding if frozen
        if (loader.freeze)
            clients = clients;

        opacity = 1;

        const ipc = clients[0]?.lastIpcObject;
        if (ipc?.at && ipc?.size) {
            const cx = ipc.at[0] - screen.x;
            const cy = ipc.at[1] - screen.y;
            onClient = true;
            sx = cx;
            sy = cy;
            ex = cx + ipc.size[0];
            ey = cy + ipc.size[1];
        } else {
            sx = screen.width / 2 - 100;
            sy = screen.height / 2 - 100;
            ex = screen.width / 2 + 100;
            ey = screen.height / 2 + 100;
        }
    }

    onPressed: event => {
        if (loader.capturing || loader.closing)
            return;
        if (event.button === Qt.RightButton) {
            closeAnim.start();
            return;
        }
        adjusting = false;
        checkClientRects(event.x, event.y);
        ssx = event.x;
        ssy = event.y;
    }

    onReleased: event => {
        if (event.button !== Qt.LeftButton || !canCommit) return;
        // Hold Shift on release to fine-tune instead of immediately saving.
        if (event.modifiers & Qt.ShiftModifier)
            setSelection(captureRect.x, captureRect.y, captureRect.width, captureRect.height);
        else commit();
    }

    onPositionChanged: event => {
        if (blocked || loader.capturing || adjusting)
            return;
        const x = event.x;
        const y = event.y;

        if (pressed) {
            if (onClient && Math.abs(x - ssx) < 3 && Math.abs(y - ssy) < 3)
                return;
            onClient = false;
            sx = ssx;
            sy = ssy;
            ex = x;
            ey = y;
        } else {
            checkClientRects(x, y);
        }
    }

    focus: true
    Keys.onEscapePressed: if (!closeAnim.running) closeAnim.start()
    Keys.onPressed: event => {
        if (root.automatic || root.pressed || root.loader.capturing || root.blocked) return;
        const key = event.key;
        if (key === Qt.Key_Enter || key === Qt.Key_Return) {
            if (!event.isAutoRepeat) root.commit();
        } else if (key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
            root.setSelection(0, 0, root.screen.width, root.screen.height);
        } else {
            const dx = key === Qt.Key_Left ? -1 : key === Qt.Key_Right ? 1 : 0;
            const dy = key === Qt.Key_Up ? -1 : key === Qt.Key_Down ? 1 : 0;
            if (!dx && !dy) return;
            const step = event.modifiers & Qt.ControlModifier ? 10 : 1;
            root.nudge(dx * step, dy * step, !!(event.modifiers & Qt.ShiftModifier));
        }
        event.accepted = true;
    }

    SequentialAnimation {
        id: closeAnim

        PropertyAction {
            target: root.loader
            property: "closing"
            value: true
        }
        NumberAnimation {
            target: root
            property: "opacity"
            to: 0
            duration: root.automatic || Motion.transition === "none" ? 1 : Motion.ms(115)
            easing.type: Easing.OutCubic
        }
        PropertyAction {
            target: root.loader
            property: "activeAsync"
            value: false
        }
    }

    Process {
        running: !root.automatic && !root.blocked
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim() || root.pressed || root.saving || root.adjusting || root.blocked)
                    return;
                try {
                    const pos = JSON.parse(text);
                    if (Number.isFinite(pos.x) && Number.isFinite(pos.y) && root.containsMouse)
                        root.checkClientRects(pos.x - root.screen.x, pos.y - root.screen.y);
                } catch (_) {
                    // The compositor may have disconnected during the query.
                }
            }
        }
    }

    Loader {
        id: screencopy

        asynchronous: true
        anchors.fill: parent

        active: root.loader.freeze && !root.video

        sourceComponent: ScreencopyView {
            captureSource: root.blocked ? null : root.screen
            live: false

            onHasContentChanged: {
                if (hasContent && root.saving && !root.loader.closing && !root.loader.freeze) {
                    if (!root.automatic) overlay.visible = border.visible = true;
                    root.save();
                }
            }
        }
    }

    StyledRect {
        id: overlay

        anchors.fill: parent
        color: Colours.palette.m3secondaryContainer
        opacity: 0.3

        layer.enabled: true
        layer.effect: Mask {
            maskSource: selectionWrapper
            maskInverted: true
        }
    }

    Item {
        id: selectionWrapper

        anchors.fill: parent
        layer.enabled: true
        visible: false

        Rectangle {
            id: selectionRect

            radius: root.realRounding
            x: root.rsx
            y: root.rsy
            implicitWidth: root.sw
            implicitHeight: root.sh
        }
    }

    Rectangle {
        id: border

        color: "transparent"
        radius: root.realRounding > 0 ? root.realRounding + root.realBorderWidth : 0
        border.width: root.captureRect.width && root.captureRect.height ? root.realBorderWidth : 0
        border.color: Colours.palette.m3primary

        x: selectionRect.x - root.realBorderWidth
        y: selectionRect.y - root.realBorderWidth
        implicitWidth: selectionRect.implicitWidth + root.realBorderWidth * 2
        implicitHeight: selectionRect.implicitHeight + root.realBorderWidth * 2

        Behavior on border.color {
            CAnim {}
        }
    }

    StyledRect {
        id: guide

        // Keep the guide off the live screencopy, including its first frame.
        visible: root.containsMouse && overlay.visible && !root.loader.capturing && !root.loader.closing
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.mouseY > root.height - height - Tokens.padding.large * 3 ? Tokens.padding.large : root.height - height - Tokens.padding.large
        readonly property bool compact: root.width < 740
        width: Math.max(0, Math.min(root.width - Tokens.padding.large * 2, instructions.implicitWidth + Tokens.padding.large * 2))
        implicitHeight: instructions.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.full
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant
        Accessible.name: hint.text + (dimensions.visible ? " · " + dimensions.text : "")
        Accessible.description: "Esc o clic derecho para cancelar"
        TextMetrics {
            id: sizeHint
            font: dimensions.font
            text: "9999 × 9999"
        }

        RowLayout {
            id: instructions
            anchors.centerIn: parent
            width: Math.max(0, parent.width - Tokens.padding.large * 2)
            spacing: Tokens.spacing.medium
            MaterialIcon {
                text: root.video ? "videocam" : root.loader.clipboardOnly ? "content_copy" : "crop_free"
                color: Colours.palette.m3primary
            }
            StyledText {
                id: hint
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.adjusting ? (guide.compact ? "Intro para confirmar" : "Flechas · Mover     Mayús + flechas · Tamaño     Intro · Confirmar")
                    : root.pressed ? "Suelta para " + (root.video ? "grabar" : root.loader.clipboardOnly ? "copiar" : "editar") + (guide.compact ? "" : " · Mayús para ajustar")
                    : guide.compact ? "Clic o arrastra" : (root.video ? "Grabar zona · " : "") + "Clic en ventana o arrastra · Ctrl + A para toda la pantalla"
                font: Tokens.font.body.small
            }
            StyledText {
                id: dimensions
                visible: root.captureRect.width > 0 && root.captureRect.height > 0
                Layout.preferredWidth: Math.max(implicitWidth, Math.ceil(sizeHint.width))
                horizontalAlignment: Text.AlignHCenter
                text: root.outputSize.width + " × " + root.outputSize.height
                color: Colours.palette.m3primary
                font: Tokens.font.label.large
            }
            StyledText {
                text: guide.compact ? "Esc" : "Esc o clic derecho · Cancelar"
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
            }
        }
        Behavior on y { enabled: !Motion.reduced; Anim { type: Anim.FastEffects } }
    }

    Behavior on opacity {
        enabled: Motion.transition !== "none" && !root.automatic
        Anim { type: Anim.FastEffects }
    }

    Behavior on rsx {
        enabled: !root.pressed && !root.adjusting && !Motion.reduced
        Anim { type: Anim.FastEffects }
    }

    Behavior on rsy {
        enabled: !root.pressed && !root.adjusting && !Motion.reduced
        Anim { type: Anim.FastEffects }
    }

    Behavior on sw {
        enabled: !root.pressed && !root.adjusting && !Motion.reduced
        Anim { type: Anim.FastEffects }
    }

    Behavior on sh {
        enabled: !root.pressed && !root.adjusting && !Motion.reduced
        Anim { type: Anim.FastEffects }
    }
}

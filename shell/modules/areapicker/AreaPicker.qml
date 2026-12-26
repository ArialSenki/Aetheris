pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import Quickshell.Io
import Quickshell.Wayland
import qs.components.containers
import qs.components.misc
import qs.services

Scope {
    LazyLoader {
        id: root

        property ShellScreen keyboardScreen
        property string output
        property bool recordRegion
        property bool freeze
        property bool closing
        property bool clipboardOnly
        property bool capturing

        function begin(frozen, copy, target = "", video = false) {
            if (active || loading || CaptureQueue.blocked || CaptureQueue.pending || !Screens.screens.length)
                return;
            if (target && !Screens.screens.some(s => s.name === target)) return;
            keyboardScreen = Screens.screens[0];
            output = target;
            recordRegion = video;
            freeze = frozen;
            CaptureQueue.selecting = true;
            clipboardOnly = copy;
            closing = false;
            capturing = false;
            activeAsync = true;
        }

        onActiveChanged: CaptureQueue.selecting = active || loading
        onLoadingChanged: CaptureQueue.selecting = active || loading

        Variants {
            model: !root.output ? Screens.screens : Screens.screens.filter(s => s.name === root.output)

            StyledWindow {
                id: win

                required property ShellScreen modelData

                screen: modelData
                name: "area-picker"
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.closing || root.output || root.keyboardScreen !== win.modelData ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
                mask: root.closing || root.output ? empty : null

                anchors.top: true
                anchors.bottom: true
                anchors.left: true
                anchors.right: true

                Region {
                    id: empty
                }

                Picker {
                    loader: root
                    automatic: !!root.output
                    video: root.recordRegion
                    onEntered: root.keyboardScreen = win.modelData
                    screen: win.modelData
                }
            }
        }
    }

    Connections {
        target: CaptureQueue
        function onPickVideo(): void { root.begin(false, false, "", true); }
        function onPick(freeze, copy, output): void { root.begin(freeze, copy, output); }
        function onBlockedChanged(): void {
            if (CaptureQueue.blocked) {
                root.closing = true;
                root.activeAsync = false;
                CaptureQueue.selecting = false;
            }
        }
    }

    Connections {
        target: Screens
        function onScreensChanged(): void {
            if (CaptureQueue.pending) CaptureQueue.cancel();
            if (root.active || root.loading) {
                root.closing = true;
                root.activeAsync = false;
                CaptureQueue.selecting = false;
            }
        }
    }

    // Keep the command guard alive even after the utilities drawer closes.
    readonly property var recordingService: Recorder

    Variants {
        model: CaptureQueue.display && CaptureQueue.remaining > 0 && !CaptureQueue.blocked ? [CaptureQueue.display] : []
        StyledWindow {
            id: badge
            required property ShellScreen modelData
            screen: modelData
            name: "capture-countdown"
            anchors.top: true
            margins.top: 34
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            implicitWidth: Math.min(modelData.width, body.implicitWidth + 2 * body.padX)
            implicitHeight: body.implicitHeight + 2 * body.padY
            StyledRect {
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: Colours.palette.m3surfaceContainerHigh
                border.width: 1
                border.color: Colours.palette.m3outlineVariant
                RowLayout {
                    id: body
                    readonly property real padX: Tokens.padding.medium
                    readonly property real padY: Tokens.padding.small
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.medium
                    MaterialIcon {
                        text: CaptureQueue.video ? "screen_record" : "photo_camera"
                        color: Colours.palette.m3primary
                    }
                    StyledText {
                        font: Tokens.font.label.large
                        text: (CaptureQueue.region && !CaptureQueue.video ? "Selección en " : CaptureQueue.video ? "Grabación en " : "Captura en ") + CaptureQueue.remaining + " s"
                    }
                    TextButton {
                        text: "Cancelar"
                        type: TextButton.Tonal
                        isRound: true
                        Accessible.name: text
                        Accessible.role: Accessible.Button
                        Accessible.onPressAction: clicked()
                        onClicked: CaptureQueue.cancel()
                    }
                }
            }
        }
    }

    IpcHandler {
        function open(): void {
            root.begin(false, false);
        }

        function openFreeze(): void {
            root.begin(true, false);
        }

        function openClip(): void {
            root.begin(false, true);
        }

        function openFreezeClip(): void {
            root.begin(true, true);
        }

        target: "picker"
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshot"
        description: "Seleccionar y editar una captura"
        onPressed: {
            root.begin(false, false);
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotFreeze"
        description: "Congelar la pantalla y editar una captura"
        onPressed: {
            root.begin(true, false);
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotClip"
        description: "Copiar una captura al portapapeles"
        onPressed: {
            root.begin(false, true);
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotFreezeClip"
        description: "Congelar la pantalla y copiar una captura"
        onPressed: {
            root.begin(true, true);
        }
    }
}

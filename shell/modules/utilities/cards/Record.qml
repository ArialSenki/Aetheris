pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.misc
import qs.services
import qs.modules.areapicker

StyledRect {
    id: root

    required property var props
    required property ScreenState screenState
    readonly property real nonAnimHeight: layout.implicitHeight + 2 * Tokens.padding.large
    readonly property bool recording: Recorder.running
    readonly property bool video: recording || props.videoSelected
    readonly property bool region: video ? (props.recordingMode.startsWith("screenshot_region") || props.recordingMode.startsWith("volume_up")) : props.captureRegion
    readonly property bool sound: props.recordingMode.startsWith("select_to_speak") || props.recordingMode.startsWith("volume_up")
    readonly property bool pending: CaptureQueue.pending
    readonly property bool available: enabled && !CaptureQueue.blocked && !pending && !CaptureQueue.selecting && !Recorder.busy && !recording
    readonly property var delays: [0, 3, 5, 10]
    readonly property string destination: region ? "Selección de zona" : screenState?.modelData?.name ?? ""
    readonly property string actionText: video ? (region ? "Elegir zona y grabar" : "Grabar pantalla")
        : region ? (props.captureEdit ? "Seleccionar y editar" : "Seleccionar y copiar")
        : props.captureEdit ? "Capturar y editar" : "Capturar y copiar"

    function setMode(area: bool, audio: bool): void {
        if (!available) return;
        props.recordingMode = audio ? (area ? "volume_up" : "select_to_speak") : area ? "screenshot_region" : "fullscreen";
    }

    function launch(): void {
        if (pending) {
            CaptureQueue.cancel();
            return;
        }
        if (!available || !screenState || (!screenState.utilities && !screenState.sidebar)) return;
        if (CaptureQueue.request(screenState.modelData, props.captureDelay, video, region, sound, props.captureEdit, props.captureFreeze)) {
            screenState.utilities = false;
            screenState.sidebar = false;
        }
    }

    implicitHeight: nonAnimHeight
    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer
    clip: true
    Behavior on implicitHeight {
        enabled: !Motion.reduced
        Anim { type: Anim.FastEffects }
    }

    Ref { service: Recorder }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            MaterialIcon {
                text: root.recording ? "fiber_manual_record" : root.video ? "screen_record" : "photo_camera"
                color: root.recording ? Colours.palette.m3error : Colours.palette.m3primary
                fill: root.recording ? 1 : 0
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Tokens.font.title.small
                    text: root.recording ? (Recorder.paused ? "Grabación en pausa" : "Grabando") : "Capturas y grabación"
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    text: Recorder.busy ? "Preparando…" : root.recording ? [Recorder.source, Recorder.sound ? "Con sonido" : "Sin sonido"].filter(Boolean).join(" · ")
                        : CaptureQueue.blocked ? "No disponible en modo de juego"
                        : root.pending ? "Cuenta atrás en " + (CaptureQueue.display?.name || "")
                        : root.destination + (root.video ? (root.sound ? " · Audio del equipo" : " · Sin audio") : " · Imagen PNG")
                }
            }
            Choice {
                objectName: "capture-delay"
                visible: !root.recording
                disabled: !root.available
                icon: "timer"
                text: root.props.captureDelay ? root.props.captureDelay + " s" : "Sin demora"
                Accessible.name: "Temporizador · " + text
                onClicked: root.props.captureDelay = root.delays[(root.delays.indexOf(root.props.captureDelay) + 1) % root.delays.length]
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !root.recording
            spacing: Tokens.spacing.small
            Choice {
                objectName: "capture-image"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "screenshot_region"
                text: "Captura"
                checked: !root.video
                onClicked: root.props.videoSelected = false
            }
            Choice {
                objectName: "capture-video"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "videocam"
                text: "Vídeo"
                checked: root.video
                onClicked: root.props.videoSelected = true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            visible: !root.recording
            Choice {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                objectName: "capture-region"
                icon: root.region ? "crop_free" : "desktop_windows"
                text: root.region ? "Región" : "Pantalla"
                Accessible.name: "Cambiar zona · " + text
                onClicked: {
                    if (root.video) root.setMode(!root.region, root.sound);
                    else root.props.captureRegion = !root.region;
                }
            }
            Choice {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                objectName: "capture-output"
                icon: root.video ? (root.sound ? "volume_up" : "volume_off") : root.props.captureEdit ? "edit" : "content_copy"
                text: root.video ? (root.sound ? "Con audio" : "Sin audio") : root.props.captureEdit ? "Editar" : "Copiar"
                Accessible.name: "Cambiar destino · " + text
                onClicked: {
                    if (root.video) root.setMode(root.region, !root.sound);
                    else root.props.captureEdit = !root.props.captureEdit;
                }
            }
            IconButton {
                objectName: "capture-freeze"
                visible: !root.video && root.region
                icon: "ac_unit"
                type: IconButton.Tonal
                isRound: true
                checked: root.props.captureFreeze
                disabled: !root.available
                Accessible.name: "Congelar imagen al seleccionar"
                Accessible.role: Accessible.CheckBox
                Accessible.checked: checked
                Accessible.onPressAction: if (visible && !disabled) clicked()
                activeFocusOnTab: enabled && !disabled
                Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                QQC.ToolTip.visible: hovered && visible
                QQC.ToolTip.delay: 280
                QQC.ToolTip.text: Accessible.name + (checked ? " · Sí" : " · No")
                onClicked: root.props.captureFreeze = !root.props.captureFreeze
            }
        }

        Choice {
            objectName: "capture-start"
            Layout.fillWidth: true
            visible: !root.recording
            type: IconTextButton.Filled
            icon: root.pending ? "close" : root.video ? "fiber_manual_record" : "photo_camera"
            text: root.pending ? "Cancelar cuenta atrás" : root.actionText
            disabled: !root.pending && !root.available
            onClicked: root.launch()
        }

        Loader {
            id: listOrControls
            active: root.video
            visible: active
            Layout.fillWidth: true
            asynchronous: true
            sourceComponent: root.recording ? recordingControls : recordingList
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { enabled: Motion.transition !== "none"; Anim { type: Anim.FastEffects } }
        }
    }

    component Choice: IconTextButton {
        isRound: true
        disabled: !root.available
        type: IconTextButton.Tonal
        activeFocusOnTab: enabled && !disabled
        stateLayer.manualHoverOverride: activeFocus
        Accessible.name: text
        Accessible.role: Accessible.Button
        Accessible.checked: checked
        Accessible.onPressAction: if (enabled && visible && !disabled) clicked()
        Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onEnterPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
    }

    Component {
        id: recordingList

        RecordingList {
            props: root.props
            screenState: root.screenState
        }
    }

    Component {
        id: recordingControls

        RowLayout {
            spacing: Tokens.spacing.medium

            StyledRect {
                radius: Tokens.rounding.full
                color: Recorder.paused ? Colours.palette.m3tertiary : Colours.palette.m3error

                implicitWidth: recText.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: recText.implicitHeight + Tokens.padding.large

                StyledText {
                    id: recText

                    anchors.centerIn: parent
                    animate: true
                    text: Recorder.paused ? Tr.trCtx("PAUSED", "recording status") : Tr.trCtx("REC", "recording status")
                    color: Recorder.paused ? Colours.palette.m3onTertiary : Colours.palette.m3onError
                    font: Tokens.font.mono.small
                }

                Behavior on implicitWidth {
                    Anim {}
                }

                SequentialAnimation on opacity {
                    running: root.visible && root.enabled && Recorder.running && !Recorder.paused && !Motion.reduced
                    alwaysRunToEnd: true
                    loops: Animation.Infinite

                    Anim {
                        from: 1
                        to: 0.62
                        duration: Tokens.anim.durations.large
                        easing: Tokens.anim.emphasizedAccel
                    }
                    Anim {
                        from: 0.62
                        to: 1
                        duration: Tokens.anim.durations.extraLarge
                        easing: Tokens.anim.emphasizedDecel
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: {
                    const elapsed = Recorder.elapsed;

                    const hours = Math.floor(elapsed / 3600);
                    const mins = Math.floor((elapsed % 3600) / 60);
                    const secs = Math.floor(elapsed % 60).toString().padStart(2, "0");

                    let time;
                    if (hours > 0)
                        time = `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
                    else
                        time = `${mins}:${secs}`;

                    // TRANSLATORS: %1 = elapsed recording duration, e.g. 01:23
                    return time;
                }
                font: Tokens.font.body.medium
                elide: Text.ElideMiddle
            }

            ButtonRow {
                spacing: Tokens.spacing.extraSmall

                IconButton {
                    disabled: Recorder.busy
                    activeFocusOnTab: enabled && !disabled
                    Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    shapeMorph: true
                    isRound: true
                    label.animate: true
                    icon: Recorder.paused ? "play_arrow" : "pause"
                    Accessible.name: Recorder.paused ? "Reanudar grabación" : "Pausar grabación"
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: if (enabled && !disabled) clicked()
                    QQC.ToolTip.text: Accessible.name
                    QQC.ToolTip.delay: 300
                    QQC.ToolTip.visible: hovered && (root.screenState?.utilities || root.screenState?.sidebar)
                    isToggle: true
                    checked: Recorder.paused
                    type: IconButton.Tonal
                    font: Tokens.font.icon.medium
                    onClicked: {
                        Recorder.togglePause();
                        internalChecked = Recorder.paused;
                    }

                    implicitWidth: {
                        // Ensure even size so icon is centered properly
                        const h = label.implicitHeight + Tokens.padding.large * 2;
                        if (h % 2 !== 0)
                            return h + 1;
                        return h;
                    }
                }

                IconButton {
                    disabled: Recorder.busy
                    activeFocusOnTab: enabled && !disabled
                    Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                    shapeMorph: true
                    isRound: true
                    icon: "stop"
                    Accessible.name: "Detener grabación"
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: if (enabled && !disabled) clicked()
                    QQC.ToolTip.text: Accessible.name
                    QQC.ToolTip.delay: 300
                    QQC.ToolTip.visible: hovered && (root.screenState?.utilities || root.screenState?.sidebar)
                    inactiveColour: Colours.palette.m3error
                    inactiveOnColour: Colours.palette.m3onError
                    font: Tokens.font.icon.medium
                    onClicked: Recorder.stop()

                    implicitWidth: {
                        // Ensure even size so icon is centered properly
                        const h = label.implicitHeight + Tokens.padding.large * 2;
                        if (h % 2 !== 0)
                            return h + 1;
                        return h;
                    }
                }
            }
        }
    }
}

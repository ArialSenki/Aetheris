pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Column {
    id: root

    required property ScreenState screenState

    function lockScreen(): void {
        if (!ready || !Config.lock.enabled || pending || SessionManager.locked) return;
        screenState.session = false;
        SessionManager.lockRequested();
    }

    property SessionButton pending
    readonly property bool ready: !!screenState?.session && !screenState?.launcher && enabled && visible

    function resetFocus(): void {
        cancel();
        if (ready)
            logout.forceActiveFocus();
    }
    function cancel() {
        delay.stop();
        expiry.stop();
        pending = null;
    }
    Timer { id: delay; interval: 450 }
    Timer { id: expiry; interval: 6500; onTriggered: root.cancel() }
    onReadyChanged: resetFocus()
    onScreenStateChanged: cancel()

    padding: Tokens.padding.large
    rightPadding: CUtils.clamp(padding - Config.border.thickness, 0, padding)
    spacing: Tokens.spacing.small
    readonly property int rowWidth: Math.max(244, Tokens.sizes.session.button * 3,
        Math.ceil(longestLabel.width) + Tokens.padding.large * 2 + Tokens.spacing.medium * 2 + 60)
    TextMetrics {
        id: longestLabel
        font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        text: logout.actionLabel
    }

    RowLayout {
        width: root.rowWidth
        spacing: Tokens.spacing.small
        ColumnLayout {
            Layout.leftMargin: Tokens.padding.small
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.pending ? "¿" + root.pending.actionLabel + "?" : "Sesión"
                color: root.pending ? Colours.palette.m3error : Colours.palette.m3onSurface
                font: Tokens.font.title.large
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                text: root.pending ? "Repite o pulsa Esc" : "↑ ↓ Elegir · Esc Salir"
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
        }
        IconButton {
            objectName: "sessionLock"
            visible: Config.lock.enabled && !root.pending
            type: IconButton.Text
            icon: "lock"
            activeFocusOnTab: visible
            Accessible.name: "Bloquear pantalla"
            Accessible.role: Accessible.Button
            Accessible.onPressAction: root.lockScreen()
            QQC.ToolTip.text: Accessible.name
            QQC.ToolTip.visible: hovered && root.ready
            QQC.ToolTip.delay: 350
            onClicked: root.lockScreen()
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.lockScreen(); }
            Keys.onEscapePressed: if (root.ready) root.screenState.session = false
        }
        IconButton {
            type: IconButton.Text
            icon: "close"
            Keys.onEscapePressed: if (root.ready) root.screenState.session = false
            Accessible.name: "Cerrar menú de sesión"
            Accessible.role: Accessible.Button
            Accessible.onPressAction: if (root.screenState) root.screenState.session = false
            QQC.ToolTip.text: "Cerrar menú · Esc"
            QQC.ToolTip.visible: hovered && root.ready
            QQC.ToolTip.delay: 350
            onClicked: if (root.screenState) root.screenState.session = false
        }
    }

    SessionButton {
        id: logout

        actionLabel: "Cerrar sesión"
        icon: Config.session.icons.logout
        command: Config.session.commands.logout

        KeyNavigation.down: suspend

        Component.onCompleted: if (root.ready) forceActiveFocus()
    }

    SessionButton {
        id: suspend
        actionLabel: "Suspender"
        icon: "bedtime"
        command: ["suspend"]

        KeyNavigation.up: logout
        KeyNavigation.down: hibernate
    }

    Loader {
        active: Config.paths.sessionGif.trim() !== ""
        visible: active
        anchors.horizontalCenter: parent.horizontalCenter

        sourceComponent: AnimatedImage {
            width: Tokens.sizes.session.button
            height: Tokens.sizes.session.button
            sourceSize.width: width * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1)

            playing: visible && root.screenState?.session && !Motion.reduced
            asynchronous: true
            speed: Config.general.sessionGifSpeed
            source: Paths.absolutePath(Config.paths.sessionGif)
            fillMode: AnimatedImage.PreserveAspectFit
        }
    }

    SessionButton {
        id: hibernate

        actionLabel: "Hibernar"
        icon: Config.session.icons.hibernate
        command: Config.session.commands.hibernate

        KeyNavigation.up: suspend
        KeyNavigation.down: reboot
    }

    SessionButton {
        id: reboot

        actionLabel: "Reiniciar"
        icon: Config.session.icons.reboot
        command: Config.session.commands.reboot

        KeyNavigation.up: hibernate
        KeyNavigation.down: shutdown
    }

    SessionButton {
        id: shutdown
        actionLabel: "Apagar"
        icon: Config.session.icons.shutdown
        command: Config.session.commands.shutdown
        KeyNavigation.up: reboot
    }

    component SessionButton: ButtonBase {
        id: button

        required property list<string> command
        required property string actionLabel
        required property string icon
        Accessible.role: Accessible.Button
        readonly property bool armed: root.pending === button
        Accessible.name: (armed ? "Confirmar " : "") + actionLabel
        Accessible.description: armed ? "Pulsa de nuevo para confirmar o Esc para cancelar" : ""
        Accessible.onPressAction: exec()
        disabled: !command.length || !command[0].trim()
        activeFocusOnTab: !disabled
        onDisabledChanged: if (disabled && armed) root.cancel()
        onActiveFocusChanged: if (!activeFocus && armed) root.cancel()
        QQC.ToolTip.text: armed ? "Pulsa de nuevo para confirmar · Esc para cancelar" : actionLabel
        QQC.ToolTip.delay: 350
        QQC.ToolTip.visible: hovered && root.ready

        function exec(): void {
            if (!root.ready || !enabled || disabled)
                return;
            if (!armed) {
                forceActiveFocus();
                root.pending = button;
                delay.restart();
                expiry.restart();
                return;
            }
            if (delay.running || !expiry.running)
                return;
            const command = [...button.command];
            root.cancel();
            root.screenState.session = false;
            if (!SessionManager.exec(command))
                Quickshell.execDetached(command);
        }

        implicitWidth: root.rowWidth
        implicitHeight: Math.max(Tokens.sizes.session.button * 0.74, label.implicitHeight + Tokens.padding.large * 2)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.large
            anchors.rightMargin: Tokens.padding.large
            spacing: Tokens.spacing.medium
            MaterialIcon {
                scale: button.pressed && !Motion.reduced ? 0.9 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                text: button.armed ? "warning" : button.icon
                color: button === shutdown && !button.armed ? Colours.palette.m3error : button.onColour
                fill: button.activeFocus ? 1 : 0
                fontStyle: Tokens.font.icon.large
                Behavior on fill { Anim { type: Anim.DefaultEffects } }
            }
            StyledText {
                id: label
                Layout.fillWidth: true
                text: button.actionLabel
                elide: Text.ElideRight
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                color: button.onColour
            }
            MaterialIcon {
                text: button.armed ? (delay.running ? "hourglass_top" : "check") : "keyboard_return"
                fontStyle: Tokens.font.icon.medium
                color: button.onColour
                opacity: button.activeFocus || button.armed ? 1 : 0
                Behavior on opacity { Anim { type: Anim.DefaultEffects } }
            }
        }

        inactiveColour: armed ? Colours.palette.m3errorContainer : activeFocus ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        inactiveOnColour: armed ? Colours.palette.m3onErrorContainer : activeFocus ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
        radius: pressed && !Motion.reduced ? Tokens.rounding.medium : activeFocus ? Tokens.rounding.extraLarge : Tokens.rounding.largeIncreased
        onClicked: exec()

        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) exec(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) exec(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) exec(); }
        Keys.onEscapePressed: {
            if (root.pending) root.cancel();
            else if (root.ready) root.screenState.session = false;
        }
        Keys.onPressed: event => {
            if (!Config.session.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if ((event.key === Qt.Key_J || event.key === Qt.Key_N) && KeyNavigation.down) {
                    KeyNavigation.down.focus = true;
                    event.accepted = true;
                } else if ((event.key === Qt.Key_K || event.key === Qt.Key_P) && KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier) && KeyNavigation.down) {
                KeyNavigation.down.focus = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                if (KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell.Bluetooth
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import Caelestia.State
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus
import qs.modules.bar.popouts as BarPopouts

StyledRect {
    id: root

    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts

    property bool changingWifi
    property string wifiError

    function changeWifi(): void {
        if (!enabled || changingWifi || Nmcli.pendingConnection)
            return;
        changingWifi = true;
        wifiError = "";
        Nmcli.toggleWifi(result => {
            if (!root) return;
            root.changingWifi = false;
            if (!result?.success)
                root.wifiError = "No se pudo cambiar el Wi-Fi. Vuelve a intentarlo.";
        });
    }

    function configure(panel: int): void {
        if (!enabled || !screenState) return;
        screenState.utilities = false;
        screenState.sidebar = false;
        WindowFactory.create(null, {initialPage: panel});
    }

    readonly property var quickToggles: {
        const seenIds = new Set();

        return Config.utilities.quickToggles.values.filter(item => {
            if (!item.enabled || seenIds.has(item.id) || !["wifi", "bluetooth", "mic", "settings", "gameMode", "wallpaperPlaying", "dnd", "vpn"].includes(item.id))
                return false;

            // A static wallpaper cannot be paused. Keep the saved preference.
            if (item.id === "wallpaperPlaying" && !/\.(mp4|m4v|webm|mov|mkv|avi|mpeg|mpg|ogv|wmv|flv|3gp|ts)$/i.test(Wallpapers.actualCurrent))
                return false;

            if (item.id === "vpn" && (!GlobalConfig.utilities.vpn.enabled || !GlobalConfig.utilities.vpn.selectedProvider.length))
                return false;

            seenIds.add(item.id);
            return true;
        });
    }
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            IconButton {
                icon: "tune"
                type: IconButton.Tonal
                isRound: true
                Accessible.name: "Personalizar paneles"
                Accessible.role: Accessible.Button
                Accessible.onPressAction: if (enabled) clicked()
                activeFocusOnTab: true
                stateLayer.manualHoverOverride: activeFocus
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
                QQC.ToolTip.text: Accessible.name
                QQC.ToolTip.delay: 350
                QQC.ToolTip.visible: hovered
                onClicked: root.configure(7)
            }
            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Quick toggles")
                font: Tokens.font.title.small
                elide: Text.ElideRight
            }
        }

        StyledText {
            visible: !root.quickToggles.length
            text: "Añade accesos en Paneles → Utilidades"
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }

        StyledText {
            Layout.fillWidth: true
            visible: !!text
            text: root.wifiError
            color: Colours.palette.m3error
            wrapMode: Text.Wrap
            font: Tokens.font.body.small
            Accessible.role: Accessible.AlertMessage
        }

        GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, Math.min(root.width < 295 ? 2 : 3, root.quickToggles.length))
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small
            uniformCellWidths: true

            Repeater {
                model: root.quickToggles
                delegate: DelegateChooser {
                    role: "id"

                    DelegateChoice {
                        roleValue: "wifi"
                        delegate: Toggle {
                            page: 1
                            actionLabel: root.changingWifi ? "Cambiando el Wi-Fi" : "Wi-Fi"
                            shortLabel: root.changingWifi ? "Cambiando…" : "Wi-Fi"
                            icon: root.changingWifi ? "sync" : checked ? "wifi" : "wifi_off"
                            checked: Nmcli.wifiEnabled
                            disabled: root.changingWifi || !!Nmcli.pendingConnection
                            onClicked: root.changeWifi()
                        }
                    }
                    DelegateChoice {
                        roleValue: "bluetooth"
                        delegate: Toggle {
                            page: 2
                            actionLabel: "Bluetooth"
                            icon: "bluetooth"
                            disabled: !Bluetooth.defaultAdapter
                            checked: Bluetooth.defaultAdapter?.enabled ?? false
                            onClicked: {
                                const adapter = Bluetooth.defaultAdapter;
                                if (adapter)
                                    adapter.enabled = !adapter.enabled;
                            }
                        }
                    }
                    DelegateChoice {
                        roleValue: "mic"
                        delegate: Toggle {
                            page: 3
                            actionLabel: "Micrófono"
                            icon: "mic"
                            disabled: !Audio.source?.audio
                            checked: !!Audio.source?.audio && !Audio.sourceMuted
                            onClicked: {
                                const audio = Audio.source?.audio;
                                if (audio)
                                    audio.muted = !audio.muted;
                            }
                        }
                    }
                    DelegateChoice {
                        roleValue: "settings"
                        delegate: Toggle {
                            actionLabel: "Ajustes de Aetheris"
                            shortLabel: "Ajustes"
                            icon: "settings"
                            inactiveOnColour: Colours.palette.m3onSurfaceVariant
                            isToggle: false
                            onClicked: root.configure(5)
                        }
                    }
                    DelegateChoice {
                        roleValue: "gameMode"
                        delegate: Toggle {
                            actionLabel: "Modo de juego"
                            shortLabel: "Juego"
                            icon: "gamepad"
                            checked: RuntimeState.gameMode
                            onClicked: RuntimeState.gameMode = !RuntimeState.gameMode
                        }
                    }
                    DelegateChoice {
                        roleValue: "wallpaperPlaying"
                        delegate: Toggle {
                            page: 0
                            actionLabel: "Reproducción del fondo"
                            shortLabel: "Fondo"
                            icon: "smart_display"
                            checked: PersistentState.wallpaperPlaying
                            onClicked: PersistentState.wallpaperPlaying = !PersistentState.wallpaperPlaying
                        }
                    }
                    DelegateChoice {
                        roleValue: "dnd"
                        delegate: Toggle {
                            page: 9
                            actionLabel: "No molestar"
                            icon: "notifications_off"
                            checked: PersistentState.doNotDisturb
                            onClicked: PersistentState.doNotDisturb = !PersistentState.doNotDisturb
                        }
                    }
                    DelegateChoice {
                        roleValue: "vpn"
                        delegate: Toggle {
                            page: 1
                            actionLabel: "VPN"
                            icon: "vpn_key"
                            checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                            disabled: VPN.connecting || VPN.disconnecting
                            isToggle: VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                            inactiveOnColour: Colours.palette.m3onSurfaceVariant
                            onClicked: VPN.toggle()
                        }
                    }
                }
            }
        }
    }

    component Toggle: ButtonBase {
        id: control
        property int page: -1
        readonly property string more: page < 0 ? "" : " · Clic derecho para configurar"
        required property string icon
        TapHandler {
            enabled: control.page >= 0
            acceptedButtons: Qt.RightButton
            onTapped: root.configure(control.page)
        }
        Keys.onMenuPressed: if (page >= 0) root.configure(page)

        property string shortLabel: actionLabel
        required property string actionLabel
        Accessible.role: isToggle ? Accessible.CheckBox : Accessible.Button
        Accessible.name: actionLabel
        Accessible.checkable: isToggle
        Accessible.checked: checked
        Accessible.onPressAction: if (enabled && !disabled) clicked()
        QQC.ToolTip.text: actionLabel + (disabled ? " · No disponible" : isToggle ? (checked ? " · Activado" : " · Desactivado") : "") + more
        QQC.ToolTip.delay: 300
        QQC.ToolTip.visible: (hovered || (disabled && unavailableHover.hovered)) &&
            (root.screenState?.utilities || root.screenState?.sidebar)
        HoverHandler { id: unavailableHover; enabled: control.disabled }
        Accessible.description: (disabled ? "No disponible" : "") + more
        activeFocusOnTab: !disabled || activeFocus
        stateLayer.manualHoverOverride: activeFocus
        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onEnterPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }

        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        activeColour: Colours.palette.m3primaryContainer
        activeOnColour: Colours.palette.m3onPrimaryContainer
        inactiveOnColour: Colours.palette.m3onSurfaceVariant
        isToggle: true
        // Network and Bluetooth changes can fail asynchronously. The visible
        // selection must always reflect the service, even after a failed toggle.
        onInternalCheckedChanged: {
            if (internalChecked !== checked)
                Qt.callLater(() => internalChecked = checked);
        }
        defaultRadius: Tokens.rounding.medium
        checkedRadius: Tokens.rounding.large
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitWidth: 100
        implicitHeight: stack.implicitHeight + Tokens.padding.medium * 2

        // An active state should also be recognisable without relying on colour.
        MaterialIcon {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.small
            text: "check"
            fontStyle: Tokens.font.icon.small
            color: control.onColour
            opacity: control.checked && control.isToggle && !control.disabled && control.width > 84 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { Anim { type: Anim.FastEffects } }
        }

        Column {
            id: stack
            anchors.centerIn: parent
            width: Math.max(0, parent.width - Tokens.padding.small * 2)
            spacing: Tokens.spacing.extraSmall
            MaterialIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: control.icon
                scale: Motion.reduced ? 1 : control.pressed ? 0.9 : control.hovered ? 1.08 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                fontStyle: Tokens.font.icon.medium
                color: control.onColour
                fill: control.checked ? 1 : 0
                Behavior on fill { Anim { type: Anim.DefaultEffects } }
            }
            StyledText {
                width: parent.width
                text: control.shortLabel
                color: control.onColour
                horizontalAlignment: Text.AlignHCenter
                font: Tokens.font.label.medium
                elide: Text.ElideRight
            }
        }
    }
}

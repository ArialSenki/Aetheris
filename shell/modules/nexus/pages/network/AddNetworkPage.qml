pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

// Sub-page for manually adding a (typically hidden) Wi-Fi network. Reached from
// the "Add network" row on NetworkPage via nState.openSubPage.
PageBase {
    id: root

    // Security model: index 0 = none, 1 = WPA/WPA2/WPA3 personal.
    readonly property bool secured: securitySelect.active !== noneItem
    property bool connecting: false
    property bool failed: false
    property string message
    onSecuredChanged: {
        if (!secured && passwordField)
            passwordField.text = "";
        failed = false;
        message = "";
    }
    property bool dismissed: false

    Component.onCompleted: {
        if (root.nState.selectedNetworkSsid) {
            ssidField.text = root.nState.selectedNetworkSsid;
            hiddenToggle.checked = false;
            passwordField.forceActiveFocus();
        }
    }

    function submit(): void {
        if (root.connecting || root.dismissed)
            return;
        const ssid = ssidField.text;
        if (!ssid.trim()) {
            ssidField.isError = true;
            ssidField.forceActiveFocus();
            return;
        }
        if (root.secured && passwordField.text.length < 8) {
            passwordField.isError = true;
            passwordField.forceActiveFocus();
            return;
        }

        root.failed = false;
        root.message = "";
        root.connecting = true;

        Nmcli.addHiddenNetwork(ssid, root.secured ? passwordField.text : "", root.secured ? "wpa" : "none", hiddenToggle.checked, result => {
            if (!root || root.dismissed)
                return;
            root.connecting = false;
            root.message = result?.message || "";
            if (result?.temporary)
                return;
            if (result?.success) {
                root.nState.closeSubPage();
            } else {
                root.failed = true;
                if (root.secured && !root.message)
                    passwordField.isError = true;
            }
        });
        passwordField.text = "";
    }

    title: Tr.tr("Add network")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        Connections {
            function onSubPageClosed(): void {
                root.dismissed = true;
                passwordField.text = "";
            }

            target: root.nState
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall
            text: root.secured ? "La contraseña se envía a NetworkManager. La red se guarda al conectar." : "Red abierta. La conexión Wi-Fi no estará cifrada."
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        StyledTextField {
            id: ssidField
            enabled: !root.connecting

            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            // TRANSLATORS: SSID is a protocol term, leave it untranslated
            placeholderText: Tr.tr("Network name (SSID)")
            // TRANSLATORS: sample network name, translate the e.g. but the name is a placeholder
            supportingText: Tr.tr("e.g. MyHiddenNetwork")
            leadingIcon: "wifi"
            errorText: Tr.tr("Network name is required")
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText

            onAccepted: root.secured ? passwordField.forceActiveFocus() : root.submit()
        }

        ToggleRow {
            id: hiddenToggle
            enabled: !root.connecting

            first: true
            text: Tr.tr("Hidden network")
            subtext: "Buscar aunque no sea visible"
            checked: true
        }

        SelectRow {
            id: securitySelect
            enabled: !root.connecting

            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            last: !root.secured
            label: Tr.tr("Security")
            // TRANSLATORS: WPA/WPA2/WPA3 are protocol names, leave them untranslated
            fallbackText: root.cappedWidth < 460 ? "WPA personal" : Tr.tr("WPA/WPA2/WPA3 Personal")
            fallbackIcon: "lock"

            menuItems: [
                MenuItem {
                    icon: "lock"
                    // TRANSLATORS: WPA/WPA2/WPA3 are protocol names, leave them untranslated
                    text: root.cappedWidth < 460 ? "WPA personal" : Tr.tr("WPA/WPA2/WPA3 Personal")
                },
                MenuItem {
                    id: noneItem

                    icon: "lock_open"
                    text: Tr.trCtx("None (open)", "wifi security type")
                }
            ]

            Behavior on bottomLeftRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on bottomRightRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.bottomMargin: root.secured ? 0 : -parent.spacing
            implicitHeight: root.secured ? passwordField.implicitHeight : 0
            opacity: root.secured ? 1 : 0

            Behavior on Layout.bottomMargin {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on implicitHeight {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            StyledTextField {
                id: passwordField

                anchors.left: parent.left
                anchors.right: parent.right

                enabled: root.secured && !root.connecting
                placeholderText: Tr.tr("Password")
                leadingIcon: "key"
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                maximumLength: 64
                onTextEdited: { root.failed = false; root.message = ""; isError = false; }
                // TRANSLATORS: WPA is a protocol name, leave it untranslated
                supportingText: "WPA · Mínimo 8 caracteres"
                errorText: root.failed ? Tr.tr("Connection failed — check the password") : "Usa al menos 8 caracteres"

                onAccepted: root.submit()
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: !!root.message || (root.failed && !root.secured)
            text: root.message || "No se pudo conectar. Comprueba el nombre y la seguridad de la red."
            color: root.failed ? Colours.palette.m3error : Colours.palette.m3primary
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: Tokens.spacing.extraSmall - parent.spacing
            spacing: Tokens.spacing.small

            TextButton {
                Layout.fillHeight: true
                isRound: true
                horizontalPadding: Tokens.padding.extraLarge
                type: TextButton.Tonal
                text: root.connecting ? "Cerrar" : Tr.trCtx("Cancel", "button")
                onClicked: root.nState.closeSubPage()
            }

            // Connect button — swaps to a loading spinner while connecting,
            // matching the Wi-Fi list connect animation.
            ButtonBase {
                id: connectBtn

                shapeMorph: true
                isRound: true
                inactiveColour: Colours.palette.m3primary
                inactiveOnColour: Colours.palette.m3onPrimary
                stateLayer.disabled: root.connecting || ssidField.text.trim().length === 0

                implicitWidth: connectMetrics.width + Tokens.padding.extraLarge * 2
                implicitHeight: connectMetrics.height + Tokens.padding.medium * 2

                onClicked: {
                    if (!root.connecting && ssidField.text.trim().length > 0)
                        root.submit();
                }

                TextMetrics {
                    id: connectMetrics

                    text: Tr.tr("Connect")
                    font: connectBtn.font
                }

                AnimLoader {
                    id: connectContent

                    anchors.centerIn: parent
                    sourceComp: root.connecting ? connectLoadingComp : connectTextComp
                    outAnimType: Anim.SlowEffects
                    inAnimType: Anim.SlowEffects
                }

                Component {
                    id: connectLoadingComp

                    LoadingIndicator {
                        implicitSize: Math.round(Tokens.font.body.medium.pointSize * 1.4)
                        color: connectBtn.onColour
                    }
                }

                Component {
                    id: connectTextComp

                    StyledText {
                        text: connectMetrics.text
                        font: connectBtn.font
                        color: connectBtn.onColour
                    }
                }
            }
        }
    }
}

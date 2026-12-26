pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property PopoutState popouts
    property var network: null
    readonly property bool shouldBeVisible: popouts.hasCurrent && popouts.currentName === "wirelesspassword"
    property bool connecting
    property bool temporary
    property string message
    property int attempt: 0

    function reset(): void {
        ++attempt;
        field.text = "";
        connecting = false;
        temporary = false;
        message = "";
    }

    function closeDialog(): void {
        reset();
        if (shouldBeVisible)
            popouts.currentName = "network";
    }

    function submit(): void {
        if (!shouldBeVisible || !network || connecting || temporary || !field.length)
            return;
        connecting = true;
        message = "";
        const token = ++attempt;
        NetworkConnection.connectWithPassword(network, field.text, result => {
            if (!root || !root.shouldBeVisible || token !== root.attempt)
                return;
            root.connecting = false;
            root.temporary = !!result?.temporary;
            if (result?.success && !root.temporary)
                root.closeDialog();
            else {
                root.message = result?.message || "No se pudo conectar. Comprueba la contraseña.";
                if (!root.temporary)
                    field.forceActiveFocus();
            }
        });
        field.text = "";
    }

    spacing: Tokens.spacing.medium
    implicitWidth: 384
    enabled: shouldBeVisible
    Keys.onEscapePressed: closeDialog()
    onShouldBeVisibleChanged: {
        if (!field) return;
        reset();
        if (shouldBeVisible) field.forceActiveFocus();
    }
    Component.onCompleted: if (shouldBeVisible) field.forceActiveFocus()

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium
        StyledRect {
            implicitWidth: 48
            implicitHeight: 48
            radius: width / 2
            color: Colours.tPalette.m3primaryContainer
            MaterialIcon {
                anchors.centerIn: parent
                text: root.temporary ? "wifi" : "wifi_lock"
                color: Colours.palette.m3onPrimaryContainer
                fontStyle: Tokens.font.icon.medium
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                text: root.network?.ssid || "Red Wi-Fi"
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font: Tokens.font.title.medium
            }
            StyledText {
                text: root.connecting ? "Estableciendo conexión…" : "Wi-Fi · Red protegida"
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }

    StyledTextField {
        id: field
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.topMargin: Tokens.spacing.small
        visible: !root.temporary
        enabled: !root.connecting
        focus: true
        placeholderText: "Contraseña"
        Accessible.name: placeholderText
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        maximumLength: 64
        leadingIcon: "key"
        onAccepted: root.submit()
        onTextEdited: root.message = ""
        Keys.onEscapePressed: root.closeDialog()
    }
    StyledText {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        wrapMode: Text.Wrap
        text: root.message || "La red se guardará después de conectar."
        color: root.message && !root.temporary ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small
        TextButton {
            Layout.fillWidth: true
            Layout.minimumHeight: 40
            type: TextButton.Tonal
            isRound: true
            text: root.connecting || root.temporary ? "Cerrar" : "Cancelar"
            onClicked: root.closeDialog()
        }
        TextButton {
            Layout.fillWidth: true
            Layout.minimumHeight: 40
            type: TextButton.Filled
            isRound: true
            visible: !root.temporary
            text: root.connecting ? "Conectando…" : "Conectar"
            disabled: !root.network || !field.length || root.connecting
            onClicked: root.submit()
        }
    }
}

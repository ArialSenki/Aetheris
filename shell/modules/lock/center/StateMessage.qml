pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.lock

Item {
    id: root

    required property Pam pam

    readonly property string msg: {
        // Errors
        if (pam.fprint.state === Pam.Error)
            return Tr.tr("FP ERROR: %1").arg(pam.fprint.message || pam.fprint.errorMessage);
        if (pam.face.state === Pam.Error)
            return Tr.tr("FACE ERROR: %1").arg(pam.face.message || pam.face.errorMessage);
        if (pam.state === Pam.Error)
            return Tr.tr("PW ERROR: %1").arg(pam.lockMessage || pam.passwordErrorMessage);

        // Fprint/face fail
        if (pam.state !== Pam.MaxTries) {
            if (pam.fprint.state === Pam.Failed)
                // TRANSLATORS: %1 = attempts used so far, %2 = maximum attempts allowed
                return Tr.tr("Fingerprint not recognised (%1/%2). Please try again or use password.").arg(pam.fprint.tries).arg(GlobalConfig.lock.maxFprintTries);
            if (pam.face.state === Pam.Failed)
                // TRANSLATORS: %1 = attempts used so far, %2 = maximum attempts allowed
                return Tr.tr("Face not recognised (%1/%2). Please try again or use password.").arg(pam.face.tries).arg(pam.face.maxTries);
        } else {
            if (pam.fprint.state === Pam.Failed)
                // TRANSLATORS: %1 = attempts used so far, %2 = maximum attempts allowed
                return Tr.tr("Fingerprint not recognised (%1/%2). Please try again.").arg(pam.fprint.tries).arg(GlobalConfig.lock.maxFprintTries);
            if (pam.face.state === Pam.Failed)
                // TRANSLATORS: %1 = attempts used so far, %2 = maximum attempts allowed
                return Tr.tr("Face not recognised (%1/%2). Please try again.").arg(pam.face.tries).arg(pam.face.maxTries);
        }

        if (pam.lockMessage) // Message from PAM, e.g. account locked
            return pam.lockMessage;

        // Password fail
        if (pam.state === Pam.Failed) {
            if (pam.fprint.available && pam.fprint.state !== Pam.MaxTries)
                return Tr.tr("Incorrect password. Please try again or use fingerprint.");
            if (pam.face.available && pam.face.state !== Pam.MaxTries)
                return Tr.tr("Incorrect password. Please try again or use face.");
            return Tr.tr("Incorrect password. Please try again.");
        }

        // Maxed out
        if (pam.state === Pam.MaxTries) {
            if (pam.fprint.available && pam.fprint.state !== Pam.MaxTries)
                return Tr.tr("Maximum password attempts reached. Please use fingerprint.");
            if (pam.face.available && pam.face.state !== Pam.MaxTries)
                return Tr.tr("Maximum password attempts reached. Please use face.");
            if (pam.fprint.available || pam.face.available)
                return Tr.tr("Maximum attempts for all authentication methods reached.");
            return Tr.tr("Maximum password attempts reached.");
        }
        if (pam.fprint.state === Pam.MaxTries)
            return Tr.tr("Maximum fingerprint attempts reached. Please use password.");
        if (pam.face.state === Pam.MaxTries)
            return Tr.tr("Maximum face attempts reached. Please use password.");

        return "";
    }

    // Keep keyboard state readable while the independent feedback text
    // changes. Reserve two lines so the input remains in its original place.
    readonly property string keyboardName: {
        const name = Hypr.kbLayoutFull;
        return ({"Spanish": "Español", "Spanish (Latin American)": "Español (Latinoamérica)",
            "English (US)": "Inglés (EE. UU.)", "English (UK)": "Inglés (RU)"})[name] || name;
    }
    implicitHeight: badges.height + Tokens.spacing.small + Math.max(message.implicitHeight, 46)

    Row {
        id: badges
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Tokens.spacing.small

        Badge {
            icon: "keyboard"
            label: root.keyboardName
            labelLimit: Math.max(50, Math.min(196, root.width - 68 - (caps.visible ? caps.width + badges.spacing : 0) - (num.visible ? num.width + badges.spacing : 0)))
        }
        Badge {
            id: caps
            objectName: "lockCaps"
            visible: Hypr.capsLock
            icon: "keyboard_capslock"
            label: "Mayús"
            warning: true
        }
        Badge {
            id: num
            objectName: "lockNum"
            visible: Hypr.numLock
            icon: "pin"
            label: "Núm"
        }
    }

    StyledText {
        id: message
        objectName: "lockFeedback"
        anchors.top: badges.bottom
        anchors.topMargin: Tokens.spacing.small
        anchors.left: parent.left
        anchors.right: parent.right
        text: root.msg
        textFormat: Text.PlainText
        color: Colours.palette.m3error
        font: Tokens.font.body.small
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere

        Connections {
            target: root.pam
            function onFlashMsg(): void { pulse.restart(); }
        }
        onTextChanged: if (message.text) pulse.restart()
        Anim {
            id: pulse
            target: message
            property: "opacity"
            from: 0.62
            to: 1
            type: Anim.FastEffects
        }
    }

    component Badge: StyledRect {
        id: pill
        required property string icon
        required property string label
        property int labelLimit: 86
        property bool warning
        readonly property color ink: warning ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
        radius: height / 2
        color: warning ? Colours.palette.m3errorContainer : Colours.tPalette.m3surfaceContainer
        implicitWidth: inner.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: inner.implicitHeight + Tokens.padding.extraSmall * 2

        Row {
            id: inner
            anchors.centerIn: parent
            spacing: Tokens.spacing.extraSmall
            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: pill.icon
                color: pill.ink
                fontStyle: Tokens.font.icon.small
                fill: pill.warning ? 1 : 0
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, pill.labelLimit)
                color: pill.ink
                text: pill.label
                font: Tokens.font.label.medium
                elide: Text.ElideRight
            }
        }
    }
}

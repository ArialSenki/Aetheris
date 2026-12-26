pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.lock.center

Item {
    id: root

    required property var lock
    readonly property real centerScale: Math.min(1, Math.max(0.45, height / 850), width / 512)
    readonly property bool small: height < 530

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.topMargin: Math.round(root.height * 0.035)
        anchors.bottomMargin: Tokens.padding.small
        spacing: root.small ? Tokens.spacing.small : Tokens.spacing.medium

        Item { Layout.fillHeight: true; Layout.preferredHeight: 1 }
        Clock {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: root.width
            centerScale: root.centerScale
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.width
            visible: LockStyle.dateStyle !== "hidden"
            text: Time.format(LockStyle.dateStyle === "short" ? "ddd, d MMM" :
                Tr.locale.name.startsWith("es") ? "dddd, d 'de' MMMM 'de' yyyy" : "dddd, d MMMM yyyy")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.title.builders.medium.scale(root.small ? 0.86 : 1).build()
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Halo {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: height
            Layout.fillHeight: true
            Layout.preferredHeight: root.height * 0.36
            Layout.maximumHeight: Math.min(root.width * 0.72, root.height * 0.38)
            Layout.minimumHeight: 0
            visible: root.height >= 380
        }

        // The actual field owns focus, keys and submission. Only the frame
        // changes here. Its preferred width stays fixed during input.
        PasswordInput {
            objectName: "lockInput"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(root.width - Tokens.padding.medium, Math.max(316, root.width * 0.82))
            centerScale: Math.max(0.85, root.centerScale)
            centerWidth: Math.round(root.width)
            lock: root.lock
            color: Colours.tPalette.m3surfaceContainerHigh
            border.width: 1
            border.color: Qt.alpha(Colours.palette.m3primary, 0.34)
        }

        StateMessage {
            Layout.fillWidth: true
            Layout.minimumHeight: implicitHeight
            pam: root.lock.pam
        }
        Item { Layout.fillHeight: true; Layout.preferredHeight: 1 }
    }
}

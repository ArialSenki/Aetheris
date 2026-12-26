pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.services

ColumnLayout {
    id: root

    required property var lock
    readonly property bool permitted: LockStyle.writable && !Config.lock.hideNotifs && LockStyle.notifications !== "hidden"
    readonly property int pending: permitted ? Notifs.notClosed.length : 0
    readonly property bool detailed: permitted && LockStyle.notifications === "full" && pending > 0

    visible: permitted
    anchors.fill: parent
    anchors.margins: Tokens.padding.large
    spacing: Tokens.spacing.medium

    RowLayout {
        Layout.fillWidth: true
        visible: root.detailed
        spacing: Tokens.spacing.small
        MaterialIcon {
            text: "notifications"
            fontStyle: Tokens.font.icon.medium
            color: Colours.palette.m3primary
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.trN("%n notification", "%n notifications", root.pending)
            color: Colours.palette.m3onSurface
            font: Tokens.font.title.medium
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: true
        visible: !root.detailed
        spacing: Tokens.spacing.small
        StyledRect {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: root.height < 155 ? 46 : 70
            implicitHeight: implicitWidth
            radius: width / 2
            color: Colours.palette.m3primaryContainer
            MaterialIcon {
                anchors.centerIn: parent
                text: root.pending ? "notifications" : "notifications_none"
                fill: root.pending ? 1 : 0
                color: Colours.palette.m3onPrimaryContainer
                fontStyle: root.height < 155 ? Tokens.font.icon.medium : Tokens.font.icon.large
            }
        }
        StyledText {
            objectName: "lockCount"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.pending > 0 ? Tr.trN("%n notification", "%n notifications", root.pending) : Tr.tr("No notifications")
            font: Tokens.font.title.medium
            color: Colours.palette.m3onSurface
        }
        StyledText {
            visible: root.pending > 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            text: "Desbloquea para ver el contenido"
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }
    }

    // Private mode never instantiates the previews or reads their text.
    Loader {
        objectName: "lockPreviews"
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.detailed
        active: root.detailed
        sourceComponent: StyledListView {
            spacing: Tokens.spacing.small
            clip: true
            model: ScriptModel {
                values: root.detailed ? [...new Set(Notifs.notClosed.map(n => n.appName))] : []
            }
            delegate: NotifGroup {}
            add: Transition {
                Anim { type: Anim.FastEffects; property: "opacity"; from: 0; to: 1 }
            }
            displaced: Transition {
                Anim { type: Anim.DefaultEffects; property: "y" }
            }
        }
    }
}

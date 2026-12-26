pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import Caelestia.I18n
import qs.components
import qs.services

ColumnLayout {
    id: root

    required property var client
    property bool moveToWsExpanded
    readonly property string address: String(client?.address ?? "").replace(/^0x/i, "")
    readonly property int workspaceNumber: Number(client?.lastIpcObject?.workspace?.id ?? client?.workspace?.name) || 0
    readonly property int firstWorkspace: Math.floor((Math.max(1, workspaceNumber) - 1) / 10) * 10 + 1
    enabled: !SessionManager.locked && /^[0-9a-f]{1,16}$/i.test(address)
    opacity: enabled ? 1 : 0.46
    onClientChanged: moveToWsExpanded = false

    function send(command: string): void {
        if (!enabled || !visible) return;
        const chosen = client;
        const address = "0x" + root.address;
        const pid = Number(chosen?.lastIpcObject?.pid);
        const stable = String(chosen?.lastIpcObject?.stableId ?? "");
        if (!Number.isInteger(pid) || pid <= 0) return;
        Hypr.extras.batchRequest(["j/locked", "j/clients"], (lock, clients) => {
            if (!root || !root.visible || !root.enabled || root.client !== chosen || lock?.locked !== false) return;
            if (clients?.some(c => c.address === address && c.pid === pid && (!stable || String(c.stableId) === stable) && c.mapped && !c.hidden))
                Hypr.dispatch(command);
        });
    }

    anchors.fill: parent
    spacing: Tokens.spacing.small

    StyledRect {
        id: workspaceToggle

        objectName: "workspaceToggle"
        Layout.fillWidth: true
        Layout.topMargin: Tokens.padding.large
        Layout.leftMargin: Tokens.padding.large
        Layout.rightMargin: Tokens.padding.large
        implicitHeight: Math.max(38, moveToWsIcon.implicitHeight + Tokens.padding.medium)
        radius: Tokens.rounding.medium
        color: root.moveToWsExpanded ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainerHigh

        function toggle(): void {
            if (enabled)
                root.moveToWsExpanded = !root.moveToWsExpanded;
        }

        Accessible.role: Accessible.Button
        Accessible.name: Tr.tr("Move to workspace")
        Accessible.expandable: true
        Accessible.expanded: root.moveToWsExpanded
        Accessible.onPressAction: toggle()
        activeFocusOnTab: enabled
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) toggle(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) toggle(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) toggle(); }

        StateLayer {
            radius: parent.radius
            manualHoverOverride: workspaceToggle.activeFocus
            onClicked: workspaceToggle.toggle()
        }

        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.padding.medium
            anchors.right: moveToWsIcon.left
            anchors.rightMargin: Tokens.spacing.small
            anchors.verticalCenter: parent.verticalCenter
            text: Tr.tr("Move to workspace")
            font: Tokens.font.title.small
            color: root.moveToWsExpanded ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
            elide: Text.ElideRight
        }

        MaterialIcon {
            id: moveToWsIcon
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padding.medium
            anchors.verticalCenter: parent.verticalCenter
            text: "expand_more"
            rotation: root.moveToWsExpanded ? 180 : 0
            color: root.moveToWsExpanded ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
            fontStyle: Tokens.font.icon.medium
            Behavior on rotation {
                enabled: !Motion.reduced
                Anim { type: Anim.FastSpatial }
            }
        }
    }

    GridLayout {
        id: wsGrid

        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.large
        Layout.rightMargin: Tokens.padding.large
        property real reveal: root.moveToWsExpanded ? 1 : 0
        Layout.bottomMargin: reveal * Tokens.spacing.medium
        Layout.preferredHeight: reveal * implicitHeight
        opacity: reveal
        clip: true
        enabled: root.moveToWsExpanded
        Layout.minimumHeight: 0

        rowSpacing: Tokens.spacing.small
        columnSpacing: Tokens.spacing.small
        columns: 5

        Behavior on reveal {
            enabled: Motion.transition !== "none"
            NumberAnimation {
                duration: Motion.ms(145)
                easing.type: Easing.OutCubic
            }
        }

        Repeater {
            model: 10

            WButton {
                required property int index
                readonly property int wsId: root.firstWorkspace + index
                readonly property bool isCurrent: root.workspaceNumber === wsId

                onClicked: {
                    root.send(`hl.dsp.window.move({ window = "address:0x${root.address}", workspace = "${wsId}", follow = true })`);
                }

                color: isCurrent ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHighest
                textColor: isCurrent ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                border.width: isCurrent ? 1 : 0
                border.color: Colours.palette.m3primary
                Accessible.name: isCurrent ? "Espacio actual " + wsId : "Mover al espacio " + wsId
                text: wsId
                disabled: isCurrent
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.large
        Layout.rightMargin: Tokens.padding.large
        Layout.bottomMargin: Tokens.padding.large

        spacing: root.client?.lastIpcObject?.floating ? Tokens.spacing.medium : Tokens.spacing.small

        WButton {
            color: Colours.palette.m3secondaryContainer
            textColor: Colours.palette.m3onSecondaryContainer
            text: root.client?.lastIpcObject?.floating ? Tr.tr("Tile") : Tr.tr("Float")
            onClicked: root.send(`hl.dsp.window.float({ window = "address:0x${root.address}" })`)
        }

        Loader {
            active: root.client?.lastIpcObject?.floating ?? false
            Layout.fillWidth: active
            Layout.leftMargin: active ? 0 : -parent.spacing
            Layout.rightMargin: active ? 0 : -parent.spacing

            sourceComponent: WButton {
                color: Colours.palette.m3secondaryContainer
                textColor: Colours.palette.m3onSecondaryContainer
                text: root.client?.lastIpcObject?.pinned ? Tr.tr("Unpin") : Tr.tr("Pin")
                onClicked: root.send(`hl.dsp.window.pin({ window = "address:0x${root.address}" })`)
            }
        }

        WButton {
            color: Colours.palette.m3errorContainer
            textColor: Colours.palette.m3onErrorContainer
            text: "Cerrar"
            Accessible.description: "Solicitar a la aplicación que cierre esta ventana"
            onClicked: root.send(`hl.dsp.window.close({ window = "address:0x${root.address}" })`)
        }
    }

    component WButton: StyledRect {
        property color textColor: Colours.palette.m3onSurface
        property alias disabled: stateLayer.disabled
        property alias text: label.text

        signal clicked
        Accessible.role: Accessible.Button
        Accessible.name: label.text
        Accessible.onPressAction: if (enabled && !disabled) clicked()
        activeFocusOnTab: enabled && !disabled
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat && enabled && !disabled) clicked(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat && enabled && !disabled) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat && enabled && !disabled) clicked(); }

        radius: Tokens.rounding.medium

        Layout.fillWidth: true
        implicitHeight: label.implicitHeight + Tokens.padding.medium

        StateLayer {
            id: stateLayer

            color: parent.textColor
            manualHoverOverride: parent.activeFocus
            onClicked: parent.clicked()
        }

        StyledText {
            id: label

            anchors.centerIn: parent

            width: Math.max(0, parent.width - Tokens.padding.small)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            animate: true
            color: parent.textColor
            font: Tokens.font.body.medium
        }
    }
}

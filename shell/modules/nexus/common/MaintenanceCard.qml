pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus
import qs.components
import qs.components.controls
import qs.services

ConnectedRect {
    id: root
    required property string icon
    required property string heading
    required property string description
    required property string actionText
    property bool blocked: false
    signal triggered
    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + 2 * Tokens.padding.largeIncreased
    first: true
    last: true
    color: Colours.palette.m3secondaryContainer
    RowLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Tokens.padding.largeIncreased
        spacing: Tokens.spacing.medium
        MaterialIcon {
            id: spin
            text: root.icon
            color: Colours.palette.m3onSecondaryContainer
            fontStyle: Tokens.font.icon.large
            RotationAnimation on rotation {
                running: spin.visible && root.icon === "sync" && Maintenance.busy && Maintenance.action !== "estado"
                onRunningChanged: if (!running) spin.rotation = 0
                from: 0
                to: 360
                duration: 1800
                loops: Animation.Infinite
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                text: root.heading
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSecondaryContainer
                wrapMode: Text.WordWrap
            }
            StyledText {
                Layout.fillWidth: true
                text: root.description
                font: Tokens.font.body.small
                color: Colours.palette.m3onSecondaryContainer
                wrapMode: Text.WordWrap
            }
        }
        TextButton {
            disabled: root.blocked || Maintenance.busy || !!Maintenance.data.locked
            enabled: !disabled
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: if (enabled && visible) root.triggered()
            activeFocusOnTab: enabled
            border.width: activeFocus ? 2 : 0
            border.color: Colours.palette.m3onPrimaryContainer
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat && enabled) root.triggered(); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat && enabled) root.triggered(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat && enabled) root.triggered(); }
            isRound: true
            type: TextButton.Filled
            text: root.actionText
            horizontalPadding: Tokens.padding.large
            verticalPadding: Tokens.padding.medium
            onClicked: root.triggered()
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Config
import qs.modules.nexus
import qs.components
import qs.components.controls
import qs.services

ConnectedRect {
    id: root
    readonly property var job: Maintenance.job
    readonly property bool waiting: job.status === "question"
    readonly property bool failed: job.status === "error"
    readonly property bool running: job.status === "running"
    property bool expanded: false
    readonly property string document: job.source || job.log || ""
    visible: !!job.status
    Layout.fillWidth: true
    first: true
    last: true
    implicitHeight: body.implicitHeight + 2 * Tokens.padding.large
    color: Colours.tPalette.m3surfaceContainerHigh

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.small
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium
            MaterialIcon {
                id: symbol
                text: root.failed ? "error" : root.running ? "sync" : root.waiting ? "rule" : root.job.status === "done" ? "check_circle" : "info"
                color: root.failed ? Colours.palette.m3error : Colours.palette.m3primary
                fontStyle: Tokens.font.icon.large
                RotationAnimation on rotation {
                    running: root.visible && root.running
                    onRunningChanged: if (!running) symbol.rotation = 0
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
                    text: root.job.name || "Pacman"
                    textFormat: Text.PlainText
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.job.phase || ""
                    textFormat: Text.PlainText
                    color: root.failed ? Colours.palette.m3error : Colours.palette.m3onSurface
                    font: Tokens.font.title.medium
                    wrapMode: Text.Wrap
                }
            }
        }
        StyledText {
            Layout.fillWidth: true
            visible: !!text
            text: root.job.detail || (root.running ? "Puedes cerrar Ajustes y volver aquí para seguir el proceso." : "")
            textFormat: Text.PlainText
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
        }
        StyledRect {
            visible: !!root.document && (Maintenance.updating || root.expanded)
            Layout.fillWidth: true
            Layout.preferredHeight: root.job.source ? 255 : root.running ? 118 : 195
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surface
            QQC.ScrollView {
                id: viewport
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                clip: true
                contentWidth: availableWidth
                QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff
                QQC.TextArea {
                    id: output
                    textFormat: TextEdit.PlainText
                    text: root.document
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    color: Colours.palette.m3onSurface
                    font.family: "monospace"
                    font.pixelSize: 13
                    background: null
                    padding: 0
                    rightPadding: Tokens.padding.medium
                    onTextChanged: {
                        if (root.job.source)
                            cursorPosition = 0;
                        else if (!selectedText && (viewport.contentItem.atYEnd || !root.running))
                            cursorPosition = length;
                    }
                }
            }
        }
        RowLayout {
            visible: root.waiting || (!root.running && !!root.document)
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            Action {
                visible: root.waiting
                type: TextButton.Tonal
                text: root.job.decline || "Cancelar"
                onClicked: Maintenance.respond(false)
            }
            Action {
                type: TextButton.Filled
                text: root.waiting ? root.job.accept || "Continuar" : root.expanded ? "Ocultar registro" : "Ver registro"
                onClicked: if (root.waiting) Maintenance.respond(true); else root.expanded = !root.expanded
            }
        }
    }
    component Action: TextButton {
        disabled: root.waiting && Maintenance.responding
        enabled: !disabled
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: if (enabled && visible) clicked()
        activeFocusOnTab: enabled
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3onPrimaryContainer
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
    }
}

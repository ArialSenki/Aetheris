pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    property date day: new Date()
    property var original: null
    property var confirming: null
    property bool committing
    property bool blocked
    readonly property var events: LocalEvents.events(day)
    readonly property bool dirty: titleField.text !== (original?.title ?? "") || timeField.text !== (original?.time ?? "")
    readonly property bool validTime: LocalEvents.validTime(timeField.text)
    signal closed()

    function week(day: date): int {
        const d = new Date(Date.UTC(day.getFullYear(), day.getMonth(), day.getDate()));
        d.setUTCDate(d.getUTCDate() + 4 - (d.getUTCDay() || 7));
        return Math.ceil(((d - Date.UTC(d.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
    }

    function selectDate(date: date): void {
        if (dirty || committing) {
            blocked = true;
            return;
        }
        day = date;
        edit(null);
        list.positionViewAtBeginning();
    }

    function edit(entry): void {
        original = entry;
        confirming = null;
        blocked = false;
        titleField.text = entry?.title ?? "";
        timeField.text = entry?.time ?? "";
        Qt.callLater(() => {
            if (root.visible && root.enabled) titleField.forceActiveFocus(Qt.MouseFocusReason);
        });
    }

    function commit(): void {
        if (!titleField.text.trim() || !validTime || !dirty || !LocalEvents.available)
            return;
        committing = true;
        if (!LocalEvents.save(day, original, {title:titleField.text, time:timeField.text}))
            committing = false;
    }

    function cancel(): void {
        if (dirty || original || confirming)
            edit(null);
        else
            closed();
    }

    Connections {
        target: LocalEvents
        function onSavingChanged(): void {
            if (!root.committing || LocalEvents.saving) return;
            root.committing = false;
            if (!LocalEvents.issue) root.edit(null);
        }
    }

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.large
    implicitHeight: layout.implicitHeight + 2 * Tokens.padding.medium
    Keys.onEscapePressed: cancel()

    component Action: IconButton {
        required property string description
        type: IconButton.Text
        isRound: true
        Accessible.name: description
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (!disabled) clicked()
        activeFocusOnTab: !disabled
        stateLayer.manualHoverOverride: activeFocus
        QQC.ToolTip.visible: hovered
        QQC.ToolTip.text: description
        QQC.ToolTip.delay: 300
        Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            spacing: Tokens.spacing.medium
            MaterialIcon {
                text: "calendar_today"
                fontStyle: Tokens.font.icon.medium
                color: Colours.palette.m3primary
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Tr.locale.toString(root.day, "dddd, d MMMM yyyy") + "  ·  Semana " + root.week(root.day)
                font: Tokens.font.title.medium
            }
            StyledText {
                text: "Agenda local · sin avisos"
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
            Action {
                icon: root.dirty || root.original || root.confirming ? "undo" : "close"
                description: root.dirty || root.original || root.confirming ? "Cancelar edición" : "Cerrar agenda"
                disabled: LocalEvents.saving
                onClicked: root.cancel()
            }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(count, 3) * 44
            visible: count > 0
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            model: root.events
            QQC.ScrollBar.vertical: StyledScrollBar { flickable: list }
            delegate: RowLayout {
                id: row
                required property var modelData
                readonly property bool confirming: root.confirming === modelData
                width: list.width - Tokens.padding.medium
                height: 44
                spacing: Tokens.spacing.small
                StyledText {
                    Layout.leftMargin: Tokens.padding.small
                    Layout.preferredWidth: 96
                    text: row.modelData.time || "Todo el día"
                    color: Colours.palette.m3primary
                    font: Tokens.font.label.large
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: row.confirming ? "¿Eliminar «" + row.modelData.title + "»?" : row.modelData.title
                    font: Tokens.font.body.medium
                    HoverHandler { id: hover }
                    QQC.ToolTip.visible: hover.hovered && truncated
                    QQC.ToolTip.text: text
                }
                Action {
                    icon: row.confirming ? "close" : "edit"
                    description: row.confirming ? "Cancelar eliminación" : "Editar evento"
                    disabled: root.dirty || !LocalEvents.available
                    onClicked: row.confirming ? root.confirming = null : root.edit(row.modelData)
                }
                Action {
                    icon: row.confirming ? "check" : "delete"
                    description: row.confirming ? "Confirmar eliminación" : "Eliminar evento"
                    disabled: root.dirty || !LocalEvents.available
                    onClicked: {
                        if (row.confirming)
                            LocalEvents.save(root.day, row.modelData, null);
                        else {
                            root.edit(null);
                            root.confirming = row.modelData;
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            StyledTextField {
                id: titleField
                objectName: "agendaTitle"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                enabled: LocalEvents.available
                maximumLength: 120
                leadingIcon: "event"
                placeholderText: root.original ? "Editar evento" : "Nuevo evento"
                Accessible.name: placeholderText
                verticalPadding: Tokens.padding.medium
                onTextEdited: root.confirming = null
                onAccepted: root.commit()
            }
            StyledTextField {
                id: timeField
                objectName: "agendaTime"
                Layout.preferredWidth: 206
                enabled: LocalEvents.available
                placeholderText: "Hora opcional · 14:30"
                Accessible.name: placeholderText
                verticalPadding: Tokens.padding.medium
                maximumLength: 5
                isError: !root.validTime
                onTextEdited: root.confirming = null
                onAccepted: root.commit()
            }
            IconTextButton {
                objectName: "saveEvent"
                type: IconTextButton.Tonal
                text: root.original ? "Guardar" : "Añadir"
                icon: root.original ? "check" : "add"
                isRound: true
                disabled: !LocalEvents.available || !titleField.text.trim() || !root.validTime || !root.dirty
                Accessible.name: text
                Accessible.role: Accessible.Button
                Accessible.onPressAction: if (!disabled) root.commit()
                activeFocusOnTab: !disabled
                stateLayer.manualHoverOverride: activeFocus
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.commit(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.commit(); }
                onClicked: root.commit()
            }
        }
        StyledText {
            Layout.fillWidth: true
            color: Colours.palette.m3error
            visible: !!text
            text: LocalEvents.issue || (root.blocked && root.dirty ? "Guarda o cancela la edición antes de cambiar de día." :
                !root.validTime ? "Usa el formato de 24 horas, por ejemplo 14:30." : "")
        }
    }
}

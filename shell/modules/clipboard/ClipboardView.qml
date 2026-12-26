pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root
    required property bool removing
    property bool revealed
    property bool entered
    property var items: []
    property string problem
    property string confirmKey
    property string request
    readonly property string query: search.text.toLocaleLowerCase().trim()
    readonly property var matches: query ? items.filter(v => v.text.toLocaleLowerCase().includes(query)) : items
    signal dismissed()

    function send(action, key) {
        if (worker.running) return;
        problem = "";
        confirmKey = "";
        request = JSON.stringify({action:action, key:key ?? ""}) + "\n";
        worker.stdinEnabled = true;
        worker.running = true;
    }
    function choose(row) {
        if (!row || worker.running) return;
        if (removing && confirmKey !== row.key) { confirmKey = row.key; return; }
        send(removing ? "delete" : "copy", row.key);
    }
    function reveal() {
        revealed = true;
        search.forceActiveFocus();
        send("list");
    }
    function navigate(event) {
        if (event.key === Qt.Key_Escape) {
            if (confirmKey) confirmKey = "";
            else dismissed();
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            if (event.key === Qt.Key_Up) list.decrementCurrentIndex();
            else list.incrementCurrentIndex();
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat) {
            if (!revealed) reveal();
            else choose(matches[list.currentIndex]);
        } else return;
        event.accepted = true;
    }
    Process {
        id: worker
        command: ["/usr/bin/python", "-I", "-S", Quickshell.shellDir + "/modules/clipboard/history.py"]
        onStarted: { write(root.request); stdinEnabled = false; }
        stdout: StdioCollector {
            onStreamFinished: {
                let reply;
                try { reply = JSON.parse(text); } catch (_) { reply = {}; }
                if (reply.locked || reply.copied) { root.dismissed(); return; }
                if (!Array.isArray(reply.items)) {
                    root.problem = reply.error || "No se pudo leer el historial.";
                    root.items = [];
                    return;
                }
                root.items = reply.items;
                list.currentIndex = root.matches.length ? 0 : -1;
                search.forceActiveFocus();
            }
        }
    }

    focus: true
    Component.onCompleted: { forceActiveFocus(); entered = true; }
    Keys.onPressed: event => navigate(event)
    onQueryChanged: { confirmKey = ""; list.currentIndex = matches.length ? 0 : -1; }
    MouseArea { anchors.fill: parent; onClicked: root.dismissed() }
    StyledRect {
        id: card
        anchors.centerIn: parent
        width: Math.min(646, parent.width - 30)
        height: Math.min(parent.height - 30, root.revealed ? 530 : 236)
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surfaceContainer
        border.color: Qt.alpha(Colours.palette.m3primary, 0.28)
        opacity: root.entered ? 1 : 0
        scale: root.entered ? 1 : 1 - Motion.distance(0.035)
        Behavior on scale { NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Motion.ms(120) } }
        Behavior on height { NumberAnimation { duration: Motion.ms(190); easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLarge
            spacing: Tokens.spacing.medium
            RowLayout {
                Layout.fillWidth: true
                MaterialIcon {
                    text: root.removing ? "delete" : "content_paste"
                    color: root.removing ? Colours.palette.m3error : Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.large
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.removing ? "Eliminar del historial" : "Portapapeles"
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }
                IconButton {
                    icon: "close"
                    type: IconButton.Text
                    Accessible.name: "Cerrar"
                    activeFocusOnTab: true
                    Keys.onReturnPressed: root.dismissed()
                    onClicked: root.dismissed()
                }
            }
            StyledText {
                Layout.fillWidth: true
                Layout.fillHeight: !root.revealed
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
                visible: !root.revealed
                text: "El historial puede contener datos privados. Las vistas previas se ocultan al cerrar este panel."
                color: Colours.palette.m3onSurfaceVariant
            }
            IconTextButton {
                visible: !root.revealed
                Layout.alignment: Qt.AlignRight
                text: "Mostrar historial"
                icon: "visibility"
                Accessible.name: text
                activeFocusOnTab: true
                onClicked: root.reveal()
            }
            StyledTextField {
                id: search
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: root.revealed
                leadingIcon: "search"
                placeholderText: "Buscar en el historial"
                Keys.onPressed: event => root.navigate(event)
            }
            ListView {
                id: list
                visible: root.revealed
                Layout.fillHeight: true
                Layout.fillWidth: true
                clip: true
                spacing: Tokens.spacing.extraSmall
                model: root.matches
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: root.confirmKey = ""
                delegate: StyledRect {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property bool armed: root.confirmKey === modelData.key
                    width: list.width
                    height: Math.max(50, caption.implicitHeight + 20)
                    radius: Tokens.rounding.medium
                    color: armed ? Colours.palette.m3errorContainer :
                        ListView.isCurrentItem ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.padding.medium
                        anchors.rightMargin: Tokens.padding.medium
                        MaterialIcon {
                            text: entry.modelData.binary ? "attachment" : "subject"
                            color: caption.color
                        }
                        StyledText {
                            id: caption
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            text: entry.armed ? "Confirmar eliminación · " + entry.modelData.text : entry.modelData.text
                            color: entry.armed ? Colours.palette.m3onErrorContainer :
                                entry.ListView.isCurrentItem ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        }
                        MaterialIcon {
                            text: root.removing ? "delete" : "content_copy"
                            color: caption.color
                        }
                    }
                    StateLayer {
                        disabled: worker.running
                        onClicked: { list.currentIndex = entry.index; root.choose(entry.modelData); }
                    }
                }
                StyledText {
                    width: parent.width
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: !list.count
                    text: worker.running ? "Cargando…" : root.problem || (root.query ? "Sin coincidencias" : "El historial está vacío")
                }
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.revealed
                elide: Text.ElideRight
                text: root.matches.length + " entradas   ·   ↑ ↓   Seleccionar   ·   Intro   " + (root.removing ? "Eliminar" : "Copiar") + "   ·   Esc   Salir"
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
            }
        }
    }
}

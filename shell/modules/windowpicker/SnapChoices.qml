pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property var rows
    property var positions: [0]
    // Relative coordinates on the destination monitor, independent of DPI.
    property rect slot: Qt.rect(0.5, 0, 0.5, 1)
    property int position: 0
    property int selected: 0
    property string selectedKey: ""
    property bool entered: false
    readonly property int rowHeight: Math.max(48, Math.ceil(titleMetrics.height + detailMetrics.height + 8))
    readonly property bool compact: width < 330 || height < 300
    readonly property bool split: positions.length > 1
    readonly property int gap: 4
    readonly property int padding: compact ? 8 : 12
    readonly property int maxRows: Math.max(1, Math.min(5,
        Math.floor((height - 16 - card.topSpace - padding + gap) / (rowHeight + gap))))
    readonly property bool half: (slot.height > .75 && Math.abs(slot.width - .5) <= .075) ||
                                 (slot.width > .75 && Math.abs(slot.height - .5) <= .075)
    readonly property var labels: [half ? "Mitad" : "Todo el hueco", "Arriba", "Abajo", "Izquierda", "Derecha"]
    signal held(bool pressed)
    signal chosen(int index, int position)
    signal cancelled()

    FontMetrics { id: titleMetrics; font: Tokens.font.label.large }
    FontMetrics { id: detailMetrics; font: Tokens.font.body.small }

    focus: true
    Component.onCompleted: {
        forceActiveFocus();
        entered = true;
        select(0);
    }
    onPositionsChanged: position = 0
    onRowsChanged: {
        // Keep the keyboard choice attached to its window when clients close.
        const match = rows.findIndex(row => row.address + ":" + row.pid === selectedKey);
        select(match >= 0 ? match : selected);
    }
    function select(index: int): void {
        selected = Math.max(0, Math.min(index, rows.length - 1));
        const row = rows[selected];
        selectedKey = row ? row.address + ":" + row.pid : "";
    }
    function navigate(event: var): void {
        if (!rows.length) return;
        let next = selected;
        const count = positions.length;
        switch (event.key) {
        case Qt.Key_Escape:
            cancelled();
            break;
        case Qt.Key_Enter:
        case Qt.Key_Return:
        case Qt.Key_Space:
            if (!event.isAutoRepeat) chosen(selected, position);
            break;
        case Qt.Key_Left:
        case Qt.Key_Right:
            if (split)
                position = positions[(positions.indexOf(position) + (event.key === Qt.Key_Left ? -1 : 1) + count) % count];
            else next += event.key === Qt.Key_Left ? -1 : 1;
            break;
        case Qt.Key_1:
        case Qt.Key_2:
        case Qt.Key_3:
            if (event.key - Qt.Key_1 >= count) return;
            position = positions[event.key - Qt.Key_1];
            break;
        case Qt.Key_Tab: next += event.modifiers & Qt.ShiftModifier ? -1 : 1; break;
        case Qt.Key_Backtab:
        case Qt.Key_Up: --next; break;
        case Qt.Key_Down: ++next; break;
        case Qt.Key_Home: next = 0; break;
        case Qt.Key_End: next = rows.length - 1; break;
        case Qt.Key_PageUp: next = Math.max(0, next - maxRows); break;
        case Qt.Key_PageDown: next = Math.min(rows.length - 1, next + maxRows); break;
        default: return;
        }
        event.accepted = true;
        if (next !== selected) {
            select((next + rows.length) % rows.length);
            list.positionViewAtIndex(selected, ListView.Contain);
        }
    }
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => navigate(event)

    // The host layer covers only the offered space. Everything outside the
    // card remains transparent, without painting other clients or monitors.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.cancelled()
    }

    Rectangle {
        id: card

        readonly property int topSpace: root.padding + 32 + 8 + (root.split ? selector.height + 8 : 0)
        anchors.centerIn: parent
        width: Math.min(390, Math.max(1, parent.width - 16))
        height: topSpace + list.height + root.padding
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surfaceContainerHigh
        border.color: Colours.palette.m3outlineVariant
        border.width: 1
        opacity: root.entered ? 1 : 0
        scale: root.entered ? 1 : 1 - Motion.distance(0.035)
        Behavior on opacity { enabled: Motion.transition !== "none"; NumberAnimation { duration: Motion.ms(110) } }
        Behavior on scale { enabled: !Motion.reduced; NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic } }
        Accessible.role: Accessible.Dialog
        Accessible.name: "Ajustar ventana"
        Accessible.description: root.split ? "Flechas laterales para la posición, arriba y abajo para la ventana, Intro para colocar" : "Elige la ventana que ocupará el espacio libre"

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => { if (event.button === Qt.RightButton) root.cancelled(); }
        }

        RowLayout {
            x: root.padding + 6
            y: root.padding
            width: parent.width - x - root.padding
            height: 32
            spacing: 8

            MaterialIcon {
                text: "space_dashboard"
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.medium
            }
            StyledText {
                Layout.fillWidth: true
                text: "Ajustar ventana"
                font: Tokens.font.title.medium
                elide: Text.ElideRight
            }
            StyledText {
                visible: root.rows.length > root.maxRows && !root.compact
                text: (root.selected + 1) + " de " + root.rows.length
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
            }
            IconButton {
                icon: "close"
                isRound: true
                type: IconButton.Text
                Accessible.role: Accessible.Button
                Accessible.name: "Cancelar selección"
                Accessible.onPressAction: root.cancelled()
                onClicked: root.cancelled()
            }
        }

        Row {
            id: selector
            x: root.padding
            y: root.padding + 40
            width: parent.width - x * 2
            height: root.compact ? 48 : 56
            spacing: root.gap
            visible: root.split
            Accessible.role: Accessible.Grouping
            Accessible.name: "Posición en el espacio libre"
            Repeater {
                model: root.split ? root.positions : []
                delegate: Rectangle {
                    id: option

                    required property int modelData
                    readonly property bool chosen: root.position === modelData
                    readonly property string label: root.labels[modelData]
                    width: (selector.width - selector.spacing * (root.positions.length - 1)) / root.positions.length
                    height: selector.height
                    radius: Tokens.rounding.large
                    color: chosen ? Colours.palette.m3primaryContainer : hover.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainer
                    border.width: chosen ? 1 : 0
                    border.color: Colours.palette.m3primary
                    Behavior on color { enabled: Motion.transition !== "none"; ColorAnimation { duration: Motion.ms(95) } }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData === 0 ? "Todo el espacio libre" : ["", "Parte superior", "Parte inferior", "Parte izquierda", "Parte derecha"][modelData]
                    Accessible.checkable: true
                    Accessible.checked: chosen
                    Accessible.onPressAction: root.position = modelData

                    Column {
                        anchors.centerIn: parent
                        spacing: root.compact ? 1 : 3
                        Rectangle {
                            id: diagram

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.compact ? 28 : 32
                            height: root.compact ? 17 : 20
                            radius: 4
                            color: Qt.alpha(Colours.palette.m3onSurfaceVariant, .13)
                            border.color: Qt.alpha(Colours.palette.m3onSurfaceVariant, .50)
                            Rectangle {
                                // Draw the offered region inside a miniature monitor.
                                // Only the chosen subdivision is filled.
                                readonly property bool vertical: option.modelData === 1 || option.modelData === 2
                                readonly property bool horizontal: option.modelData === 3 || option.modelData === 4
                                readonly property real dx: root.slot.x + (option.modelData === 4 ? root.slot.width / 2 : 0)
                                readonly property real dy: root.slot.y + (option.modelData === 2 ? root.slot.height / 2 : 0)
                                x: 2 + Math.round((diagram.width - 4) * dx)
                                y: 2 + Math.round((diagram.height - 4) * dy)
                                width: Math.max(2, Math.round((diagram.width - 4) * root.slot.width / (horizontal ? 2 : 1)))
                                height: Math.max(2, Math.round((diagram.height - 4) * root.slot.height / (vertical ? 2 : 1)))
                                radius: 2
                                color: option.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                            }
                        }
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: option.width - 4
                            text: !option.modelData && !root.half && option.width < 102 ? "Todo" : option.label
                            horizontalAlignment: Text.AlignHCenter
                            font: Tokens.font.label.medium
                            elide: Text.ElideRight
                            color: option.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                        }
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressedChanged: root.held(pressed)
                        onClicked: root.position = option.modelData
                    }
                }
            }
        }

        ListView {
            id: list

            x: root.padding
            y: card.topSpace
            width: parent.width - x * 2
            height: Math.max(0, Math.min(root.rows.length, root.maxRows) * (root.rowHeight + root.gap) - root.gap)
            spacing: root.gap
            clip: true
            model: root.rows
            currentIndex: root.selected
            keyNavigationEnabled: false
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            Accessible.role: Accessible.List
            Accessible.name: "Ventanas disponibles"
            QQC.ScrollBar.vertical: StyledScrollBar {
                flickable: list
                visible: list.count > root.maxRows
                onPressedChanged: root.held(pressed)
            }
            delegate: Rectangle {
                id: entry

                required property int index
                required property var modelData
                readonly property bool selected: root.selected === index
                readonly property var app: modelData.app ? DesktopEntries.heuristicLookup(modelData.app) : null
                readonly property string appId: modelData.app.toLowerCase()
                readonly property bool files: appId === "thunar" || appId === "org.xfce.thunar"
                readonly property string folder: files ? modelData.title.replace(/\s+[-–—]\s+(?:Thunar|(?:Gestor|Administrador) de archivos(?: Thunar)?|File Manager)$/i, "").trim() : ""
                readonly property string name: folder || ({"steam":"Steam", "firefox":"Firefox", "brave-origin":"Brave Origin",
                    "chatgpt":"ChatGPT", "foot":"Terminal"})[appId] || app?.name || modelData.app
                readonly property string detail: [modelData.minimized ? "Minimizada" : "", modelData.screen,
                    files ? "Thunar" : modelData.title.toLowerCase() === name.toLowerCase() ? "" : modelData.title,
                    modelData.ordinal ? "Ventana " + modelData.ordinal : ""].filter(Boolean).join(" · ")
                readonly property string fallback: files ? "folder" : ({"steam":"sports_esports", "firefox":"public",
                    "foot":"terminal", "chatgpt":"forum", "brave-origin":"public"})[appId] || Icons.getAppCategoryIcon(modelData.app, "web_asset")
                readonly property string iconName: app?.icon || (/^[a-z0-9._-]+$/.test(appId) ? appId : "")
                readonly property string themedIcon: app?.icon ? Icons.entryIcon(app) : iconName ? Quickshell.iconPath(iconName, true) : ""
                // Qt may expose only hicolor on a minimal Wayland session. Try
                // the installed Papirus assets for known apps, without scanning
                // directories or treating a client-supplied path as a filename.
                FileView {
                    id: papirus
                    path: {
                        if (entry.themedIcon) return "";
                        const key = entry.files ? "org.xfce.thunar" : entry.appId === "brave-origin" ? "brave-browser" : entry.appId;
                        return ["org.xfce.thunar", "steam", "brave-browser", "firefox", "foot", "chromium", "code"].includes(key)
                            ? "/usr/share/icons/Papirus/32x32/apps/" + key + ".svg" : "";
                    }
                    watchChanges: false
                    printErrors: false
                }
                width: list.width - (list.count > root.maxRows ? 8 : 0)
                height: root.rowHeight
                radius: Tokens.rounding.large
                color: interaction.pressed ? Colours.palette.m3primaryContainer : selected ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainer
                Behavior on color { enabled: Motion.transition !== "none"; ColorAnimation { duration: Motion.ms(85) } }
                Accessible.role: Accessible.Button
                Accessible.name: [name, detail].filter(Boolean).join(" · ")
                Accessible.selected: selected
                Accessible.description: "Colocar en " + (root.position ? root.labels[root.position].toLowerCase() : "todo el espacio libre")
                Accessible.onPressAction: root.chosen(index, root.position)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Item {
                        Layout.preferredWidth: 29
                        Layout.preferredHeight: 29
                        IconImage {
                            id: logo
                            anchors.fill: parent
                            asynchronous: true
                            source: entry.themedIcon || (papirus.loaded ? "file://" + papirus.path : "")
                        }
                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: logo.status !== Image.Ready
                            text: entry.fallback
                            color: entry.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.medium
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            text: entry.name
                            font: Tokens.font.label.large
                            elide: Text.ElideRight
                            color: entry.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                        }
                        StyledText {
                            Layout.fillWidth: true
                            visible: !!entry.detail
                            text: entry.detail
                            font: Tokens.font.body.small
                            elide: Text.ElideMiddle
                            color: entry.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                        }
                    }
                    MaterialIcon {
                        visible: entry.selected
                        text: "keyboard_return"
                        color: Colours.palette.m3onSecondaryContainer
                        fontStyle: Tokens.font.icon.medium
                    }
                }
                MouseArea {
                    id: interaction
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressedChanged: root.held(pressed)
                    onPositionChanged: if (containsMouse && !pressed && !list.moving) root.select(entry.index)
                    onClicked: event => {
                        if (event.button === Qt.RightButton) root.cancelled();
                        else root.chosen(entry.index, root.position);
                    }
                }
            }
        }
    }
}

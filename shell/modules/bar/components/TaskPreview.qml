pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services

// The preview is a list of live titles, never a stream of window contents.
// The source item can disappear at any point in the closing animation.
ColumnLayout {
    id: root

    required property Item task
    readonly property var windows: task?.windows ?? []
    readonly property int panelWidth: Math.min(324, Math.max(188, (task?.screenWidth ?? 600) - 112))
    readonly property bool canLaunch: !!task?.entry

    objectName: "taskPreview"
    spacing: Tokens.spacing.small

    RowLayout {
        Layout.preferredWidth: root.panelWidth
        spacing: Tokens.spacing.small

        Item {
            implicitWidth: 32
            implicitHeight: width
            MaterialIcon {
                anchors.centerIn: parent
                visible: appIcon.status !== Image.Ready
                text: "apps"
                color: Colours.palette.m3primary
            }
            IconImage {
                id: appIcon
                anchors.fill: parent
                asynchronous: true
                source: root.task?.iconUrl ?? ""
            }
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                font: Tokens.font.title.small
                text: root.task?.label ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                text: root.windows.length === 0 ? "Anclada" : root.windows.length === 1 ? "Una ventana" : root.windows.length + " ventanas"
                elide: Text.ElideRight
            }
        }
        Action {
            visible: root.canLaunch
            icon: root.task?.pinned ? "keep_off" : "keep"
            label: root.task?.pinned ? "Desanclar de la barra" : "Anclar a la barra"
            primary: !!root.task?.pinned
            available: !!root.task?.canPin
            onTriggered: root.task?.togglePin()
        }
        Action {
            icon: "close"
            label: "Cerrar vista previa"
            onTriggered: root.task?.dismiss()
        }
    }

    ListView {
        id: list
        readonly property int rowHeight: Math.max(50, Math.ceil(Tokens.font.body.medium.pixelSize * 2.8) + 10)
        visible: count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Math.max(60, (root.task?.screenHeight ?? 800) - 212),
            Math.min(5, count) * (rowHeight + spacing) - spacing)
        spacing: Tokens.spacing.extraSmall
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: -1
        model: ScriptModel { values: root.windows.map(row => row.identity) }
        QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }

        delegate: StyledRect {
            id: rowItem

            required property string modelData
            required property int index
            readonly property var window: root.windows[index]
            readonly property bool focused: !!window?.focused
            readonly property bool minimized: !!window?.minimized

            function select(): void {
                if (window?.identity === modelData)
                    root.task?.activate(window, false);
            }

            objectName: "taskPreviewWindow"
            width: list.width - (list.contentHeight > list.height ? 8 : 0)
            height: list.rowHeight
            radius: Tokens.rounding.medium
            color: focused ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
            Accessible.role: Accessible.Button
            Accessible.name: title.text + " · " + detail.text
            Accessible.onPressAction: select()

            StateLayer {
                onClicked: rowItem.select()
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.medium
                anchors.rightMargin: Tokens.padding.medium
                spacing: Tokens.spacing.small
                MaterialIcon {
                    text: rowItem.minimized ? "tab_unselected" : rowItem.focused ? "check_circle" : "web_asset"
                    fontStyle: Tokens.font.icon.small
                    color: rowItem.focused ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        id: title
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        font: Tokens.font.body.medium
                        text: rowItem.window?.title || root.task?.label || "Ventana"
                        elide: Text.ElideRight
                        color: rowItem.focused ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                    }
                    StyledText {
                        id: detail
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        font: Tokens.font.body.small
                        text: (rowItem.minimized ? "Minimizada · " : rowItem.focused ? "Activa · " : "") + (rowItem.window?.workspace ?? "")
                        elide: Text.ElideRight
                        color: rowItem.focused ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }
    }

    RowLayout {
        visible: root.canLaunch
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall
        Action {
            Layout.fillWidth: true
            caption: true
            primary: true
            icon: "open_in_new"
            label: "Abrir aplicación"
            onTriggered: root.task?.launch()
        }
        Action {
            visible: !!root.task?.pinned
            icon: "arrow_upward"
            label: "Subir en la barra"
            available: !!root.task?.canMoveUp
            onTriggered: root.task?.movePin(-1)
        }
        Action {
            visible: !!root.task?.pinned
            icon: "arrow_downward"
            label: "Bajar en la barra"
            available: !!root.task?.canMoveDown
            onTriggered: root.task?.movePin(1)
        }
    }
    StyledText {
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.task?.issue ?? ""
        wrapMode: Text.Wrap
        color: Colours.palette.m3error
        font: Tokens.font.body.small
    }

    component Action: StyledRect {
        id: action
        required property string icon
        required property string label
        property bool available: true
        property bool primary: false
        property bool caption: false
        signal triggered()

        implicitWidth: caption ? line.implicitWidth + Tokens.padding.large : implicitHeight
        implicitHeight: 34
        color: primary ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer
        radius: height / 2
        enabled: available
        opacity: available ? 1 : .42
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled && visible) triggered()
        QQC.ToolTip.text: label
        QQC.ToolTip.visible: !caption && hit.containsMouse && enabled
        QQC.ToolTip.delay: 450

        StateLayer {
            id: hit
            onClicked: action.triggered()
        }
        Row {
            id: line
            anchors.centerIn: parent
            spacing: Tokens.spacing.small
            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: action.icon
                fontStyle: Tokens.font.icon.small
                color: action.primary ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: action.caption
                text: action.label
                font: Tokens.font.label.medium
                color: action.primary ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }
        }
    }
}

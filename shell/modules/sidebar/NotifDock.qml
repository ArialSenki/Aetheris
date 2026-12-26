pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import Caelestia.State
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
import qs.services
import qs.modules.nexus
import qs.utils

Item {
    id: root

    required property Props props
    required property ScreenState screenState
    property string filterApp: ""
    readonly property var sources: [...new Set(Notifs.notClosed.map(n => n.appName).filter(name => !!name))].sort((a,b) => a.localeCompare(b))
    readonly property var shown: filterApp ? Notifs.notClosed.filter(n => n.appName === filterApp) : Notifs.notClosed
    readonly property int notifCount: shown.length
    onSourcesChanged: if (filterApp && !sources.includes(filterApp)) filterApp = ""
    onFilterAppChanged: {
        confirmClear.cancel();
        view.cancelFlick();
        view.contentY = 0;
    }

    anchors.fill: parent
    anchors.margins: Tokens.padding.medium

    Component.onCompleted: Notifs.popups.slice().forEach(n => n.popup = false)
    onEnabledChanged: if (!enabled) confirmClear.cancel()
    Connections {
        target: root.screenState
        function onSidebarChanged(): void {
            confirmClear.cancel();
            if (root.screenState?.sidebar)
                Notifs.popups.slice().forEach(n => n.popup = false);
        }
    }

    component DockIcon: IconButton {
        id: action
        required property string title
        type: IconButton.Text
        padding: Tokens.padding.small
        isRound: true
        Accessible.name: action.title
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (enabled) clicked()
        activeFocusOnTab: enabled
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
        QQC.ToolTip.visible: hovered && !!root.screenState?.sidebar
        QQC.ToolTip.delay: 350
        QQC.ToolTip.text: action.title
    }

    component DockButton: IconTextButton {
        activeFocusOnTab: enabled
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (enabled) clicked()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat && enabled) clicked(); }
    }

    RowLayout {
        id: title

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.extraSmall
        spacing: Tokens.spacing.small

        StyledRect {
            implicitWidth: Math.max(implicitHeight, count.implicitWidth + Tokens.padding.medium * 2)
            implicitHeight: Math.max(36, count.implicitHeight + Tokens.padding.medium)
            radius: Tokens.rounding.large
            color: root.notifCount ? Colours.palette.m3primaryContainer : Colours.palette.m3secondaryContainer
            Behavior on implicitWidth { Anim { type: Anim.FastSpatial } }

            StyledText {
                id: count

                anchors.centerIn: parent
                visible: root.notifCount > 0
                text: root.notifCount > 99 ? "99+" : root.notifCount
                color: Colours.palette.m3onPrimaryContainer
                font: Tokens.font.title.medium
            }
            MaterialIcon {
                visible: !root.notifCount
                anchors.centerIn: parent
                text: "notifications_none"
                color: Colours.palette.m3onSecondaryContainer
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Notifications")
            font: Tokens.font.title.large
            elide: Text.ElideRight
        }

        DockIcon {
            objectName: "notificationsSettings"
            title: "Ajustes de notificaciones"
            icon: "settings"
            onClicked: {
                if (!root.screenState?.sidebar || !enabled) return;
                const screen = root.screenState.modelData;
                root.screenState.sidebar = false;
                WindowFactory.create(null, {initialPage: 9, initialSubPage: 1, screen});
            }
        }
        DockIcon {
            objectName: "notificationsClose"
            title: "Cerrar el panel"
            icon: "close"
            onClicked: if (root.screenState) root.screenState.sidebar = false
        }
    }

    StyledRect {
        id: quiet
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: title.bottom
        anchors.topMargin: Tokens.spacing.small
        implicitHeight: Math.max(dnd.implicitHeight, quietLabel.implicitHeight) + Tokens.padding.medium * 2
        color: dnd.checked ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large
        StateLayer {
            onClicked: PersistentState.doNotDisturb = !PersistentState.doNotDisturb
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.large
            anchors.rightMargin: Tokens.padding.large
            spacing: Tokens.spacing.medium
            MaterialIcon {
                text: dnd.checked ? "do_not_disturb_on" : "notifications_active"
                color: quietLabel.color
                fontStyle: Tokens.font.icon.medium
            }
            StyledText {
                id: quietLabel
                Layout.fillWidth: true
                text: "No molestar"
                color: dnd.checked ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }
            StyledSwitch {
                id: dnd
                checked: PersistentState.doNotDisturb
                Accessible.name: quietLabel.text
                Accessible.description: "Guardar en el historial sin mostrar avisos en pantalla"
                onToggled: PersistentState.doNotDisturb = checked
            }
        }
    }

    component DockHint: Item {
        property alias text: hint.text
        property alias color: hint.color
        height: hint.implicitHeight * opacity
        clip: true
        Behavior on opacity { Anim { type: Anim.DefaultEffects } }
        StyledText {
            id: hint
            width: parent.width
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            font: Tokens.font.label.medium
        }
    }

    DockHint {
        id: mutedMessage

        anchors.top: quiet.bottom
        anchors.left: title.left
        anchors.right: title.right
        anchors.topMargin: opacity * Tokens.spacing.small
        opacity: PersistentState.doNotDisturb ? 1 : 0
        text: "Los avisos se guardan aquí sin mostrarse en pantalla."
        color: Colours.palette.m3primary
    }

    ListView {
        id: filterRow
        objectName: "notificationFilters"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: mutedMessage.bottom
        anchors.topMargin: visible ? Tokens.spacing.small : 0
        height: visible ? Math.max(Tokens.font.label.large.pixelSize + 18, 38) : 0
        visible: root.sources.length > 1 || !!root.filterApp
        clip: true
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        spacing: Tokens.spacing.small
        model: ScriptModel { values: ["", ...root.sources] }
        currentIndex: root.sources.indexOf(root.filterApp) + 1
        function step(direction: int): void {
            contentX = Math.max(originX, Math.min(originX + contentWidth - width, contentX + direction * width * 0.6));
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse
            onWheel: event => { if (event.angleDelta.y) filterRow.step(event.angleDelta.y < 0 ? 1 : -1); }
        }
        delegate: StyledRect {
            id: chip
            required property string modelData
            required property int index
            readonly property bool chosen: root.filterApp === modelData
            height: filterRow.height
            width: Math.min(filterRow.width * 0.72, caption.implicitWidth + Tokens.padding.large * 2)
            radius: height / 2
            color: chosen ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainerHigh
            border.width: activeFocus ? 2 : 0
            border.color: Colours.palette.m3primary
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: caption.text
            Accessible.checked: chosen
            Accessible.onPressAction: root.filterApp = modelData
            Keys.onReturnPressed: root.filterApp = modelData
            Keys.onSpacePressed: root.filterApp = modelData
            onActiveFocusChanged: if (activeFocus) filterRow.positionViewAtIndex(index,ListView.Contain)
            StateLayer { radius: chip.radius; onClicked: root.filterApp = chip.modelData }
            StyledText {
                id: caption
                anchors.centerIn: parent
                width: parent.width - Tokens.padding.large * 2
                horizontalAlignment: Text.AlignHCenter
                font: Tokens.font.label.large
                text: chip.modelData || "Todas"
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: chip.chosen ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            }
        }
    }

    ClipRect {
        id: clipRect

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: filterRow.bottom
        anchors.bottom: clearHint.top
        anchors.bottomMargin: Tokens.spacing.small
        anchors.topMargin: Tokens.spacing.medium

        radius: Tokens.rounding.medium
        color: "transparent"

        Loader {
            asynchronous: true
            anchors.centerIn: parent
            active: opacity > 0
            opacity: root.notifCount > 0 ? 0 : 1

            sourceComponent: ColumnLayout {
                spacing: Tokens.spacing.extraLarge

                Image {
                    id: illustration
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: clipRect.width * 0.62
                    Layout.preferredHeight: Math.min(clipRect.height * 0.45, clipRect.width * 0.62)
                    visible: status === Image.Ready
                    asynchronous: true
                    source: Paths.absolutePath(Config.paths.noNotifsPic)
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: clipRect.width * 0.8 * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1)

                    layer.enabled: true
                    layer.effect: Colouriser {
                        colorizationColor: Colours.palette.m3outlineVariant
                        brightness: 1
                    }
                }

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    visible: illustration.status !== Image.Ready
                    text: "notifications_none"
                    fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).build()
                    color: Colours.palette.m3primary
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Todo al día"
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.headline.builders.small.width(90).build()
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        StyledFlickable {
            id: view

            anchors.fill: parent

            flickableDirection: Flickable.VerticalFlick
            contentWidth: width
            contentHeight: notifList.implicitHeight

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: view
            }

            NotifDockList {
                id: notifList
                filterApp: root.filterApp

                props: root.props
                screenState: root.screenState
                container: view
            }
        }
    }

    DockHint {
        id: clearHint

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footer.top
        anchors.bottomMargin: Tokens.spacing.small * opacity
        opacity: confirmClear.running ? 1 : 0
        text: "Se conservarán los avisos que lleguen a partir de ahora."
        color: Colours.palette.m3onSurfaceVariant
    }

    Timer {
        id: confirmClear

        property var offered: []
        interval: 4500
        onTriggered: offered = []

        function cancel(): void {
            stop();
            offered = [];
        }

        function request(): void {
            if (!root.enabled || !root.screenState?.sidebar || Notifs.clearing)
                return;
            if (running) {
                Notifs.clearSnapshot(offered);
                cancel();
            } else {
                offered = root.shown.slice();
                if (offered.length)
                    start();
            }
        }
    }

    onNotifCountChanged: if (!notifCount) confirmClear.cancel()

    Loader {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: implicitHeight * opacity
        enabled: root.notifCount > 0 && !Notifs.clearing
        opacity: root.notifCount > 0 ? 1 : 0
        active: opacity > 0
        clip: true

        sourceComponent: RowLayout {
            spacing: Tokens.spacing.small

            DockButton {
                readonly property bool anyOpen: root.shown.some(n => root.props.expandedNotifs.includes(n.appName))
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                type: IconTextButton.Tonal
                isRound: true
                icon: confirmClear.running ? "undo" : anyOpen ? "unfold_less" : "unfold_more"
                text: confirmClear.running ? "Cancelar" : anyOpen ? "Contraer" : "Desplegar"
                Accessible.name: confirmClear.running ? "Cancelar borrado" : text + " las notificaciones visibles"
                onClicked: {
                    if (confirmClear.running) {
                        confirmClear.cancel();
                        return;
                    }
                    const targets = new Set(root.shown.map(n => n.appName));
                    const others = root.props.expandedNotifs.filter(name => !targets.has(name));
                    root.props.expandedNotifs = anyOpen ? others : [...others, ...targets];
                    view.contentY = 0;
                }
            }

            DockButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                isRound: true
                icon: confirmClear.running ? "delete" : "clear_all"
                text: confirmClear.running ? "Confirmar" : root.filterApp ? "Borrar grupo" : "Borrar todo"
                inactiveColour: confirmClear.running ? Colours.palette.m3errorContainer : Colours.palette.m3primaryContainer
                inactiveOnColour: confirmClear.running ? Colours.palette.m3onErrorContainer : Colours.palette.m3onPrimaryContainer
                Accessible.role: Accessible.Button
                Accessible.name: confirmClear.running ? "Confirmar borrado" : root.filterApp ? "Borrar avisos de " + root.filterApp : "Borrar todas las notificaciones"
                onClicked: confirmClear.request()
            }
        }

        Behavior on opacity { Anim { type: Anim.DefaultEffects } }
    }
}

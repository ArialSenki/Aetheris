pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property var panels
    required property real maxHeight
    property real maxWidth: Infinity

    readonly property int padding: Tokens.padding.large
    readonly property int rounding: Tokens.rounding.extraLarge

    implicitWidth: listWrapper.width + padding * 2
    implicitHeight: search.height + listWrapper.height + toolbarHeight + padding + search.anchors.bottomMargin

    property bool editing: false
    readonly property real room: Math.max(0, maxHeight - search.implicitHeight - padding * 3 - toolbarHeight)
    readonly property bool useHome: StartMenu.options.home && maxWidth >= 350 && room >= 190
    readonly property bool homeVisible: useHome && (editing || search.text.length === 0)
    readonly property var home: list.home
    readonly property var activeView: list.current
    onUseHomeChanged: if (!useHome) editing = false
    function step(direction: int): void {
        if (homeVisible) home?.step(direction);
        else if (direction > 0) list.currentList?.incrementCurrentIndex();
        else list.currentList?.decrementCurrentIndex();
    }

    readonly property string prefix: GlobalConfig.launcher.actionPrefix
    readonly property int toolbarHeight: modes.visible ? modes.implicitHeight + Tokens.spacing.medium : 0
    readonly property var categories: StartTabs.shown
    readonly property string route: editing ? "apps" : StartTabs.resolve(search.text)
    readonly property var feature: StartTabs.catalog.find(tab => tab.id === route) ?? StartTabs.catalog[0]
    readonly property int category: {
        const pos = categories.findIndex(tab => tab.id === route);
        return pos >= 0 ? pos : categories.findIndex(tab => tab.id === "actions");
    }

    function chooseCategory(index: int): void {
        if (index < 0 || index >= categories.length)
            return;
        editing = false;
        if (categories[index].id !== route || index === 0)
            search.text = categories[index].query;
        search.cursorPosition = search.text.length;
        search.forceActiveFocus();
    }

    function cycleCategory(direction: int): void {
        if (categories.length > 1) chooseCategory(category < 0 ? 0 : (category + direction + categories.length) % categories.length);
    }

    RowLayout {
        id: modes

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.padding
        spacing: Tokens.spacing.small
        visible: root.maxHeight > 240 && root.categories.length > 1

        Repeater {
            model: root.categories

            StyledRect {
                id: tab

                required property int index
                required property var modelData
                objectName: "startTab-" + modelData.id
                readonly property bool selected: root.category === index
                readonly property color ink: selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Math.max(tabIcon.implicitHeight, tabText.implicitHeight) + Tokens.padding.medium * 2
                color: selected ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer
                radius: selected ? Tokens.rounding.large : Tokens.rounding.medium

                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.name
                Accessible.selected: selected
                Accessible.onPressAction: root.chooseCategory(index)
                QQC.ToolTip.text: modelData.name + " · Ctrl + " + (index + 1)
                QQC.ToolTip.delay: 350
                QQC.ToolTip.visible: surface.containsMouse && !!root.screenState?.launcher
                StateLayer {
                    id: surface
                    color: tab.ink
                    onClicked: root.chooseCategory(tab.index)
                }
                Row {
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.small
                    MaterialIcon {
                        id: tabIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.icon
                        visible: !tabText.visible || tab.width > tabText.implicitWidth + implicitWidth + Tokens.spacing.small + Tokens.padding.medium
                        color: tab.ink
                        fill: tab.selected ? 1 : 0
                        fontStyle: Tokens.font.icon.medium
                        Behavior on fill { Anim { type: Anim.DefaultEffects } }
                    }
                    StyledText {
                        id: tabText
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modes.width >= root.categories.length * 127 && tab.width > implicitWidth + Tokens.padding.medium
                        text: tab.modelData.name
                        color: tab.ink
                        font: Tokens.font.body.small
                    }
                }
                Behavior on radius { Anim { type: Anim.DefaultEffects } }
            }
        }
    }

    Item {
        id: listWrapper

        implicitWidth: list.width
        implicitHeight: list.height + root.padding
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: search.top
        anchors.bottomMargin: root.padding

        ContentList {
            id: list
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            content: root
            screenState: root.screenState
            panels: root.panels
            maxWidth: Math.max(1, root.maxWidth - root.padding * 2)
            maxHeight: root.room
            search: search
            keepHome: root.useHome
            editing: root.editing
            destination: ({ id: root.homeVisible ? "home" : root.route, text: search.text,
                            rank: root.homeVisible ? -1 : root.category >= 0 ? root.category : root.categories.length })
            onEditRequested: value => root.editing = value
        }
    }

    SearchBar {
        id: search

        objectName: "launcherSearch"

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        anchors.bottomMargin: CUtils.clamp(root.padding - Config.border.thickness, 0, root.padding)

        topPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)
        bottomPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)

        placeholderText: root.editing ? "Buscar para organizar Inicio" : width < 500 || !root.prefix ? "Buscar…" : "Buscar aplicaciones o escribir " + root.prefix + " para ver acciones"
        Accessible.name: root.feature.name
        Accessible.description: (modes.visible ? "Ctrl + Tab para cambiar de categoría. " : "") +
            "Flechas para elegir, Intro para abrir y Esc para cerrar"
        clearIcon.Accessible.name: "Borrar búsqueda"
        searchIcon.text: root.feature.icon
        searchIcon.color: Colours.palette.m3primary

        onAccepted: {
            if (root.homeVisible) { root.home?.accept(); return; }
            // A fading delegate can still refer to the previous query.
            if (!root.screenState?.launcher || !list.currentList?.enabled || list.currentList.displayText !== text)
                return;
            const currentItem = list.currentList?.currentItem;
            if (currentItem && currentItem.enabled) {
                if (list.showWallpapers) {
                    currentItem.applyWallpaper();
                } else if (root.prefix && text.startsWith(root.prefix)) {
                    if (list.currentList.displayState === "calc")
                        currentItem.onClicked();
                    else
                        currentItem.modelData.onClicked(list.currentList);
                } else {
                    Apps.launch(currentItem.modelData);
                    root.screenState.launcher = false;
                }
            }
        }

        Keys.onUpPressed: root.step(-1)
        Keys.onDownPressed: root.step(1)

        Keys.onEscapePressed: {
            if (root.editing) root.home?.edit(false);
            else if (text && root.useHome) clear();
            else if (root.screenState) root.screenState.launcher = false;
        }

        Keys.onPressed: event => {
            if (event.isAutoRepeat && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                event.accepted = true;
                return;
            }
            if (root.useHome && event.key === Qt.Key_E && event.modifiers === Qt.ControlModifier) {
                if (!event.isAutoRepeat) {
                    if (root.editing) root.home?.edit(false);
                    else { root.editing = true; clear(); }
                }
                event.accepted = true;
                return;
            }
            if (root.homeVisible && root.home) {
                if (root.editing && event.key === Qt.Key_H && event.modifiers === Qt.ControlModifier) {
                    if (!event.isAutoRepeat) root.home.toggleHidden(root.home.selected);
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_D && event.modifiers === Qt.ControlModifier) {
                    if (!event.isAutoRepeat && !root.home.hiddenOnly) root.home.handlePin(root.home.selected);
                    event.accepted = true;
                    return;
                }
                if (!text && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
                        && (event.modifiers === Qt.ControlModifier || !event.modifiers)
                        && root.home.horizontal(event.key === Qt.Key_Left ? -1 : 1, !!event.modifiers)) {
                    event.accepted = true;
                    return;
                }
            }
            if (modes.visible && (event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                root.cycleCategory(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                event.accepted = true;
                return;
            }

            // Preserve normal text editing when a wallpaper filter has been typed.
            if (list.showWallpapers && text === root.feature.query && !event.modifiers &&
                    (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                if (event.key === Qt.Key_Left)
                    list.currentList?.decrementCurrentIndex();
                else
                    list.currentList?.incrementCurrentIndex();
                event.accepted = true;
                return;
            }

            if (modes.visible && event.modifiers === Qt.ControlModifier && event.key >= Qt.Key_1 && event.key < Qt.Key_1 + root.categories.length) {
                root.chooseCategory(event.key - Qt.Key_1);
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_D && event.modifiers === Qt.ControlModifier && !list.showWallpapers && list.currentList?.displayState === "apps" && list.currentList.displayText === text) {
                list.currentList.currentItem?.toggleFavourite();
                event.accepted = true;
                return;
            }

            if (!GlobalConfig.launcher.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_J || event.key === Qt.Key_N) {
                    root.step(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_K || event.key === Qt.Key_P) {
                    root.step(-1);
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)) {
                root.step(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                root.step(-1);
                event.accepted = true;
            }
        }

        Component.onCompleted: forceActiveFocus()

        Connections {
            function onLauncherChanged(): void {
                if (!root.screenState?.launcher) {
                    root.editing = false;
                    search.text = "";
                }
                else if (!root.screenState?.session)
                    search.forceActiveFocus();
            }

            function onSessionChanged(): void {
                if (!root.screenState?.session && root.screenState?.launcher)
                    search.forceActiveFocus();
            }

            target: root.screenState
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.modules.launcher.services
import qs.services
import qs.utils

Item {
    id: root

    required property var content
    required property ScreenState screenState
    required property var panels
    required property real maxHeight
    required property real maxWidth
    required property SearchBar search
    required property var destination
    required property bool keepHome
    required property bool editing
    signal editRequested(bool value)

    readonly property var kinds: ["home", "apps", "actions", "calc", "wallpaper", "scheme", "variant"]
    readonly property bool showWallpapers: destination.id === "wallpaper"
    readonly property bool animate: ready && !!screenState?.launcher && Motion.transition !== "none"
    readonly property real normalWidth: Math.min(maxWidth, Tokens.sizes.launcher.itemWidth)
    readonly property var currentList: current?.item ?? null
    readonly property var home: destination.id === "home" ? currentList : null
    readonly property bool empty: destination.id !== "home" && currentList?.count === 0
    property bool ready: false
    property var current: null
    property int previousRank: 0

    implicitHeight: Math.min(maxHeight, showWallpapers ? Tokens.sizes.launcher.wallpaperHeight :
                    (empty ? placeholder.implicitHeight : currentList?.implicitHeight ?? 0))
    implicitWidth: Math.min(maxWidth, showWallpapers ?
        Math.max(normalWidth * 1.2, currentList?.implicitWidth ?? 0) : normalWidth)
    clip: true

    function navigate() {
        const next = views.itemAt(kinds.indexOf(destination.id));
        if (!next) return;
        next.query = destination.text;
        if (next === current) return;
        const direction = destination.rank >= previousRank ? 1 : -1;
        previousRank = destination.rank;
        // Hold at most one outgoing view. Never dispatch input to it.
        for (let i=0; i<views.count; ++i) {
            const layer = views.itemAt(i);
            if (layer && layer !== current && layer !== next && layer.reveal > 0) layer.finish();
        }
        const previous = current;
        // A shortcut burst can revisit a layer before the first animation
        // frame. Keep that instance for this event turn, without input.
        if (previous && previous.reveal === 0 && previous.item)
            previous.retainForTurn();
        current = next;
        if (previous) previous.show(false, -direction);
        next.show(true,direction);
        if (next.modelData === "home") next.item?.resume();
    }

    Component.onCompleted: {
        navigate();
        ready = true;
    }
    onDestinationChanged: if (ready) navigate()
    onAnimateChanged: {
        if (animate || !ready) return;
        for (let i=0; i<views.count; ++i) views.itemAt(i)?.finish();
    }

    Repeater {
        id: views
        model: root.kinds

        Loader {
            id: layer
            required property string modelData
            readonly property bool isHome: modelData === "home"
            readonly property bool isWallpaper: modelData === "wallpaper"
            property string query
            property real reveal: 0
            property real travel: 0
            objectName: "startView-" + modelData
            anchors.horizontalCenter: parent.horizontalCenter
            property bool retained: false
            function releaseRetained(): void { retained = false; }
            function retainForTurn(): void {
                retained = true;
                Qt.callLater(releaseRetained);
            }
            active: root.current === this || reveal > 0 || retained || (isHome && root.keepHome)
            visible: reveal > 0
            enabled: root.current === this && !!root.screenState?.launcher
            opacity: reveal
            width: isWallpaper ? implicitWidth : root.normalWidth
            height: isWallpaper ? root.Tokens.sizes.launcher.wallpaperHeight : Math.min(root.maxHeight, implicitHeight)
            transform: Translate { x: layer.travel * (1 - layer.reveal) }

            function finish() {
                fade.stop();
                reveal = root.current === layer ? 1 : 0;
            }
            function show(enter, direction) {
                fade.stop();
                if (!root.animate || (!enter && reveal === 0)) { finish(); return; }
                if (enter && reveal === 0 || !enter && reveal === 1)
                    travel = direction * Motion.distance(18);
                fade.to = enter ? 1 : 0;
                fade.duration = Motion.ms(enter ? 195 : 95);
                fade.start();
            }
            NumberAnimation {
                id: fade
                target: layer
                property: "reveal"
                easing.type: Easing.InOutQuad
            }
            asynchronous: isWallpaper
            sourceComponent: isHome ? start : isWallpaper ? papers : results

            Component {
                id: start
                StartPane {
                    objectName: "launcherStart"
                    screenState: root.screenState
                    search: root.search
                    editing: root.editing
                    availableHeight: root.maxHeight
                    onEditRequested: value => root.editRequested(value)
                }
            }
            Component {
                id: results
                AppList {
                    objectName: "launcherAppList"
                    search: root.search
                    screenState: root.screenState
                    displayState: layer.modelData
                    displayText: layer.query
                }
            }
            Component {
                id: papers
                WallpaperList {
                    objectName: "launcherWallpaperList"
                    search: root.search
                    displayText: layer.query
                    screenState: root.screenState
                    panels: root.panels
                    content: root.content
                }
            }
        }
    }

    Row {
        id: placeholder
        readonly property bool themes: root.destination.id === "scheme"
        anchors.centerIn: parent
        opacity: root.empty ? (root.current?.reveal ?? 0) : 0
        visible: opacity > 0
        spacing: Tokens.spacing.medium
        padding: Tokens.padding.large
        MaterialIcon {
            text: root.showWallpapers ? "wallpaper_slideshow" : "manage_search"
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.extraLarge
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            width: Math.min(440, Math.max(100, root.width - 110))
            anchors.verticalCenter: parent.verticalCenter
            StyledText {
                text: placeholder.themes && Schemes.loading ? "Cargando temas…" : placeholder.themes && Schemes.error ? "Temas" : root.showWallpapers ? Tr.tr("No wallpapers found") : Tr.tr("No results")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.builders.large.weight(Font.Medium).build()
            }
            StyledText {
                width: parent.width
                wrapMode: Text.Wrap
                text: placeholder.themes && Schemes.loading ? "" : placeholder.themes && Schemes.error ? Schemes.error : root.showWallpapers && Wallpapers.list.length === 0 ? Tr.tr("Try putting some wallpapers in %1").arg(Paths.shortenHome(Paths.wallsdir)) : Tr.tr("Try searching for something else")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
            }
        }
    }

    Behavior on implicitWidth {
        enabled: root.animate
        NumberAnimation { duration: Motion.ms(205); easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        enabled: root.animate
        NumberAnimation { duration: Motion.ms(205); easing.type: Easing.OutCubic }
    }
}

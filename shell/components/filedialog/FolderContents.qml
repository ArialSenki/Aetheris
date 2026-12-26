pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Models
import Caelestia.Multimedia
import qs.components
import qs.components.controls
import qs.components.effects
import qs.components.filedialog
import qs.services
import qs.utils

Item {
    id: root

    required property var dialog
    readonly property FileEntry currentItem: view.currentItem?.belongsHere ? view.currentItem as FileEntry : null

    function openEntry(entry: FileEntry): void {
        if (!entry?.belongsHere || entry.index < 0) return;
        view.currentIndex = entry.index;
        const file = entry.modelData;
        if (file.isDir)
            dialog.cwd.push(file.name);
        else if (currentItem === entry && dialog.selectionValid)
            dialog.accepted(file.path);
    }

    // One animation per directory, independent of the number of entries.
    NumberAnimation {
        id: entrance
        target: view
        property: "progress"
        from: 0
        to: 1
        duration: Motion.ms(155)
        easing.type: Easing.OutCubic
    }

    Timer {
        id: emptyDelay
        interval: 180
        running: true
    }

    StyledRect {
        anchors.fill: parent
        color: Colours.tPalette.m3surfaceContainer

        layer.enabled: true
        layer.effect: Mask {
            maskSource: mask
            maskInverted: true
        }
    }

    Item {
        id: mask

        anchors.fill: parent
        layer.enabled: true
        visible: false

        Rectangle {
            anchors.fill: parent
            anchors.margins: Tokens.padding.extraSmall
            radius: Tokens.rounding.medium
        }
    }

    Loader {
        asynchronous: true
        anchors.centerIn: parent

        opacity: !emptyDelay.running && view.count === 0 ? 1 : 0
        active: opacity > 0

        sourceComponent: ColumnLayout {
            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "scan_delete"
                color: Colours.palette.m3outline
                fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).weight(Font.Medium).build()
            }

            StyledText {
                text: Tr.tr("This folder is empty")
                color: Colours.palette.m3outline
                font: Tokens.font.body.builders.large.weight(Font.Medium).build()
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    GridView {
        id: view

        anchors.fill: parent
        anchors.margins: Tokens.padding.extraSmall + Tokens.padding.medium

        cellWidth: Sizes.itemWidth + Tokens.spacing.small
        cellHeight: Sizes.itemWidth + Tokens.spacing.large + Tokens.padding.medium * 2 + 1

        clip: true
        focus: true
        currentIndex: -1
        property real progress: 1
        opacity: 0.4 + progress * 0.6
        transform: Translate { y: Motion.distance(8) * (1 - view.progress) }

        Keys.onEscapePressed: event => {
            if (event.isAutoRepeat) return;
            if (currentIndex >= 0) currentIndex = -1;
            else root.dialog.rejected();
        }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.openEntry(root.currentItem); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.openEntry(root.currentItem); }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace || (event.key === Qt.Key_Up && (event.modifiers & Qt.AltModifier))) {
                if (!event.isAutoRepeat && root.dialog.cwd.length > 1)
                    root.dialog.cwd.pop();
                event.accepted = true;
            }
        }

        StyledScrollBar.vertical: StyledScrollBar {
            flickable: view
        }

        model: FileSystemModel {
            path: {
                if (root.dialog.cwd[0] === "Home")
                    return Paths.home + `/${root.dialog.cwd.slice(1).join("/")}`;
                else
                    return root.dialog.cwd.join("/");
            }
            onPathChanged: {
                view.cancelFlick();
                view.currentIndex = -1;
                view.positionViewAtBeginning();
                emptyDelay.restart();
                if (Motion.transition !== "none" && root.visible) entrance.restart();
                else { entrance.stop(); view.progress = 1; }
            }
        }

        delegate: FileEntry {}

        displaced: Transition {
            enabled: !Motion.reduced && !entrance.running
            NumberAnimation {
                properties: "x,y"
                duration: Motion.ms(145)
                easing.type: Easing.OutCubic
            }
        }
    }

    CurrentItem {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.extraSmall

        currentItem: root.currentItem
    }

    component FileEntry: StyledRect {
        id: item

        required property int index
        required property FileSystemEntry modelData

        readonly property bool belongsHere: !!modelData && modelData.parentDir === (view.model.path.replace(/\/$/, "") || "/")
        visible: belongsHere
        Accessible.role: Accessible.ListItem
        Accessible.name: modelData?.name ?? ""
        Accessible.selected: GridView.isCurrentItem
        Accessible.onPressAction: root.openEntry(item)
        readonly property real nonAnimHeight: icon.implicitHeight + name.anchors.topMargin + name.implicitHeight + Tokens.padding.medium * 2

        implicitWidth: Sizes.itemWidth
        implicitHeight: nonAnimHeight

        radius: Tokens.rounding.large
        color: Qt.alpha(Colours.tPalette.m3surfaceContainerHighest, GridView.isCurrentItem ? Colours.tPalette.m3surfaceContainerHighest.a : 0)
        z: GridView.isCurrentItem || implicitHeight !== nonAnimHeight ? 1 : 0
        clip: true

        StateLayer {
            onClicked: {
                view.forceActiveFocus();
                view.currentIndex = item.index;
            }
            onDoubleClicked: root.openEntry(item)
        }

        Visual {
            id: icon

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Tokens.padding.medium

            implicitWidth: Sizes.itemWidth - Tokens.padding.medium * 2
            implicitHeight: implicitWidth
            fillMode: VisualSource.PreserveAspectFit

            animate: Motion.transition !== "none"
            source: {
                const file = item.modelData;
                if (!file || file.isDir) return "";
                if (file.isImage) return Qt.resolvedUrl(file.path);
                return Quickshell.iconPath(file.mimeType.replace("/", "-"), true);
            }
        }

        MaterialIcon {
            anchors.centerIn: icon
            visible: !icon.source
            text: {
                const file = item.modelData;
                if (!file?.isDir) return "draft";
                const places = {Desktop: "desktop_windows", Documents: "description", Downloads: "download",
                    Music: "music_note", Pictures: "photo_library", Videos: "video_library"};
                return root.dialog.cwd.length === 1 && Object.prototype.hasOwnProperty.call(places, file.name) ? places[file.name] : "folder";
            }
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.builders.extraLarge.scale(1.5).weight(Font.Medium).build()
        }

        StyledText {
            id: name

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: icon.bottom
            anchors.topMargin: Tokens.spacing.small
            anchors.margins: Tokens.padding.medium

            horizontalAlignment: Text.AlignHCenter
            elide: item.GridView.isCurrentItem ? Text.ElideNone : Text.ElideRight
            wrapMode: item.GridView.isCurrentItem ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap

            text: item.modelData?.name ?? ""
        }

        Behavior on implicitHeight {
            Anim {}
        }
    }
}

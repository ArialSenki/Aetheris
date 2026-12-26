pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Apps")
    summary: "Preferencias del lanzador"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Default applications
        SectionHeader {
            first: true
            text: Tr.tr("Default applications")
        }

        DefaultRow {
            first: true
            icon: "terminal"
            label: Tr.trCtx("Terminal", "default app category")
            command: GlobalConfig.general.apps.terminal
            onSelected: app => GlobalConfig.general.apps.terminal = app.command
        }

        DefaultRow {
            icon: "volume_up"
            label: Tr.trCtx("Audio", "default app category")
            command: GlobalConfig.general.apps.audio
            onSelected: app => GlobalConfig.general.apps.audio = app.command
        }

        DefaultRow {
            icon: "play_circle"
            label: Tr.trCtx("Media playback", "default app category")
            command: GlobalConfig.general.apps.playback
            onSelected: app => GlobalConfig.general.apps.playback = app.command
        }

        DefaultRow {
            last: true
            icon: "folder"
            label: Tr.trCtx("File manager", "default app category")
            command: GlobalConfig.general.apps.explorer
            onSelected: app => GlobalConfig.general.apps.explorer = app.command
        }

        // Library
        SectionHeader {
            text: Tr.trCtx("Library", "app library")
        }

        NavRow {
            first: true
            last: true
            icon: "apps"
            text: Tr.tr("All apps")
            subtext: Tr.tr("Browse installed apps, set favourites and hidden")
            onClicked: root.nState.openSubPage(1)
        }
    }

    component DefaultRow: PopupRow {
        id: row

        readonly property int popupHeight: root.flickable.height - y + root.flickable.contentY - Tokens.padding.large - Tokens.padding.extraExtraLarge

        required property list<string> command
        readonly property string currentCommand: command.join(" ")
        status: currentCommand.endsWith("/aetheris-terminal") ? "Foot · Aetheris" : currentCommand || "Sin asignar"
        activeFocusOnTab: true
        Accessible.name: label
        Accessible.description: status
        Accessible.role: Accessible.Button
        Accessible.onPressAction: popup.open = true
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        function choose(): void {
            if (!popup.open)
                popup.open = true;
            else if (chooser.item?.currentItem)
                chooser.item.currentItem.clicked(null);
        }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) choose(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) choose(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) choose(); }
        Keys.onDownPressed: event => {
            if (popup.open) chooser.item?.incrementCurrentIndex();
            else event.accepted = false;
        }
        Keys.onUpPressed: event => {
            if (popup.open) chooser.item?.decrementCurrentIndex();
            else event.accepted = false;
        }
        Keys.onTabPressed: event => {
            popup.open = false;
            event.accepted = false;
        }
        Keys.onEscapePressed: event => {
            if (popup.open) popup.open = false;
            else event.accepted = false;
        }
        signal selected(app: DesktopEntry)

        keepPopupAsChild: {
            if (root.nState.animatingContainer || root.opacity < 1)
                return true;

            let p = root.parent;
            while (p && p.objectName !== "PageContainer")
                p = p.parent;
            return p?.opacity < 1;
        }
        popup.topMovement: Math.max(Tokens.sizes.nexus.minPopupHeight - popupHeight, Tokens.padding.large)

        Loader {
            id: chooser
            anchors.centerIn: parent
            active: row.popup.animDriver > 0

            sourceComponent: VerticalFadeListView {
                id: list

                implicitWidth: Math.max(0, Math.min(row.width - Tokens.padding.large * 2, Tokens.sizes.nexus.popupWidth))
                implicitHeight: CUtils.clamp(row.popupHeight, Tokens.sizes.nexus.minPopupHeight, Tokens.sizes.nexus.maxPopupHeight)

                model: {
                    const apps = DesktopEntries.applications.values.filter(a => a.command.length > 0);
                    const favourited = new Set(apps.filter(a => Strings.testRegexList(GlobalConfig.launcher.favouriteApps, a.id)));
                    return apps.sort((a, b) => (favourited.has(b) - favourited.has(a)) || a.name.localeCompare(b.name));
                }

                function matches(app: DesktopEntry): bool {
                    return !!app && row.command.length === app.command.length
                        && row.command.every((part, i) => part === app.command[i]);
                }
                Component.onCompleted: {
                    currentIndex = count ? Math.max(0, model.findIndex(app => matches(app))) : -1;
                    if (currentIndex >= 0)
                        positionViewAtIndex(currentIndex, ListView.Contain);
                }

                delegate: StateLayer {
                    id: appItem

                    required property DesktopEntry modelData
                    required property int index

                    anchors.fill: undefined
                    anchors.left: list.contentItem.left
                    anchors.right: list.contentItem.right
                    implicitHeight: itemLayout.implicitHeight + itemLayout.anchors.margins * 2
                    radius: Tokens.rounding.small
                    manualHoverOverride: row.activeFocus && ListView.isCurrentItem

                    onClicked: {
                        row.popup.open = false;
                        row.selected(modelData);
                    }

                    RowLayout {
                        id: itemLayout

                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.medium

                        IconImage {
                            asynchronous: true
                            implicitSize: Math.round(Tokens.font.icon.large.pointSize * 1.8)
                            source: Icons.entryIcon(appItem.modelData, "image-missing")
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: appItem.modelData.name
                                font: Tokens.font.body.small
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: text
                                text: (appItem.modelData.comment || appItem.modelData.genericName) ?? ""
                                color: Colours.palette.m3outline
                                font: Tokens.font.label.small
                                elide: Text.ElideRight
                            }
                        }

                        MaterialIcon {
                            visible: list.matches(appItem.modelData)
                            text: "check"
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.medium
                        }

                        MaterialIcon {
                            visible: Strings.testRegexList(GlobalConfig.launcher.favouriteApps, appItem.modelData.id)
                            text: "favorite"
                            fill: 1
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.small
                        }
                    }
                }
            }
        }
    }
}

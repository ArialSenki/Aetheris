pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.components.controls
import qs.modules.nexus
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: cappedWidth < 435 ? "Biblioteca" : Tr.tr("All apps")
    isSubPage: true

    summary: list.count === 1 ? "1 aplicación" : list.count + " aplicaciones"
    flickable.interactive: false

    // Keep the search bar in place and instantiate only the visible rows.
    readonly property var library: StartMenu.library

    function openApp(app: DesktopEntry): void {
        if (app) {
            nState.selectedApp = app;
            nState.openSubPage(2);
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: Math.max(0, root.flickable.height - root.flickable.topMargin)
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            SearchBar {
                id: search
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                placeholderText: width > 265 ? "Buscar aplicaciones" : "Buscar"
                Accessible.name: "Buscar aplicaciones"
                Keys.onEscapePressed: event => {
                    if (text) clear();
                    else event.accepted = false;
                }
                Keys.onDownPressed: if (list.count) list.forceActiveFocus()
                onAccepted: if (list.count) root.openApp(list.model[0])
            }
            Filter {
                id: favourites
                icon: "push_pin"
                Accessible.name: "Solo ancladas"
            }
            Filter {
                id: hidden
                icon: "visibility_off"
                Accessible.name: "Solo ocultas"
            }
        }

        InfoRow {
            first: true
            last: true
            visible: !list.count
            icon: "search_off"
            label: "No hay coincidencias"
            subtext: "Prueba con otro nombre o quita un filtro"
        }

        VerticalFadeListView {
            id: list

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            fadeAmount: 0.04
            spacing: Tokens.spacing.extraSmall / 2
            activeFocusOnTab: count > 0
            keyNavigationWraps: true
            onModelChanged: {
                currentIndex = model?.length ? 0 : -1;
                positionViewAtBeginning();
            }
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat && currentIndex >= 0) root.openApp(model[currentIndex]); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat && currentIndex >= 0) root.openApp(model[currentIndex]); }
            Keys.onEscapePressed: search.forceActiveFocus()
            model: {
                return StartMenu.findApps(search.text, root.library).filter(app =>
                    (!favourites.checked || StartMenu.isPinned(app)) && (!hidden.checked || StartMenu.isHidden(app)));
            }

            delegate: ConnectedRect {
                id: appItem

                required property DesktopEntry modelData
                required property int index

                width: list.width
                first: index === 0
                last: index === list.count - 1
                implicitHeight: appRow.implicitHeight + appRow.anchors.margins * 2

                StateLayer {
                    manualHoverOverride: list.activeFocus && appItem.ListView.isCurrentItem
                    onClicked: root.openApp(appItem.modelData)
                }

                RowLayout {
                    id: appRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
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
                        visible: Strings.testRegexList(GlobalConfig.launcher.favouriteApps, appItem.modelData.id)
                        text: "push_pin"
                        fill: 1
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.small
                    }

                    MaterialIcon {
                        visible: Strings.testRegexList(GlobalConfig.launcher.hiddenApps, appItem.modelData.id)
                        text: "visibility_off"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    MaterialIcon {
                        text: "chevron_right"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }
    }

    component Filter: IconButton {
        type: IconButton.Tonal
        isToggle: true
        isRound: true
        Accessible.role: Accessible.CheckBox
        Accessible.checked: checked
        Accessible.onPressAction: clicked()
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        onClicked: checked = !checked
    }
}

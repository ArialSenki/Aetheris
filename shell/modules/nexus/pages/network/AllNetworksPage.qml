pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("All networks")
    isSubPage: true
    summary: Nmcli.scanning ? "Buscando redes…" : networkList.list.count === 1 ? "1 red visible" : networkList.list.count + " redes visibles"
    readonly property var filters: [savedFilter, secureFilter, highFreqFilter, lowFreqFilter, sixFreqFilter]
    readonly property string query: search.text.trim().toLocaleLowerCase()
    flickable.bottomMargin: Tokens.padding.extraExtraLarge * 2 // Extra scrolling space at the bottom

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Timer {
            running: root.visible && root.nState.subPageIdxStack[root.nState.subPageIdxStack.length - 1] === 5 && Nmcli.wifiEnabled
            repeat: true
            triggeredOnStart: true
            interval: Math.max(5000, GlobalConfig.nexus.networkRescanInterval)
            onTriggered: Nmcli.rescanWifi()
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.small
            spacing: Tokens.spacing.small
            SearchBar {
                id: search
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                placeholderText: width > 240 ? "Buscar redes" : "Buscar"
                Accessible.name: "Buscar redes"
                Keys.onEscapePressed: event => {
                    if (text) clear();
                    else event.accepted = false;
                }
            }

            IconButton {
                icon: "refresh"
                isRound: true
                type: IconButton.Tonal
                disabled: !Nmcli.wifiEnabled || Nmcli.scanning || !!Nmcli.pendingConnection || cooldown.running
                activeFocusOnTab: !disabled
                border.width: activeFocus ? 2 : 0
                border.color: Colours.palette.m3primary
                Accessible.name: "Volver a buscar redes"
                Accessible.role: Accessible.Button
                Accessible.onPressAction: if (!disabled) clicked()
                Keys.onReturnPressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                Timer { id: cooldown; interval: 3000 }
                onClicked: {
                    cooldown.start();
                    Nmcli.rescanWifi();
                }
            }
        }
        GridLayout {
            columns: root.cappedWidth < 315 ? 1 : root.cappedWidth < 740 ? 2 : 5
            columnSpacing: Tokens.spacing.small
            rowSpacing: Tokens.spacing.small
            Layout.fillWidth: true
            FilterButton { id: savedFilter; text: "Guardadas" }
            FilterButton { id: secureFilter; text: "Protegidas" }
            FilterButton { id: lowFreqFilter; text: "2,4 GHz" }
            FilterButton { id: highFreqFilter; text: "5 GHz" }
            FilterButton { id: sixFreqFilter; text: "6 GHz"; Layout.columnSpan: parent.columns === 2 ? 2 : 1 }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            Layout.bottomMargin: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Pulsa para incluir, excluir o quitar el filtro."
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
            TextButton {
                text: "Limpiar"
                type: TextButton.Text
                disabled: !search.text && !root.filters.some(f => f.filterState)
                onClicked: {
                    search.clear();
                    root.filters.forEach(f => f.filterState = 0);
                }
            }
        }
        NetworkList {
            id: networkList

            function networkFilter(ap: Nmcli.AccessPoint): bool {
                const high = ap.frequency >= 4900 && ap.frequency < 5925;
                const low = ap.frequency >= 2400 && ap.frequency <= 2500;
                const six = ap.frequency >= 5925 && ap.frequency <= 7125;
                const bands = (highFreqFilter.filterState !== 1 && lowFreqFilter.filterState !== 1 && sixFreqFilter.filterState !== 1)
                    || (highFreqFilter.filterState === 1 && high) || (lowFreqFilter.filterState === 1 && low) || (sixFreqFilter.filterState === 1 && six);
                return bands && (sixFreqFilter.filterState !== 2 || !six) && (highFreqFilter.filterState !== 2 || !high) && (lowFreqFilter.filterState !== 2 || !low)
                    && savedFilter.accepts(Nmcli.hasSavedProfile(ap.ssid)) && secureFilter.accepts(ap.isSecure)
                    && ap.ssid.toLocaleLowerCase().includes(root.query);
            }

            nState: root.nState
            enabled: Nmcli.wifiEnabled
            enableFilter: true
            first: true
            placeholderText: Nmcli.wifiEnabled ? "No hay redes que coincidan" : "Wi-Fi desactivado"
            last: true
        }
    }

    component FilterButton: IconTextButton {
        id: filter

        property int filterState // 0 = default, 1 = on, 2 = negate

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Accessible.name: text + ", " + ["sin filtro", "incluir", "excluir"][filterState]

        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 0
        border.color: Colours.palette.m3primary
        Accessible.role: Accessible.Button
        Accessible.onPressAction: clicked()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }

        function accepts(matches: bool): bool {
            return filterState === 0 || (filterState === 1 ? matches : !matches);
        }

        onClicked: filterState = (filterState + 1) % 3

        defaultRadius: filterState > 0 ? implicitHeight / 2 : Tokens.rounding.small
        pressedRadius: Tokens.rounding.extraSmall
        spacing: Tokens.spacing.extraSmall

        icon: ["check_indeterminate_small", "check", "close"][filterState]
        inactiveColour: [Colours.palette.m3secondaryContainer, Colours.palette.m3secondary, Colours.palette.m3tertiary][filterState]
        inactiveOnColour: [Colours.palette.m3onSecondaryContainer, Colours.palette.m3onSecondary, Colours.palette.m3onTertiary][filterState]
    }
}

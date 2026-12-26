pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.services
import qs.modules.dashboard.dash

GridLayout {
    id: root

    required property ScreenState screenState
    signal editingRequested()
    property bool selected: true
    required property FileDialog facePicker
    required property var tabs

    readonly property int weatherIndex: tabs.findIndex(tab => tab.iconName === "cloud")
    readonly property int resourcesIndex: tabs.findIndex(tab => tab.iconName === "speed")
    readonly property int mediaIndex: tabs.findIndex(tab => tab.iconName === "queue_music")

    function selectTab(index: int): void {
        if (selected && enabled && screenState?.dashboard && index >= 0)
            screenState.dashboardTab = index;
    }

    rowSpacing: Tokens.spacing.medium
    columnSpacing: Tokens.spacing.medium

    Rect {
        Layout.column: 2
        Layout.columnSpan: 3
        Layout.preferredWidth: Tokens.sizes.dashboard.userWidth
        Layout.fillHeight: true

        radius: Tokens.rounding.extraLarge

        User {
            id: user

            screenState: root.screenState
            facePicker: root.facePicker
        }
    }

    Rect {
        Layout.row: 0
        Layout.columnSpan: 2
        Layout.preferredWidth: Tokens.sizes.dashboard.weatherWidth
        Layout.preferredHeight: weather.implicitHeight

        radius: Tokens.rounding.extraLarge * 1.5

        SmallWeather {
            id: weather
        }
        StateLayer {
            disabled: root.weatherIndex < 0
            Accessible.role: Accessible.Button
            Accessible.name: "Abrir la previsión"
            Accessible.onPressAction: if (!disabled) root.selectTab(root.weatherIndex)
            onClicked: root.selectTab(root.weatherIndex)
        }
    }

    Rect {
        Layout.row: 1
        Layout.preferredWidth: dateTime.implicitWidth
        Layout.fillHeight: true

        radius: Tokens.rounding.large

        DateTime {
            id: dateTime
            onOpenToday: {
                if (!root.screenState || !root.selected) return;
                const today = new Date();
                if (calendar.currYear !== today.getFullYear() || calendar.currMonth !== today.getMonth())
                    root.screenState.dashboardDate = today;
                calendar.chooseDay(today);
            }
        }
    }

    Rect {
        Layout.row: 1
        Layout.column: 1
        Layout.columnSpan: 3
        Layout.fillWidth: true
        Layout.preferredHeight: calendar.implicitHeight

        radius: Tokens.rounding.extraLarge

        Calendar {
            id: calendar

            screenState: root.screenState
            agendaDay: agenda.item?.day ?? null
            onChooseDay: date => {
                if (!root.selected || !root.enabled) return;
                root.editingRequested();
                agenda.active = true;
                agenda.item?.selectDate(date);
            }
        }
    }

    Loader {
        id: agenda
        Layout.row: 2
        Layout.column: 0
        Layout.columnSpan: 6
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        visible: active
        active: false
        sourceComponent: Agenda {
            objectName: "dashboardAgenda"
            onClosed: {
                agenda.active = false;
                calendar.forceActiveFocus(Qt.TabFocusReason);
            }
        }
    }

    Rect {
        Layout.row: 1
        Layout.column: 4
        Layout.preferredWidth: resources.implicitWidth
        Layout.fillHeight: true

        radius: Tokens.rounding.large

        Resources {
            id: resources
            clickable: root.resourcesIndex >= 0
            onSelected: root.selectTab(root.resourcesIndex)
        }
    }

    Rect {
        Layout.row: 0
        Layout.column: 5
        Layout.rowSpan: 2
        Layout.preferredWidth: media.implicitWidth
        Layout.fillHeight: true

        radius: Tokens.rounding.extraLarge * 2

        Media {
            id: media
            selectedPanel: root.selected
            clickable: root.mediaIndex >= 0
            onSelected: root.selectTab(root.mediaIndex)
        }
    }

    component Rect: StyledRect {
        color: Colours.tPalette.m3surfaceContainer
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

CustomMouseArea {
    id: root

    required property ScreenState screenState
    property var agendaDay
    signal chooseDay(date day)
    objectName: "dashboardCalendar"
    activeFocusOnTab: true
    Accessible.role: Accessible.Grouping
    Accessible.name: "Calendario"

    Keys.onLeftPressed: if (screenState) screenState.dashboardDate = new Date(nonAnimCurrYear, nonAnimCurrMonth - 1, 1)
    Keys.onRightPressed: if (screenState) screenState.dashboardDate = new Date(nonAnimCurrYear, nonAnimCurrMonth + 1, 1)
    Keys.onPressed: event => { if (screenState && event.key === Qt.Key_Home) { screenState.dashboardDate = new Date(); event.accepted = true; } }
    Keys.onReturnPressed: chooseDay(chosenDate)


    readonly property date chosenDate: screenState?.dashboardDate ?? new Date()
    property date currentDate: chosenDate
    readonly property int currMonth: currentDate.getMonth()
    readonly property int currYear: currentDate.getFullYear()
    readonly property int nonAnimCurrMonth: chosenDate.getMonth()
    readonly property int nonAnimCurrYear: chosenDate.getFullYear()

    readonly property int animDirection: chosenDate > currentDate ? -1 : 1
    property real animTranslate
    property real animOpacity: 1

    function onWheel(event: WheelEvent): void {
        if (!screenState || !enabled) return;
        if (event.angleDelta.y > 0)
            screenState.dashboardDate = new Date(nonAnimCurrYear, nonAnimCurrMonth - 1, 1);
        else if (event.angleDelta.y < 0)
            screenState.dashboardDate = new Date(nonAnimCurrYear, nonAnimCurrMonth + 1, 1);
    }

    anchors.left: parent.left
    anchors.right: parent.right
    implicitHeight: inner.implicitHeight + inner.anchors.margins * 2

    acceptedButtons: Qt.MiddleButton
    onClicked: if (root.screenState) root.screenState.dashboardDate = new Date()

    Behavior on currentDate {
        enabled: Motion.transition !== "none"
        SequentialAnimation {
            ParallelAnimation {
                Anim {
                    target: root
                    property: "animTranslate"
                    to: Motion.distance(root.Tokens.padding.extraLarge) * root.animDirection
                    type: Anim.FastSpatial
                }
                Anim {
                    target: root
                    property: "animOpacity"
                    to: 0
                    type: Anim.FastEffects
                }
            }
            ScriptAction {
                script: root.animTranslate = Motion.distance(root.Tokens.padding.extraLarge) * -root.animDirection
            }
            PropertyAction {}
            ParallelAnimation {
                Anim {
                    target: root
                    property: "animTranslate"
                    to: 0
                    type: Anim.DefaultSpatial
                }
                Anim {
                    target: root
                    property: "animOpacity"
                    to: 1
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    Component {
        id: sunMarker
        MaterialShape {
            implicitSize: Math.max(1, parent?.width ?? 1)
            shape: MaterialShape.Sunny
            color: Colours.palette.m3primary
        }
    }

    Component {
        id: roundMarker
        StyledRect {
            radius: width / 2
            color: Colours.palette.m3primary
        }
    }

    ColumnLayout {
        id: inner

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.extraSmall

        RowLayout {
            id: monthNavigationRow

            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            IconButton {
                isRound: true
                icon: "chevron_left"
                Accessible.role: Accessible.Button
                Accessible.name: "Mes anterior"
                Accessible.onPressAction: if (!disabled) clicked()
                activeFocusOnTab: true
                stateLayer.manualHoverOverride: activeFocus
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                type: IconButton.Text
                font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
                padding: Tokens.padding.small
                onClicked: if (root.screenState) root.screenState.dashboardDate = new Date(root.nonAnimCurrYear, root.nonAnimCurrMonth - 1, 1)
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                implicitWidth: monthYearDisplay.implicitWidth + Tokens.padding.large * 2
                implicitHeight: monthYearDisplay.implicitHeight + Tokens.padding.extraSmall * 2

                StateLayer {
                    color: Colours.palette.m3primary
                    radius: pressed ? Tokens.rounding.small : height / 2
                    disabled: {
                        const now = new Date();
                        return root.nonAnimCurrMonth === now.getMonth() && root.nonAnimCurrYear === now.getFullYear();
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: "Volver al mes actual"
                    Accessible.onPressAction: if (!disabled && root.screenState) root.screenState.dashboardDate = new Date()
                    onClicked: if (root.screenState) root.screenState.dashboardDate = new Date()

                    Behavior on radius {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }

                StyledText {
                    id: monthYearDisplay

                    opacity: root.animOpacity
                    transform: Translate {
                        x: root.animTranslate
                    }

                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - Tokens.padding.medium)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: grid.title
                    color: Colours.palette.m3primary
                    font: Tokens.font.title.builders.small.capitalisation(Font.Capitalize).build()
                }
            }

            IconButton {
                isRound: true
                icon: "chevron_right"
                Accessible.role: Accessible.Button
                Accessible.name: "Mes siguiente"
                Accessible.onPressAction: if (!disabled) clicked()
                activeFocusOnTab: true
                stateLayer.manualHoverOverride: activeFocus
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                type: IconButton.Text
                font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
                padding: Tokens.padding.small
                onClicked: if (root.screenState) root.screenState.dashboardDate = new Date(root.nonAnimCurrYear, root.nonAnimCurrMonth + 1, 1)
            }
        }

        DayOfWeekRow {
            id: daysRow

            Layout.fillWidth: true
            locale: grid.locale

            delegate: StyledText {
                required property var model

                horizontalAlignment: Text.AlignHCenter
                text: model.shortName
                font: Tokens.font.body.builders.small.weight(Font.Medium).build()
                color: (model.day === 0 || model.day === 6) ? Colours.palette.m3tertiary : Colours.palette.m3onSurface
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: grid.implicitHeight

            opacity: root.animOpacity
            transform: Translate {
                x: root.animTranslate
            }

            MonthGrid {
                id: grid

                month: root.currMonth
                year: root.currYear

                anchors.fill: parent

                spacing: 3
                locale: Tr.locale

                delegate: Item {
                    id: dayItem

                    required property var model

                    readonly property bool chosen: !!root.agendaDay && LocalEvents.dateKey(root.agendaDay) === LocalEvents.dateKey(model.date)
                    readonly property int entries: LocalEvents.events(model.date).length
                    implicitWidth: implicitHeight
                    implicitHeight: text.implicitHeight + Tokens.padding.small
                    objectName: "calendarDay-" + LocalEvents.dateKey(model.date)

                    StyledRect {
                        anchors.fill: parent
                        radius: Tokens.rounding.small
                        color: dayItem.chosen ? Colours.palette.m3secondaryContainer :
                            Qt.alpha(Colours.palette.m3primary, action.pressed ? 0.18 : action.containsMouse ? 0.1 : 0)
                        Behavior on color { enabled: !Motion.reduced; CAnim {} }
                        border.width: action.activeFocus ? 1 : 0
                        border.color: Colours.palette.m3primary
                    }

                    // Paint today's single marker below its own label. No full-grid texture copy.
                    Loader {
                        anchors.centerIn: parent
                        active: dayItem.model.today
                        width: dayItem.implicitHeight + (GraphicsInfo.api === GraphicsInfo.Software ? 0 : Tokens.padding.extraSmall * 2)
                        height: width
                        sourceComponent: GraphicsInfo.api === GraphicsInfo.Software ? roundMarker : sunMarker
                    }

                    MouseArea {
                        id: action
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: Tr.locale.toString(dayItem.model.date, "dddd, d MMMM yyyy")
                            + (dayItem.entries ? " · " + dayItem.entries + (dayItem.entries === 1 ? " evento" : " eventos") : "")
                        Accessible.onPressAction: if (enabled) root.chooseDay(dayItem.model.date)
                        activeFocusOnTab: dayItem.chosen || (dayItem.model.month === grid.month && dayItem.model.day === 1)
                        Keys.onReturnPressed: root.chooseDay(dayItem.model.date)
                        Keys.onSpacePressed: root.chooseDay(dayItem.model.date)
                        Keys.onPressed: event => {
                            const step = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 :
                                event.key === Qt.Key_Up ? -7 : event.key === Qt.Key_Down ? 7 : 0;
                            if (!step) return;
                            const next = new Date(dayItem.model.year, dayItem.model.month, dayItem.model.day + step);
                            const match = grid.contentItem.children.find(item => item.objectName === "calendarDay-" + LocalEvents.dateKey(next));
                            if (match) match.takeFocus();
                            event.accepted = !!match;
                        }
                        onClicked: root.chooseDay(dayItem.model.date)
                    }

                    function takeFocus(): void {
                        action.forceActiveFocus(Qt.TabFocusReason);
                    }

                    StyledRect {
                        visible: dayItem.entries > 0
                        width: 4
                        height: 4
                        radius: 2
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        color: Colours.palette.m3primary
                    }

                    StyledText {
                        id: text

                        anchors.centerIn: parent

                        horizontalAlignment: Text.AlignHCenter
                        text: grid.locale.toString(dayItem.model.day)
                        color: {
                            if (dayItem.model.today)
                                return Colours.palette.m3onPrimary;
                            if (dayItem.chosen)
                                return Colours.palette.m3onSecondaryContainer;
                            const dayOfWeek = dayItem.model.date.getDay();
                            if (dayOfWeek === 0 || dayOfWeek === 6)
                                return Colours.palette.m3tertiary;

                            return Colours.palette.m3onSurfaceVariant;
                        }
                        opacity: dayItem.model.today || dayItem.model.month === grid.month ? 1 : 0.4
                        font: Tokens.font.body.small
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus
import qs.modules.bar.components
import qs.modules.bar.popouts as BarPopouts
import qs.modules.bar.components.workspaces

ColumnLayout {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    readonly property var profile: EdgeSettings.profile(screen)
    readonly property var taskEntry: ({id: "tasks", enabled: true})
    readonly property int vPadding: Tokens.padding.large
    readonly property Item selectedItem: popouts.hasCurrent && !popouts.isDetached ? popouts.anchorItem : null

    function closeTray(): void {
        if (!Config.bar.tray.compact)
            return;

        for (let i = 0; i < repeater.count; i++) {
            const tray = (repeater.itemAt(i) as EntryWrapper)?.item as Tray;
            if (tray)
                tray.expanded = false;
        }
    }

    // Keep the pointer target stable through gaps and changes in icon size.
    function nearestIcon(column: Item, y: real): Item {
        const localY = mapToItem(column, 0, y).y;
        let best = null;
        let distance = Infinity;
        for (const icon of column.children) {
            if (!icon.visible || !icon.enabled || icon.present === false || icon.height <= 0 || !icon.width)
                continue;
            const delta = Math.abs(localY - icon.y - icon.height / 2);
            if (delta < distance) {
                best = icon;
                distance = delta;
            }
        }
        // A two-pixel dead band on each side of the midpoint prevents
        // repeated menu changes on a stationary, slightly drifting pointer.
        const current = selectedItem;
        if (best && current && current !== best && current.parent === column
            && current.visible && current.enabled && current.present !== false && current.height > 0
            && Math.abs(localY - current.y - current.height / 2) <= distance + 4)
            return current;
        return best;
    }

    function showPopout(name: string, icon: Item): void {
        if (popouts.hasCurrent && popouts.currentName === name && popouts.anchorItem === icon)
            return;
        popouts.anchorItem = icon;
        popouts.currentName = name;
        popouts.hasCurrent = true;
    }

    function showTrayMenu(icon: TrayItem): void {
        if (!icon?.modelData?.hasMenu)
            return;
        popouts.trayItem = icon.modelData;
        showPopout("traymenu", icon);
    }

    function checkPopout(y: real): void {
        if (popouts.pinnedPreview) return;
        const ch = childAt(width / 2, y) as EntryWrapper;
        const id = ch?.entryId;
        if (!ch && selectedItem) {
            // Do not close and rebuild a panel for the small gutter around
            // its source. Crossing into a different entry takes priority.
            const localY = mapToItem(selectedItem, 0, y).y;
            const margin = Math.max(4, spacing);
            if (localY >= -margin && localY < selectedItem.height + margin)
                return;
        }
        if (id !== "tray")
            closeTray();

        if (id === "tasks") {
            const icon = nearestIcon((ch.item as TaskStrip).items, y);
            if (icon && (profile.previews || selectedItem === icon)) {
                icon.preview();
                return;
            }
        } else if (id === "statusIcons") {
            const icon = nearestIcon((ch.item as StatusIcons).items, y);
            if (icon?.name && (Config.bar.popouts.statusIcons || (popouts.hasCurrent && popouts.anchorItem === icon))) {
                showPopout(icon.name, icon);
                return;
            }
        } else if (id === "tray") {
            const tray = ch.item as Tray;
            if (Config.bar.tray.compact && !tray.expanded) {
                tray.expanded = true;
            } else if (!Config.bar.tray.compact || mapToItem(tray.expandIcon, 0, y).y < 0) {
                const icon = nearestIcon(tray.layout, y) as TrayItem;
                if (icon?.modelData?.hasMenu && (Config.bar.popouts.tray || (popouts.hasCurrent && popouts.anchorItem === icon))) {
                    showTrayMenu(icon);
                    return;
                }
            }
        } else if (id === "activeWindow" && Config.bar.popouts.activeWindow && popouts.client) {
            if (profile.previews && Config.bar.activeWindow.showOnHover)
                showPopout("activewindow", ch.item);
            else if (popouts.currentName !== "activewindow")
                popouts.hasCurrent = false;
            return;
        }
        popouts.hasCurrent = false;
    }

    function handleWheel(y: real, angleDelta: point): void {
        const ch = childAt(width / 2, y) as EntryWrapper;
        if (ch?.entryId === "tasks") {
            (ch.item as TaskStrip).wheel(angleDelta.y);
            checkPopout(y);
        } else if (ch?.entryId === "workspaces") {
            // Workspace scroll
            const mon = Hypr.monitorFor(screen);
            if (!Config.bar.scrollActions.workspaces || !mon || angleDelta.y === 0)
                return;

            const specialWs = Hypr.specialWorkspaceFor(mon)?.name;
            if (specialWs)
                Hypr.toggleSpecial(specialWs);
            else if (mon.activeWorkspace && (angleDelta.y < 0 || mon.activeWorkspace.address !== "1"))
                Hypr.focusWorkspace(`r${angleDelta.y > 0 ? "-" : "+"}1`);
        } else if (y < screen.height / 2) {
            if (!Config.bar.scrollActions.volume)
                return;
            // Volume scroll on top half
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        } else if (Config.bar.scrollActions.brightness) {
            // Brightness scroll on bottom half
            const monitor = Brightness.getMonitorForScreen(screen);
            if (!monitor)
                return;
            if (angleDelta.y > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        }
    }

    readonly property real minimizedHeight: minimized.visible ? minimized.implicitHeight + vPadding + spacing : 0
    spacing: Tokens.spacing.medium

    Item {
        id: minimized
        // The per-app strip already restores minimized windows. Keep the
        // global picker as the fallback when the strip is off or cannot fit.
        visible: Hypr.minimizedCount > 0 && !root.fullscreen &&
            (!root.profile.tasks || !root.children.some(c => c.entryId === "tasks" && c.item?.capacity > 0))
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: root.vPadding
        implicitWidth: 36
        implicitHeight: 36
        Accessible.role: Accessible.Button
        Accessible.name: "Recuperar ventanas minimizadas ("+Hypr.minimizedCount+")"
        Accessible.onPressAction: Hypr.requestMinimized()
        StyledRect {
            anchors.fill: parent
            radius: height/2
            color: Colours.palette.m3secondaryContainer
        }
        MaterialIcon {
            anchors.centerIn: parent
            text: "tab_unselected"
            fontStyle: Tokens.font.icon.small
            color: Colours.palette.m3onSecondaryContainer
        }
        StateLayer {
            anchors.fill: parent
            radius: height/2
            onClicked: Hypr.requestMinimized()
        }
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: -3
            width: Math.max(17,number.implicitWidth+6)
            height: 17
            radius: height/2
            color: Colours.palette.m3primary
            StyledText {
                id: number
                anchors.centerIn: parent
                text: Hypr.minimizedCount>99 ? "99+" : String(Hypr.minimizedCount)
                color: Colours.palette.m3onPrimary
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }
    }

    Repeater {
        id: repeater

        model: ScriptModel {
            values: {
                const entries = root.Config.bar.entries.values.filter(e => e.enabled);
                if (root.profile.tasks && !entries.some(e => e.id === "tasks")) {
                    const ws = entries.findIndex(e => e.id === "workspaces");
                    const position = ws < 0 ? entries.findIndex(e => e.id === "logo") : ws;
                    entries.splice(position + 1, 0, root.taskEntry);
                }
                return entries;
            }
        }

        DelegateChooser {
            role: "id"

            DelegateChoice {
                roleValue: "spacer"
                delegate: EntryWrapper {
                    Layout.fillHeight: true
                }
            }
            DelegateChoice {
                roleValue: "logo"
                delegate: EntryWrapper {
                    OsIcon {
                        objectName: "taskbarLogo"
                        screenState: root.screenState
                    }
                }
            }
            DelegateChoice {
                roleValue: "workspaces"
                delegate: EntryWrapper {
                    Workspaces {
                        objectName: "taskbarWorkspaces"
                        implicitWidth: root.profile.width
                        screen: root.screen
                        fullscreen: root.fullscreen
                    }
                }
            }
            DelegateChoice {
                roleValue: "tasks"
                delegate: EntryWrapper {
                    TaskStrip {
                        objectName: "taskbarTasks"
                        bar: root
                        maxHeight: {
                            const entries = root.children.filter(c => c.entryId);
                            let occupied = 2 * root.vPadding + Math.max(0, entries.length - 1) * root.spacing;
                            for (const c of entries) {
                                if (c.entryId === "activeWindow") occupied += 44;
                                else if (c.entryId !== "tasks" && c.entryId !== "spacer")
                                    occupied += c.item?.nonAnimHeight ?? c.item?.implicitHeight ?? 0;
                            }
                            return Math.max(0, root.height - occupied);
                        }
                    }
                }
            }
            DelegateChoice {
                roleValue: "activeWindow"
                delegate: EntryWrapper {
                    ActiveWindow {
                        objectName: "taskbarActiveWindow"
                        bar: root
                    }
                }
            }
            DelegateChoice {
                roleValue: "tray"
                delegate: EntryWrapper {
                    Tray {
                        objectName: "taskbarTray"
                        implicitWidth: root.profile.width
                        selectedItem: root.selectedItem
                        rightSide: root.profile.right
                        onExpandedChanged: if (!expanded && root.Config.bar.tray.compact && root.popouts.currentName === "traymenu")
                            root.popouts.hasCurrent = false
                        onMenuRequested: item => {
                            if (!root.Config.bar.popouts.tray && root.selectedItem === item)
                                root.popouts.hasCurrent = false;
                            else
                                root.showTrayMenu(item);
                        }
                    }
                }
            }
            DelegateChoice {
                roleValue: "clock"
                delegate: EntryWrapper {
                    Clock {
                        objectName: "taskbarClock"
                        implicitWidth: root.profile.width
                        screenState: root.screenState
                    }
                }
            }
            DelegateChoice {
                roleValue: "statusIcons"
                delegate: EntryWrapper {
                    StatusIcons {
                        objectName: "taskbarStatusIcons"
                        implicitWidth: root.profile.width
                        selectedItem: root.selectedItem
                        rightSide: root.profile.right
                        onDetailsRequested: item => {
                            if (!root.Config.bar.popouts.statusIcons && root.selectedItem === item)
                                root.popouts.hasCurrent = false;
                            else
                                root.showPopout(item.name, item);
                        }
                    }
                }
            }
            DelegateChoice {
                roleValue: "power"
                delegate: EntryWrapper {
                    StyledRect {
                        objectName: "taskbarSystemControls"
                        implicitWidth: root.profile.width
                        implicitHeight: powerButton.implicitHeight * 2 + Tokens.spacing.extraSmall
                        radius: Tokens.rounding.full
                        color: Colours.tPalette.m3surfaceContainer

                        Item {
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            height: powerButton.implicitHeight
                            Accessible.name: "Ajustes de Aetheris"
                            Accessible.onPressAction: if (visible && enabled) WindowFactory.create()
                            Accessible.role: Accessible.Button
                            QQC.ToolTip.text: Accessible.name
                            QQC.ToolTip.visible: settingsAction.containsMouse && enabled
                            QQC.ToolTip.delay: 450
                            StateLayer {
                                id: settingsAction
                                objectName: "taskbarSettingsAction"
                                color: Colours.palette.m3primary
                                radius: Tokens.rounding.full
                                onClicked: WindowFactory.create()
                            }
                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "settings"
                                rotation: Motion.distance(settingsAction.pressed ? 45 : settingsAction.containsMouse ? 22 : 0)
                                Behavior on rotation { Anim { type: Anim.FastSpatial } }
                                color: Colours.palette.m3primary
                                fontStyle: Tokens.font.icon.builders.small.weight(Font.Medium).build()
                            }
                        }
                        StyledRect {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.45)
                            height: 1
                            color: Colours.palette.m3outlineVariant
                        }
                        Power {
                            id: powerButton
                            objectName: "taskbarPowerButton"
                            implicitWidth: root.profile.width
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            screenState: root.screenState
                        }
                    }
                }
            }
        }
    }

    component EntryWrapper: Item {
        required property var modelData
        required property int index
        default property Item item
        readonly property string entryId: modelData.id

        visible: !["tasks", "tray", "statusIcons"].includes(entryId) || implicitHeight > 0

        Layout.topMargin: index === 0 ? root.vPadding : 0
        Layout.bottomMargin: index === repeater.count - 1 ? root.vPadding : 0
        Layout.alignment: Qt.AlignHCenter

        implicitWidth: item?.implicitWidth ?? 0
        implicitHeight: item?.implicitHeight ?? 0

        children: item
    }
}

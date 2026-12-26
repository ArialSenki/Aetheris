pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Caelestia.Components
import Caelestia.Config
import Caelestia.Services
import Caelestia.State
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property Item wallpaper

    readonly property bool shouldBeActive: {
        if (!screen || !wallpaper || !Config.background.visualiser.enabled || SessionManager.locked || GameLoad.conserve || DesktopSettings.profile(screen).clean)
            return false;
        const mon = Hypr.monitorFor(screen);
        if (!mon || Hypr.hasFullscreenWindowOnWs(mon.activeWorkspace) || Hypr.hasFullscreenWindowOnWs(Hypr.specialWorkspaceFor(mon)))
            return false;
        return !Config.background.visualiser.autoHide || (mon.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true);
    }
    property real offset: shouldBeActive ? 0 : Motion.distance((screen?.height ?? 0) * 0.2)

    readonly property bool rendering: !!screen && !!wallpaper && opacity > 0
    opacity: shouldBeActive ? 1 : 0

    Loader {
        asynchronous: true
        anchors.fill: parent
        active: root.rendering && Config.background.visualiser.blur

        sourceComponent: MultiEffect {
            source: root.wallpaper
            maskSource: wrapper
            maskEnabled: true
            blurEnabled: true
            blur: 1
            blurMax: 32
            autoPaddingEnabled: false
        }
    }

    Item {
        id: wrapper

        anchors.fill: parent
        layer.enabled: root.rendering && Config.background.visualiser.blur

        Loader {
            asynchronous: true
            anchors.fill: parent
            anchors.topMargin: root.offset
            anchors.bottomMargin: -root.offset

            active: root.rendering

            sourceComponent: Item {
                ServiceRef {
                    service: Audio.cava
                }

                VisualiserBars {
                    id: bars

                    anchors.fill: parent
                    anchors.margins: Config.border.thickness
                    readonly property var rail: ShellState.componentsFor(root.screen)?.bar
                    readonly property real edge: (rail?.exclusiveZone ?? 0) + Tokens.spacing.small * Config.background.visualiser.spacing
                    anchors.leftMargin: rail?.rightSide ? Config.border.thickness : edge
                    anchors.rightMargin: rail?.rightSide ? edge : Config.border.thickness

                    values: Audio.cava.values
                    primaryColor: Qt.alpha(Colours.palette.m3primary, 0.7)
                    secondaryColor: Qt.alpha(Colours.palette.m3inversePrimary, 0.7)
                    rounding: Tokens.rounding.medium * Config.background.visualiser.rounding
                    spacing: Tokens.spacing.extraSmall * Config.background.visualiser.spacing
                    centerGap: Config.background.visualiser.centerGap
                    animationDuration: Motion.duration(Tokens.anim.durations.normal)

                    Behavior on anchors.rightMargin { Anim {} }
                    Behavior on anchors.leftMargin {
                        Anim {}
                    }
                }

                FrameAnimation {
                    running: root.rendering && !bars.settled
                    onTriggered: bars.advance(frameTime)
                }
            }
        }
    }

    Behavior on offset {
        Anim {}
    }

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}

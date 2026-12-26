import QtQuick
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    implicitWidth: Math.round(Tokens.font.body.large.pointSize * 1.2)
    implicitHeight: Math.round(Tokens.font.body.large.pointSize * 1.2)

    required property ScreenState screenState

    function toggleLauncher(): void {
        if (Config.launcher.enabled)
            screenState.launcher = !screenState.launcher;
    }

    Accessible.role: Config.launcher.enabled ? Accessible.Button : Accessible.Graphic
    Accessible.name: "Lanzador de aplicaciones"
    Accessible.onPressAction: toggleLauncher()

    StateLayer {
        id: action
        anchors.fill: undefined
        anchors.centerIn: parent
        implicitWidth: Tokens.sizes.bar.innerWidth
        implicitHeight: implicitWidth
        disabled: !Config.launcher.enabled
        radius: Tokens.rounding.full
        onClicked: root.toggleLauncher()
    }

    Loader {
        asynchronous: true
        anchors.centerIn: parent
        scale: 1 + Motion.distance(action.pressed ? -0.12 : action.containsMouse ? 0.08 : 0)
        Behavior on scale { Anim { type: Anim.FastSpatial } }
        sourceComponent: SysInfo.isDefaultLogo ? aetherisLogo : distroIcon
    }

    Component {
        id: aetherisLogo

        Logo {
            interactive: true
            activated: action.containsMouse || root.screenState.launcher
            implicitWidth: Math.round(Tokens.font.body.large.pointSize * 1.6)
            implicitHeight: Math.round(Tokens.font.body.large.pointSize * 1.6)
        }
    }

    Component {
        id: distroIcon

        ColouredIcon {
            source: SysInfo.osLogo
            implicitSize: Math.round(Tokens.font.body.large.pointSize * 1.2)
            colour: Colours.palette.m3tertiary
        }
    }
}

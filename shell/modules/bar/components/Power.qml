import QtQuick
import QtQuick.Controls as QQC
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState

    readonly property bool opened: !!screenState?.session
    implicitWidth: Tokens.sizes.bar.innerWidth
    implicitHeight: Math.max(28, icon.implicitHeight + Tokens.padding.medium)
    enabled: !!screenState && Config.session.enabled
    opacity: enabled ? 1 : 0.45

    function toggle(): void {
        if (enabled && screenState)
            screenState.session = !screenState.session;
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Opciones de sesión"
    Accessible.onPressAction: toggle()
    QQC.ToolTip.visible: powerAction.containsMouse && enabled && !opened
    QQC.ToolTip.text: Accessible.name
    QQC.ToolTip.delay: 450

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.full
        color: root.opened ? Colours.palette.m3errorContainer : "transparent"
    }

    StateLayer {
        id: powerAction
        radius: Tokens.rounding.full
        color: Colours.palette.m3error
        onClicked: root.toggle()
    }

    MaterialIcon {
        id: icon

        anchors.centerIn: parent

        text: "power_settings_new"
        scale: 1 + Motion.distance(powerAction.pressed ? -0.15 : powerAction.containsMouse ? 0.12 : 0)
        Behavior on scale { Anim { type: Anim.FastSpatial } }
        color: root.opened ? Colours.palette.m3onErrorContainer : Colours.palette.m3error
        fontStyle: Tokens.font.icon.builders.small.weight(Font.Bold).build()
    }
}

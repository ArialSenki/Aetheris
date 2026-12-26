pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Services
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus

Scope {
    id: root
    readonly property var screens: DisplayState.snapshot?.monitors ?? []
    Timer { id: identification; interval: 2600 }
    Connections {
        target: DisplayState
        function onIdentify() { if (!SessionManager.locked) identification.restart(); }
    }
    Connections {
        target: SessionManager
        function onLockRequested() { identification.stop(); }
    }
    Variants {
        model: identification.running && !SessionManager.locked
            ? Quickshell.screens.filter(s => root.screens.some(m => m.name === s.name)) : []
        PanelWindow {
            id: badge
            required property ShellScreen modelData
            screen: modelData
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "aetheris-identificar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            implicitWidth: 216
            implicitHeight: 140
            StyledRect {
                anchors.fill: parent
                color: Colours.palette.m3surfaceContainerHigh
                radius: Tokens.rounding.extraLarge
                border.color: Colours.palette.m3primary
                border.width: 2
                Column {
                    anchors.centerIn: parent
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(root.screens.findIndex(m => m.name === badge.modelData.name) + 1)
                        font: Tokens.font.headline.large
                        color: Colours.palette.m3primary
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: badge.modelData.name
                        font: Tokens.font.body.medium
                    }
                }
            }
        }
    }

}

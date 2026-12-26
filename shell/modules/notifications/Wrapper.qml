import QtQuick
import qs.components

Item {
    id: root

    required property ScreenState screenState
    required property Item sidebarPanel
    property alias osdPanel: content.osdPanel
    property alias sessionPanel: content.sessionPanel
    property alias utilitiesPanel: content.utilitiesPanel

    visible: !!screenState && height > 0
    anchors.topMargin: -5
    implicitWidth: Math.max(sidebarPanel?.width ?? 0, content.implicitWidth)
    implicitHeight: screenState ? content.implicitHeight : 0

    Content {
        id: content

        anchors.topMargin: -root.anchors.topMargin
        screenState: root.screenState
    }
}

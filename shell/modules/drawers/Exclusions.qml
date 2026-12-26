pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components.containers
import qs.services
import qs.modules.bar as Bar

Scope {
    id: root

    required property ShellScreen screen
    required property Bar.BarWrapper bar

    // Let both layer surfaces commit before reading the work area. Hover
    // only changes visibility and never triggers a resize.
    readonly property int reservation: bar.rightSide ? -bar.exclusiveZone : bar.exclusiveZone
    onReservationChanged: settled.restart()
    Component.onCompleted: settled.restart()
    Timer {
        id: settled
        interval: 260
        onTriggered: Hypr.extras.batchMessage(["eval if aetheris_reflow_pairs then aetheris_reflow_pairs() end"])
    }

    ExclusionZone {
        anchors.left: true
        exclusiveZone: root.bar.rightSide ? contentItem.Config.border.thickness : root.bar.exclusiveZone
    }

    ExclusionZone {
        anchors.top: true
    }

    ExclusionZone {
        anchors.right: true
        exclusiveZone: root.bar.rightSide ? root.bar.exclusiveZone : contentItem.Config.border.thickness
    }

    ExclusionZone {
        anchors.bottom: true
    }

    component ExclusionZone: StyledWindow {
        screen: root.screen
        name: "border-exclusion"
        exclusiveZone: contentItem.Config.border.thickness
        mask: Region {}
        implicitWidth: 1
        implicitHeight: 1
    }
}

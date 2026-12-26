pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.filedialog
import qs.services
import qs.utils

Item {
    id: root

    required property ScreenState screenState
    signal editingRequested()
    readonly property FileDialog facePicker: FileDialog {
        title: Tr.tr("Select a profile picture")
        filterLabel: Tr.tr("Image files")
        filters: Images.validImageExtensions
        onAccepted: path => {
            if (CUtils.copyFile(Qt.resolvedUrl(path), Qt.resolvedUrl(`${Paths.home}/.face`)))
                // TRANSLATORS: %1 = a file path
                Quickshell.execDetached(["notify-send", "-a", "Aetheris", "-u", "low", "-h", `STRING:image-path:${path}`, Tr.tr("Profile picture changed"), Tr.tr("Profile picture changed to %1").arg(Paths.shortenHome(path))]);
            else
                // TRANSLATORS: %1 = a file path
                Quickshell.execDetached(["notify-send", "-a", "Aetheris", "-u", "critical", Tr.tr("Unable to change profile picture"), Tr.tr("Failed to change profile picture to %1").arg(Paths.shortenHome(path))]);
        }
    }

    readonly property real nonAnimHeight: (content.item as Content)?.nonAnimHeight ?? 0
    readonly property bool shouldBeActive: !!screenState?.dashboard && Config.dashboard.enabled
        && (Config.dashboard.showDashboard || Config.dashboard.showMedia || Config.dashboard.showPerformance || Config.dashboard.showWeather)
    property real reveal: shouldBeActive ? 1 : 0
    readonly property real offsetScale: opacity <= 0 ? 1 : Motion.distance(1 - opacity)

    visible: !!screenState && reveal > 0
    anchors.topMargin: (-implicitHeight - 5) * offsetScale
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 854 // Hard coded fallback for first open
    opacity: Math.max(0, Math.min(1, reveal))

    Behavior on reveal {
        enabled: !!root.screenState && Motion.transition !== "none"
        Anim { type: root.shouldBeActive && !Motion.reduced ? Anim.DefaultSpatial : Anim.FastEffects }
    }

    Loader {
        id: content

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom

        enabled: root.shouldBeActive
        active: !!root.screenState && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            screenState: root.screenState
            facePicker: root.facePicker
            onEditingRequested: root.editingRequested()
        }
    }
}

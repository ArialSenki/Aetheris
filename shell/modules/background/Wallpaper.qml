pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import Caelestia.State
import qs.components
import qs.components.filedialog
import qs.components.widgets
import qs.services
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    property bool completed

    readonly property string localPath: DesktopSettings.profile(screen).wallpaper
    property string usablePath

    // Resolve only the saved local override. A missing file falls back to
    // the shared wallpaper without rewriting the other monitor's palette.
    function resolve(): void {
        if (!completed || checker.running) return;
        if (!localPath) { usablePath = ""; return; }
        checker.candidate = localPath;
        checker.running = true;
    }
    onLocalPathChanged: resolve()
    Component.onCompleted: { completed = true; resolve(); }
    Process {
        id: checker
        property string candidate
        command: ["/usr/bin/test","-f",candidate,"-a","-r",candidate]
        onExited: code => {
            if (candidate === root.localPath) root.usablePath = code === 0 ? candidate : "";
            else Qt.callLater(root.resolve);
        }
    }

    Loader {
        asynchronous: true
        anchors.fill: parent

        active: root.completed && !impl.source

        sourceComponent: StyledRect {
            color: Colours.palette.m3surfaceContainer

            Row {
                anchors.centerIn: parent
                spacing: Tokens.spacing.largeIncreased

                MaterialIcon {
                    text: "sentiment_stressed"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.builders.extraLarge.scale(5).build()
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Tokens.spacing.small

                    StyledText {
                        text: Tr.tr("Wallpaper missing?")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.builders.large.size(28 * 2).weight(Font.Bold).build()
                    }

                    StyledRect {
                        implicitWidth: selectWallText.implicitWidth + Tokens.padding.extraLargeIncreased
                        implicitHeight: selectWallText.implicitHeight + Tokens.padding.small

                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary

                        FileDialog {
                            id: dialog

                            title: Tr.tr("Select a wallpaper")
                            filterLabel: Tr.tr("Image files")
                            filters: Images.validImageExtensions
                            onAccepted: path => Wallpapers.setWallpaper(path)
                        }

                        StateLayer {
                            radius: parent.radius
                            color: Colours.palette.m3onPrimary
                            onClicked: dialog.open()
                        }

                        StyledText {
                            id: selectWallText

                            anchors.centerIn: parent

                            text: Tr.tr("Set it now!")
                            color: Colours.palette.m3onPrimary
                            font: Tokens.font.body.large
                        }
                    }
                }
            }
        }
    }

    WallpaperImpl {
        id: impl
        source: root.usablePath || Wallpapers.current

        anchors.fill: parent
        playing: {
            if (!root.visible || SessionManager.locked || GameLoad.conserve)
                return false;

            const mon = Hypr.monitorFor(root.screen);
            return !Hypr.hasFullscreenWindowOnWs(mon?.activeWorkspace) && !Hypr.hasFullscreenWindowOnWs(Hypr.specialWorkspaceFor(mon));
        }
    }
}

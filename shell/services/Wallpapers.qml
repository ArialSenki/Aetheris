pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Models
import qs.services
import qs.utils

Searcher {
    id: root

    readonly property string currentNamePath: `${Paths.state}/wallpaper/path.txt`
    readonly property list<string> smartArg: GlobalConfig.services.smartScheme ? [] : ["--no-smart"]
    readonly property string fallback: Quickshell.shellPath("assets/wallpaper.webp")

    property bool showPreview: false
    readonly property string current: showPreview ? previewPath : actualCurrent
    property string previewPath
    property string actualCurrent
    property bool previewColourLock
    property string palettePath

    function getCategoryFor(w: FileSystemEntry): string {
        let category = w.parentDir.slice(Paths.wallsdir.length + 1);
        if (category.includes("/"))
            category = category.slice(0, category.indexOf("/"));
        return category;
    }

    function setRandom(): void {
        Quickshell.execDetached(["aetheris", "wallpaper", "-r", ...smartArg]);
    }

    function setWallpaper(path: string): void {
        actualCurrent = path;
        Quickshell.execDetached(["aetheris", "wallpaper", "-f", path, ...smartArg]);
    }

    function preview(path: string): void {
        if (!path)
            return;
        previewPath = path;
        showPreview = true;
        previewColourLock = false;
        requestPreviewColours();
    }

    function requestPreviewColours(): void {
        if (!showPreview || Colours.scheme !== "dynamic" || getPreviewColoursProc.running)
            return;
        getPreviewColoursProc.requestPath = previewPath;
        getPreviewColoursProc.running = true;
    }

    function stopPreview(): void {
        showPreview = false;
        if (!previewColourLock)
            Colours.showPreview = false;
    }

    onPreviewColourLockChanged: {
        if (!previewColourLock && !showPreview)
            Colours.showPreview = false;
    }

    // A failed wallpaper command must not leave the temporary palette in use.
    Timer {
        interval: 6000
        running: root.previewColourLock
        onTriggered: root.previewColourLock = false
    }

    list: wallpapers.entries
    key: "relativePath"
    useFuzzy: GlobalConfig.launcher.useFuzzy.wallpapers
    extraOpts: useFuzzy ? ({}) : ({
            forward: false
        })

    IpcHandler {
        function get(): string {
            return root.actualCurrent;
        }

        function set(path: string): void {
            root.setWallpaper(path);
        }

        function list(): string {
            return root.list.map(w => w.path).join("\n");
        }

        target: "wallpaper"
    }

    FileView {
        path: root.currentNamePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let wall = text().trim();
            if (!wall) {
                wall = root.fallback;
                Quickshell.execDetached(["aetheris", "wallpaper", "-f", root.fallback, ...root.smartArg]);
            }
            root.actualCurrent = wall;
            root.previewColourLock = false;
        }
        onLoadFailed: {
            root.actualCurrent = root.fallback;
            root.previewColourLock = false;
            Quickshell.execDetached(["aetheris", "wallpaper", "-f", root.fallback, ...root.smartArg]);
        }
    }

    FileSystemModel {
        id: wallpapers

        recursive: true
        path: Paths.wallsdir
        filter: FileSystemModel.Images | FileSystemModel.Videos
    }

    Process {
        id: getPreviewColoursProc

        property string requestPath
        command: ["aetheris", "wallpaper", "-p", requestPath, ...root.smartArg]
        onExited: {
            // Coalesce rapid navigation while the decoder is already busy.
            if (root.showPreview && requestPath !== root.previewPath)
                Qt.callLater(root.requestPreviewColours);
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.showPreview || Colours.scheme !== "dynamic" || getPreviewColoursProc.requestPath !== root.previewPath)
                    return;
                try {
                    const result = JSON.parse(text);
                    if (!result?.colours?.primary || !result?.colours?.surface)
                        throw Error();
                    Colours.load(text, true);
                    root.palettePath = root.previewPath;
                    Colours.showPreview = true;
                } catch (_) {
                    root.palettePath = "";
                    Colours.showPreview = false;
                }
            }
        }
    }
}

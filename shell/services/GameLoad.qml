pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.State

// Keep the low-memory path throughout the game's lifetime, including Alt+Tab.
// No polling the GPU, requesting focus, toggling game mode or editing Hyprland.
Singleton {
    id: root
    function game(info) {
        if (!info || info.mapped === false) return false;
        const tags = Array.isArray(info.tags) ? info.tags : [];
        if (tags.some(t => /^(aetheris-mo2(-dialog)?|aetheris-dialog|xwl_popup)\*?$/.test(t))) return false;
        if (info.contentType === "game" || info.class === "gamescope") return true;
        if (/^(Mod Organizer|MO2 Revamped)/i.test(info.title ?? "")) return false;
        const steam = /^steam_app_(\d+|default)$/.test(info.class ?? "");
        const tagged = tags.includes("game*") || tags.includes("game");
        if (!steam && !tagged) return false;
        const size = info.size ?? [];
        return (info.fullscreen ?? 0) > 0 || (size[0] >= 640 && size[1] >= 360);
    }

    readonly property bool detected: Hypr.toplevels.values.some(t => game(t?.lastIpcObject))
    readonly property bool conserve: RuntimeState.gameMode || detected || grace.running
    onDetectedChanged: {
        if (detected) grace.stop();
        else grace.restart();
    }
    Timer { id: grace; interval: 4000 }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Services
import Caelestia.State
import qs.utils

Singleton {
    id: root

    // Durations from Tokens.anim.durations already include the global scale.
    // ms() accepts source milliseconds. Only use these helpers for visual effects.
    readonly property real scale: GlobalConfig.appearance.anim.durations.scale
    readonly property string profile: savedProfile || (scale === 1 ? "natural" : "custom")
    readonly property string label: ({natural: "Natural", fluid: "Fluida", instant: "Instantánea", custom: "Personalizada"})[profile]
    readonly property bool instant: !SessionManager.locked && profile === "instant"
    readonly property bool gameReduced: !SessionManager.locked && reduceInGames && RuntimeState.gameMode
    readonly property string transition: SessionManager.locked ? "slide" : preferredTransition === "none" ? "none"
                                         : gameReduced || travel === 0 ? "fade" : preferredTransition
    readonly property string preferredTransition: profile === "instant" ? "none" : profile === "custom" ? customTransition : "slide"
    readonly property real travel: profile === "custom" ? customTravel : profile === "fluid" ? 0.65 : 1
    readonly property bool reduced: !SessionManager.locked && (transition !== "slide" || travel === 0)
    readonly property bool smooth: !SessionManager.locked && (reduced || profile === "fluid" || (profile === "custom" && !customSpring))

    property bool ready
    property string error
    property string savedProfile
    property real customScale: 1
    property real customTravel: 1
    property string customTransition: "slide"
    property bool customSpring: true
    property bool reduceInGames: true

    function duration(scaled: real): int {
        if (instant)
            return 1; // Keep completion callbacks and sequential animations asynchronous.
        if (gameReduced)
            return Math.max(1, Math.min(90, Math.round(scaled * 0.55)));
        return Math.max(1, Math.round(scaled));
    }

    function ms(base: real): int {
        return duration(base * scale);
    }

    function distance(base: real): real {
        return SessionManager.locked ? base : reduced ? 0 : base * travel;
    }

    function select(name: string): void {
        if (!ready || !["natural", "fluid", "instant", "custom"].includes(name))
            return;
        if (profile === "custom")
            customScale = scale;
        savedProfile = name;
        // Never set the shared token to zero. Lock, timers and looping indicators
        // still need valid durations, including in the instant profile.
        GlobalConfig.appearance.anim.durations.scale = name === "custom" ? customScale : name === "fluid" ? 0.7 : 1;
        save();
    }

    function setScale(value: real): void {
        if (!ready || profile !== "custom" || !Number.isFinite(value))
            return;
        savedProfile = "custom";
        customScale = Math.max(0.5, Math.min(1.5, value));
        GlobalConfig.appearance.anim.durations.scale = customScale;
        save();
    }

    function reset(): void {
        savedProfile = "natural";
        customScale = 1;
        customTravel = 1;
        customTransition = "slide";
        customSpring = true;
        reduceInGames = true;
        GlobalConfig.appearance.anim.durations.scale = 1;
        save();
    }

    function save(): void {
        if (!ready)
            return;
        store.setText(JSON.stringify({
            version: 1, profile, customScale, customTravel, customTransition, customSpring, reduceInGames
        }) + "\n");
    }

    function load(text: string): void {
        try {
            const data = JSON.parse(text);
            if (data.version !== 1 || !["natural", "fluid", "instant", "custom"].includes(data.profile)
                || !Number.isFinite(data.customScale) || data.customScale <= 0 || data.customScale > 10
                || !Number.isFinite(data.customTravel) || data.customTravel < 0 || data.customTravel > 1
                || !["slide", "fade", "none"].includes(data.customTransition)
                || typeof data.customSpring !== "boolean" || typeof data.reduceInGames !== "boolean")
                throw Error();
            customScale = data.customScale;
            customTravel = data.customTravel;
            customTransition = data.customTransition;
            customSpring = data.customSpring;
            reduceInGames = data.reduceInGames;
            savedProfile = data.profile;
            error = "";
        } catch (_) {
            error = "No se pudieron leer las preferencias. Puedes restablecer las animaciones.";
        }
        ready = true;
    }

    FileView {
        id: store
        path: Paths.config + "/motion.json"
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.load(text())
        onLoadFailed: reason => {
            if (reason !== FileViewError.FileNotFound)
                root.error = "No se pudieron leer las preferencias de animación.";
            else {
                root.savedProfile = "";
                root.customScale = root.scale;
                root.customTravel = 1;
                root.customTransition = "slide";
                root.customSpring = true;
                root.reduceInGames = true;
                root.error = "";
            }
            root.ready = true;
        }
        onSaved: root.error = ""
        onSaveFailed: root.error = "No se pudieron guardar las preferencias de animación."
    }
}

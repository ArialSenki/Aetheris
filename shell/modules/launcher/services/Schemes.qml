pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.utils
import qs.modules.launcher

Searcher {
    id: root

    readonly property string currentScheme: Colours.scheme + " " + Colours.flavour
    property string currentVariant
    readonly property string paletteKey: [Colours.currentLight, currentVariant, Wallpapers.actualCurrent, Colours.flavour].join("|")
    readonly property bool loading: getSchemes.running
    property string loadedKey
    property string error

    function transformSearch(search: string): string {
        return search.slice((GlobalConfig.launcher.actionPrefix + "scheme ").length)
            .toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim();
    }

    function decode(text: string): var {
        const choices = [];
        for (const [name, flavours] of Object.entries(JSON.parse(text))) {
            if (!name || !flavours || typeof flavours !== "object")
                continue;
            const label = name === "caelestia" ? "Aetheris" : name === "dynamic" ? "Del fondo"
                : name.charAt(0).toUpperCase() + name.slice(1);
            for (const [flavour, colours] of Object.entries(flavours)) {
                if (!flavour || !colours || ![colours.primary, colours.surface, colours.outline].every(c => /^[0-9a-f]{6}$/i.test(c)))
                    continue;
                const suffix = ({default: "Predeterminado", soft: "Suave", medium: "Medio", hard: "Intenso"})[flavour]
                    ?? flavour.charAt(0).toUpperCase() + flavour.slice(1);
                choices.push({ name, flavour, colours, label, suffix });
            }
        }
        return choices.sort((a, b) => (a.label + a.suffix).localeCompare(b.label + b.suffix));
    }

    function reload(): void {
        if (loading || (loadedKey === paletteKey && list.length))
            return;
        error = "";
        getSchemes.requested = paletteKey;
        getSchemes.running = true;
    }

    list: schemes.instances
    useFuzzy: GlobalConfig.launcher.useFuzzy.schemes
    key: "keywords"

    Variants {
        id: schemes
        Scheme {}
    }

    // The palette file is already maintained by the CLI. Read only the extra
    // field not exposed by Colours, avoiding a subprocess on each visit.
    FileView {
        path: Paths.state + "/scheme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.currentVariant = JSON.parse(text()).variant ?? "";
            } catch (_) {
                root.currentVariant = "";
            }
        }
    }

    Process {
        id: getSchemes
        property string requested
        command: ["aetheris", "scheme", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const choices = root.decode(text);
                    if (!choices.length)
                        throw Error();
                    schemes.model = choices;
                    root.loadedKey = getSchemes.requested;
                } catch (_) {
                    root.error = "No se pudieron cargar los temas. Vuelve a abrir la sección.";
                }
            }
        }
    }

    component Scheme: QtObject {
        required property var modelData
        readonly property string name: modelData.name
        readonly property string flavour: modelData.flavour
        readonly property string label: modelData.label
        readonly property string suffix: modelData.suffix
        readonly property string keywords: [label, suffix, name, flavour, name === "dynamic" ? "dinamico fondo" : ""].join(" ")
        readonly property var colours: modelData.colours
        readonly property bool selected: name + " " + flavour === root.currentScheme

        function onClicked(list: AppList): void {
            if (!list?.enabled || !list.screenState?.launcher || list.displayText !== list.search.text || !Actions.supports("scheme"))
                return;
            list.screenState.launcher = false;
            if (!selected)
                Quickshell.execDetached(["aetheris", "scheme", "set", "--notify", "-n", name, "-f", flavour]);
        }
    }
}

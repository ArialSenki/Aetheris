pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.services
import qs.utils
import qs.modules.launcher
import qs.modules.nexus

Searcher {
    id: root

    // Categories, typed shortcuts and the actions list must honour the same switches.
    readonly property var shortcuts: ({
        calc: ["calculadora", "calcular", "operaciones"],
        scheme: ["tema", "temas", "paleta", "paletas", "colores", "esquema"],
        wallpaper: ["fondo", "fondos", "fondo de pantalla"],
        variant: ["variante", "variantes", "material", "material you"]
    })
    readonly property var configured: GlobalConfig.launcher.actions.values.filter(a => {
        if (!a.enabled || (a.dangerous && !GlobalConfig.launcher.enableDangerousActions) || !a.command[0]?.trim())
            return false;
        if (a.command[0] === "autocomplete")
            return a.command.length === 2 && Array.isArray(shortcuts[a.command[1]]);
        if (a.command[0] === "setMode")
            return a.command.length === 2 && ["light", "dark"].includes(a.command[1])
                && (!singleMode || singleMode === a.command[1]);
        return true;
    })
    readonly property string paletteKey: Colours.scheme + "/" + Colours.flavour
    property string singleMode
    onPaletteKeyChanged: {
        singleMode = "";
        modeDelay.restart();
    }

    function supports(name: string): bool {
        return !!GlobalConfig.launcher.actionPrefix &&
            configured.some(a => a.command[0] === "autocomplete" && a.command[1] === name);
    }

    function transformSearch(search: string): string {
        return search.slice(GlobalConfig.launcher.actionPrefix.length).trim();
    }

    // Exact commands (including the original CLI names) outrank related settings.
    function matches(text: string): var {
        const input = PageRegistry.clean(transformSearch(text));
        if (!input)
            return [...list];
        const exact = [];
        const direct = [];
        for (const action of list) {
            if (action.aliases.includes(input))
                exact.push(action);
            else if (action.aliases.some(a => a.startsWith(input)))
                direct.push(action);
        }
        const section = input.replace(/^(ajustes|preferencias|configuracion|settings) (?:de |del )?/, "");
        const pages = PageRegistry.search(section)
            .map(i => list.find(a => a.settingsPage === i && !a.settingsSubPage)).filter(Boolean);
        if (section !== input)
            for (const action of list)
                if (action.settingsSubPage && action.aliases.includes(section))
                    exact.push(action);
        return [...new Set([...exact, ...direct, ...pages, ...query(text)])];
    }

    list: variants.instances
    key: "name"
    useFuzzy: GlobalConfig.launcher.useFuzzy.actions

    // A destructive command needs a second, deliberate activation in the same view.
    property QtObject pendingAction
    property AppList requestingList
    function cancelConfirmation(): void {
        confirmation.stop();
        pendingAction = null;
        requestingList = null;
    }
    Timer {
        id: confirmation
        interval: 4000
        onTriggered: root.cancelConfirmation()
    }
    Connections {
        target: root.requestingList
        function onEnabledChanged(): void { root.cancelConfirmation(); }
        function onDisplayTextChanged(): void { root.cancelConfirmation(); }
        function onCurrentIndexChanged(): void { root.cancelConfirmation(); }
    }

    Timer {
        id: modeDelay
        interval: 100
        onTriggered: {
            if (!root.paletteKey || root.paletteKey === "/" || Colours.scheme === "dynamic")
                return;
            if (modes.running) {
                restart();
                return;
            }
            modes.requested = root.paletteKey;
            modes.running = true;
        }
    }

    Process {
        id: modes
        property string requested
        command: ["aetheris", "scheme", "list", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (modes.requested === root.paletteKey)
                    root.singleMode = ["light", "dark"].includes(text.trim()) ? text.trim() : "";
            }
        }
    }

    Variants {
        id: variants

        model: {
            const configured = root.configured;
            if (!configured.some(a => a.command.join(" ") === "aetheris shell nexus open"))
                return configured;
            const pages = PageRegistry.order.filter(idx => idx !== 5).map(idx => {
                const page = PageRegistry.pages[idx];
                return { pageIndex: idx, name: page.label, description: page.description, icon: page.icon };
            });
            pages.push({pageIndex: 7, subPageIndex: 3, name: "Menú Inicio",
                description: "Pestañas, accesos y opciones de búsqueda", icon: "dashboard_customize"});
            return [...configured, ...pages];
        }

        Action {}
    }

    component Action: QtObject {
        id: action
        required property var modelData
        readonly property int settingsPage: modelData.pageIndex ?? -1
        readonly property int settingsSubPage: modelData.subPageIndex ?? 0
        readonly property string name: settingsPage >= 0 ? modelData.name : modelData.name ? Tr.trMarked(modelData.name) : Tr.trCtx("Unnamed", "launcher action with no name")
        readonly property string desc: settingsPage >= 0 ? modelData.description : modelData.description ? Tr.trMarked(modelData.description) : Tr.trCtx("No description", "launcher action with no description")
        readonly property string icon: modelData.icon || "help_outline"
        readonly property list<string> command: modelData.command ?? []
        readonly property bool enabled: modelData.enabled ?? true
        readonly property bool dangerous: modelData.dangerous ?? false
        readonly property bool confirming: root.pendingAction === action
        readonly property string shortcut: command[0] === "autocomplete" ? GlobalConfig.launcher.actionPrefix + command[1] : ""
        readonly property bool settings: command.join(" ") === "aetheris shell nexus open"
        readonly property bool selected: command[0] === "setMode" && (command[1] === "light") === Colours.currentLight
        readonly property var aliases: {
            const names = [name];
            if (settingsSubPage)
                names.push("inicio", "lanzador", "pestañas", "menu de inicio", "personalizar inicio");
            else if (command[0] === "autocomplete")
                names.push(command[1], ...(root.shortcuts[command[1]] ?? []));
            else if (command[0] === "setMode")
                names.push(command[1], "modo " + name);
            else if (settings)
                names.push("settings", "configuración", "preferencias");
            else if (command.join(" ") === "aetheris wallpaper -r")
                names.push("azar", "fondo aleatorio", "random");
            else if (command.join(" ") === "loginctl lock-session")
                names.push("lock", "bloqueo de pantalla");
            else if (command[0] === "suspendThenHibernate")
                names.push("sleep", "suspend", "suspender e hibernar");
            else if (command[0] === "poweroff")
                names.push("shutdown", "poweroff");
            else if (["logout", "reboot"].includes(command[0]))
                names.push(command[0]);
            return names.map(n => PageRegistry.clean(n));
        }

        function onClicked(list: AppList): void {
            if (!enabled || !list?.enabled || !list.screenState?.launcher || list.displayText !== list.search.text
                    || !root.list.includes(action) || (dangerous && !GlobalConfig.launcher.enableDangerousActions))
                return;
            if (dangerous && (!confirming || root.requestingList !== list)) {
                root.pendingAction = action;
                root.requestingList = list;
                confirmation.restart();
                return;
            }
            root.cancelConfirmation();
            if (settings || settingsPage >= 0) {
                const screen = list.screenState.modelData;
                list.screenState.launcher = false;
                WindowFactory.create(null, {initialPage: settings ? 5 : settingsPage, initialSubPage: settingsSubPage, screen});
                return;
            }
            if (!command.length)
                return;
            if (command[0] === "autocomplete") {
                if (!root.supports(command[1]))
                    return;
                const input = list.search;
                input.text = shortcut + " ";
                input.cursorPosition = input.text.length;
                input.forceActiveFocus();
                return;
            }
            list.screenState.launcher = false;
            if (command[0] === "setMode") {
                if (!selected)
                    Colours.setMode(command[1]);
            } else if (command.join(" ") === "aetheris wallpaper -r") {
                Wallpapers.setRandom();
            } else if (!SessionManager.exec(command)) {
                Quickshell.execDetached(command);
            }
        }
    }
}

pragma Singleton

import Quickshell
import Caelestia.Config
import qs.services

Singleton {
    readonly property string prefix: GlobalConfig.launcher.actionPrefix
    readonly property var catalog: [
        { id: "apps", name: "Aplicaciones", icon: "apps", query: "" },
        { id: "actions", name: "Acciones", icon: "bolt", query: prefix },
        { id: "calc", name: "Calculadora", icon: "calculate", query: prefix + "calc " },
        { id: "wallpaper", name: "Fondos", icon: "wallpaper", query: prefix + "wallpaper " },
        { id: "scheme", name: "Temas", icon: "palette", query: prefix + "scheme " },
        { id: "variant", name: "Variantes", icon: "colors", query: prefix + "variant " }
    ]
    readonly property var available: catalog.filter(tab => tab.id === "apps" ||
        (!!prefix && (tab.id === "actions" || Actions.supports(tab.id))))
    readonly property var shown: [catalog[0], ...StartMenu.options.tabs.map(id => available.find(t => t.id === id)).filter(Boolean)]

    function resolve(text: string): string {
        if (!prefix || !text.startsWith(prefix)) return "apps";
        // Visibility controls shortcuts only. Disabled commands have no route.
        return available.find(t => t.id !== "apps" && t.id !== "actions" && text.startsWith(t.query))?.id ?? "actions";
    }
}

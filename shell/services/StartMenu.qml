pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.utils

// The launcher and the application library share exactly one list of desktop
// IDs. Never copy commands into preferences, touch .desktop files or uninstall.
Singleton {
    id: root
    readonly property var optionalTabs: ["actions", "calc", "wallpaper", "scheme", "variant"]
    readonly property var defaults: ({ home:true, suggestions:true, rows:1, alphabetical:false, descriptions:true, tabs:["actions","calc","wallpaper"] })
    property var options: defaults
    property string issue
    property bool writable: false
    property bool changed: false
    readonly property var favourites: GlobalConfig.launcher.favouriteApps
    readonly property var hidden: GlobalConfig.launcher.hiddenApps
    readonly property var aliases: ({
        "thunar": "archivos carpetas explorador",
        "foot": "terminal consola",
        "brave-browser": "navegador internet web",
        "brave-origin": "navegador internet web",
        "caelestia-ajustes": "ajustes de aetheris configuracion preferencias",
        "steam": "juegos"
    })
    readonly property var library: DesktopEntries.applications.values.filter(a => a && a.id && a.name)
        .map(a => ({ app:a, terms:normalize([a.name,a.genericName,a.id,a.comment,aliases[a.id.toLowerCase()],...(a.keywords || [])].join(" ")) }))
        .sort((a,b) => a.app.name.localeCompare(b.app.name))
    readonly property var visibleApps: library.filter(row => row.app && !isHidden(row.app))
    readonly property var hiddenApps: library.filter(row => row.app && isHidden(row.app))
    readonly property var pins: {
        const ids = [...favourites];
        if (!ids.length) return [];
        const pinned = visibleApps.map(row => row.app).filter(app => isPinned(app));
        const rank = a => ids.indexOf(a.id) < 0 ? ids.length : ids.indexOf(a.id);
        return pinned.sort((a,b) => rank(a) - rank(b));
    }
    function normalize(text: string): string {
        return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"").trim();
    }
    function findApps(query, source) {
        const words = normalize(query).split(/\s+/).filter(Boolean);
        return source.filter(row => row.app && words.every(w => row.terms.includes(w))).map(row => row.app);
    }
    function matches(ruleList, app) {
        return !!app?.id && Strings.testRegexList(ruleList, app.id);
    }
    function managed(ruleList, app) {
        return matches(ruleList.filter(f => f.startsWith("^") && f.endsWith("$")), app);
    }
    function isPinned(app) { return matches(favourites, app); }
    function isHidden(app) { return matches(hidden, app); }
    function togglePin(app) {
        if (!app?.id || isHidden(app) || managed(favourites, app)) return false;
        const id = app.id;
        GlobalConfig.launcher.favouriteApps = isPinned(app) ? favourites.filter(f => f !== id) : [...favourites,id];
        return true;
    }
    function toggleHidden(app) {
        if (!app?.id || managed(hidden, app)) return false;
        const id = app.id;
        // A hidden pin keeps its position for the day it is shown again.
        GlobalConfig.launcher.hiddenApps = isHidden(app) ? hidden.filter(f => f !== id) : [...hidden,id];
        return true;
    }
    function movePin(app, target) {
        if (!app || !target || app.id === target.id || managed(favourites, app) || managed(favourites, target)) return false;
        const next = [...favourites];
        const from = next.indexOf(app.id), to = next.indexOf(target.id);
        if (from < 0 || to < 0) return false;
        next.splice(to,0,next.splice(from,1)[0]);
        GlobalConfig.launcher.favouriteApps = next;
        return true;
    }
    function cleanTabs(ids) {
        return Array.isArray(ids) ? [...new Set(ids.filter(id => optionalTabs.includes(id)))] : defaults.tabs;
    }
    function toggleTab(id) {
        const ids = options.tabs;
        if (optionalTabs.includes(id))
            setOption("tabs", ids.includes(id) ? ids.filter(key => key !== id) : ids.concat(id));
    }
    function moveTab(id, direction) {
        const ids = [...options.tabs];
        const from = ids.indexOf(id);
        const to = from + direction;
        if (from < 0 || to < 0 || to >= ids.length) return;
        ids.splice(to, 0, ids.splice(from,1)[0]);
        setOption("tabs",ids);
    }
    function setOption(key: string, value: var) {
        if (key === "tabs") {
            value = cleanTabs(value);
            if (value.join() === options.tabs.join()) return;
        }
        if (!writable || typeof defaults[key] !== typeof value || (key === "rows" && ![1,2].includes(value))) return;
        const updated = Object.assign({},options);
        updated[key] = value;
        if (options[key] === value) return;
        options = updated;
        changed = true;
        storage.setText(JSON.stringify(options,null,2) + "\n");
    }
    FileView {
        id: storage
        path: Paths.config + "/launcher.json"
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: if (!root.changed) reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (!data || typeof data !== "object" || Array.isArray(data)) throw Error();
                const preferences = Object.assign({},data);
                for (const key of Object.keys(root.defaults))
                    if (typeof data[key] !== typeof root.defaults[key]) preferences[key] = root.defaults[key];
                preferences.tabs = root.cleanTabs(data.tabs);
                if (![1,2].includes(preferences.rows)) preferences.rows = 1;
                if (!root.changed) root.options = preferences;
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "No se pudo leer launcher.json. Se conserva el archivo.";
            }
        }
        onLoadFailed: err => {
            root.writable = err === FileViewError.FileNotFound;
            if (!root.writable) root.issue = "No se pudo leer la configuración del menú Inicio.";
        }
        onSaveFailed: {
            root.changed = false;
            root.issue = "No se pudo guardar la configuración del menú Inicio.";
        }
        onSaved: { root.changed = false; root.issue = ""; }
    }
}

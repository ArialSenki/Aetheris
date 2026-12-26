pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.utils

// Overrides are sparse and keyed by connector, never by screen index.
// A disconnected output keeps its settings. Missing keys inherit global values.
Singleton {
    id: root
    property var profiles: ({})
    property bool writable: false
    property string issue
    property bool saving: false
    property bool pending: false
    readonly property var limits: ({ width:[36,60], opacity:[0.65,1], delay:[40,400] })
    readonly property var defaults: ({
        right:false, tasks:true, width:TokenConfig.sizes.bar.innerWidth, opacity:1,
        persistent:GlobalConfig.bar.persistent, hover:GlobalConfig.bar.showOnHover,
        delay:80, previews:true, guard:true, edges:true
    })

    function validKey(name) {
        return typeof name === "string" && name.length > 0 && name.length <= 160
            && !["__proto__", "constructor", "prototype"].includes(name);
    }
    function clean(data) {
        const result = {};
        for (const key of Object.keys(defaults)) {
            const v = data?.[key];
            if (typeof v !== typeof defaults[key]) continue;
            const range = limits[key];
            if (range && (!Number.isFinite(v) || v < range[0] || v > range[1])) continue;
            result[key] = range && key !== "opacity" ? Math.round(v) : v;
        }
        return result;
    }
    function profile(screen) {
        const name = screen?.name;
        const baseline = Object.assign({}, defaults);
        if (name && name !== "*" && Quickshell.screens.some(s => s?.name === name)) {
            const bar = GlobalConfig.forScreen(name).bar;
            baseline.width = TokenConfig.forScreen(name).sizes.bar.innerWidth;
            baseline.persistent = bar.persistent;
            baseline.hover = bar.showOnHover;
        }
        return Object.assign(baseline, clean(profiles["*"]), clean(profiles[name]));
    }
    function set(name, key, value) {
        if (!writable || !validKey(name)) return;
        const row = clean(profiles[name]);
        if (row[key] === value) return;
        row[key] = value;
        if (clean(row)[key] !== value) return;
        const next = Object.assign({}, profiles);
        next[name] = row;
        profiles = next;
        flush();
    }
    function reset(name) {
        if (!writable || !validKey(name) || !profiles[name]) return;
        const next = Object.assign({}, profiles);
        delete next[name];
        profiles = next;
        flush();
    }
    function flush() {
        if (saving) { pending = true; return; }
        saving = true;
        Qt.callLater(writePreferences);
    }
    function writePreferences() {
        pending = false;
        storage.setText(JSON.stringify(profiles, null, 2) + "\n");
    }
    FileView {
        id: storage
        path: Paths.config + "/edges.json"
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            if (root.saving) return;
            try {
                const data = JSON.parse(text());
                if (!data || typeof data !== "object" || Array.isArray(data)) throw Error();
                root.profiles = data;
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "No se pudo leer edges.json. Se conserva el archivo.";
            }
        }
        onLoadFailed: error => {
            if (root.saving) return;
            root.writable = error === FileViewError.FileNotFound;
            if (root.writable) root.profiles = {};
            root.issue = root.writable ? "" : "No se pudo leer la configuración de los bordes.";
        }
        onSaveFailed: {
            root.saving = false;
            root.pending = false;
            root.issue = "No se han guardado los cambios de la barra.";
        }
        onSaved: {
            root.saving = false;
            root.issue = "";
            if (root.pending) { root.pending = false; root.flush(); }
        }
    }
}

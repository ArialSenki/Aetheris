pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property var defaults: ({ enabled: false, fps: 30, delay: 800, selector: 215 })
    readonly property var limits: ({ fps: [10,120], delay: [0,5000], selector: [100,500] })
    property var values: defaults
    property bool writable: false
    property string issue
    property bool saving: false
    property bool pending: false
    property var status: null

    function valid(key, value) {
        const bounds = limits[key];
        return key === "enabled" ? typeof value === "boolean" :
            !!bounds && Number.isInteger(value) && value >= bounds[0] && value <= bounds[1];
    }
    function set(key, value) {
        if (!writable || !valid(key, value) || values[key] === value) return;
        const next = Object.assign({}, values);
        next[key] = value;
        values = next;
        flush();
    }
    function flush() {
        if (saving) { pending = true; return; }
        saving = true;
        Qt.callLater(writePreferences);
    }
    function writePreferences() {
        pending = false;
        storage.setText(JSON.stringify(values, null, 2) + "\n");
    }
    FileView {
        id: storage
        path: Quickshell.env("HOME") + "/.config/aetheris/ventanas-extra.json"
        atomicWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            if (root.saving) return;
            try {
                const data = JSON.parse(text());
                if (!data || typeof data !== "object" || Array.isArray(data)) throw Error();
                const next = Object.assign({}, root.defaults, data);
                for (const key of Object.keys(root.defaults))
                    if (!root.valid(key, next[key])) throw Error();
                root.values = next;
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "Revisa ventanas-extra.json. Se conserva el archivo.";
            }
        }
        onLoadFailed: error => {
            if (root.saving) return;
            root.writable = error === FileViewError.FileNotFound;
            if (root.writable) root.values = root.defaults;
            root.issue = root.writable ? "" : "No se pudieron leer las preferencias.";
        }
        onSaved: {
            root.saving = false;
            root.issue = "";
            if (root.pending) { root.pending = false; root.flush(); }
        }
        onSaveFailed: {
            root.saving = root.pending = false;
            root.issue = "No se han guardado los cambios.";
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/aetheris/limites/estado.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.status = JSON.parse(text()); }
            catch (_) { root.status = null; }
        }
        onLoadFailed: root.status = null
    }
}

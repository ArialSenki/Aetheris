pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services
import qs.utils

// A desktop entry ID is the entire launch contract. Titles, arguments,
// window addresses and commands never enter the stored pin list.
Singleton {
    id: root

    property var ids: []
    property string issue
    property bool writable: false
    property bool saving: false
    property bool again: false

    readonly property var applications: {
        const index = new Map();
        for (const app of DesktopEntries.applications.values) {
            if (!app?.id || !app.name || StartMenu.isHidden(app)) continue;
            index.set(app.id, app);
        }
        return index;
    }
    readonly property var visibleIds: ids.filter(id => applications.has(id))

    function resolve(appClass: string, organizer: bool): var {
        if (!appClass) return null;
        if (organizer) {
            const id = appClass === "steam_app_489830" ? "mo2-revamped-Skyrim-SE" :
                       appClass === "steam_app_22380" ? "mo2-revamped-New-Vegas" : "";
            return applications.get(id) ?? null;
        }
        if (appClass === "org.quickshell") return null;
        const id = DesktopEntries.heuristicLookup(appClass)?.id;
        return applications.get(id) ?? applications.get(appClass.toLowerCase()) ?? null;
    }
    function valid(list) {
        return Array.isArray(list) && list.every(id => typeof id === "string" && id.length > 0 &&
            id.length < 512 && !/[/\x00-\x1f]/.test(id));
    }
    function toggle(id) {
        if (!writable || !applications.has(id) || !valid([id])) return;
        ids = ids.includes(id) ? ids.filter(item => item !== id) : ids.concat(id);
        save();
    }
    function move(id, step) {
        const visible = visibleIds;
        const position = visible.indexOf(id);
        const destination = position + step;
        if (!writable || position < 0 || !Number.isInteger(step) || !step || destination < 0 || destination >= visible.length)
            return;
        const updated = ids.slice();
        const to = ids.indexOf(visible[destination]);
        updated.splice(to, 0, updated.splice(updated.indexOf(id), 1)[0]);
        ids = updated;
        save();
    }
    function save() {
        if (saving) {
            again = true;
            return;
        }
        saving = true;
        file.setText(JSON.stringify(ids, null, 2) + "\n");
    }
    FileView {
        id: file
        path: Paths.config + "/taskbar-pins.json"
        atomicWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            if (root.saving) return;
            try {
                const pins = JSON.parse(text());
                if (!root.valid(pins)) throw Error();
                root.ids = [...new Set(pins)];
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "No se pudo leer la lista de ancladas. Se conserva el archivo.";
            }
        }
        onLoadFailed: error => {
            if (root.saving) return;
            root.writable = error === FileViewError.FileNotFound;
            if (root.writable) root.ids = [];
            root.issue = root.writable ? "" : "No se pudo acceder a las aplicaciones ancladas.";
        }
        onSaved: {
            root.saving = false;
            root.issue = "";
            if (root.again) {
                root.again = false;
                root.save();
            }
        }
        onSaveFailed: {
            root.saving = root.again = false;
            root.issue = "No se han guardado los cambios de las aplicaciones ancladas.";
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// One writer shared by all screens. Publish changes only after an atomic save.
Singleton {
    id: root

    property var days: ({})
    property var pending: null
    property string issue
    property bool writable
    readonly property bool saving: !!pending
    readonly property bool available: writable && !saving

    function dateKey(day: date): string {
        return day.getFullYear().toString().padStart(4, "0") + "-" +
            (day.getMonth() + 1).toString().padStart(2, "0") + "-" + day.getDate().toString().padStart(2, "0");
    }

    function validTime(time: string): bool {
        return !time || /^([01]\d|2[0-3]):[0-5]\d$/.test(time);
    }

    function validEntry(entry): bool {
        return !!entry && typeof entry.title === "string" && !!entry.title.trim() && entry.title.length <= 120
            && !/[\r\n]/.test(entry.title) && typeof entry.time === "string" && validTime(entry.time);
    }

    function events(day: date): var {
        return days[dateKey(day)] ?? [];
    }

    function save(day: date, original, update): bool {
        if (!available || !Number.isFinite(day.getTime()) || day.getFullYear() < 100 || day.getFullYear() > 9999
                || (update && !validEntry(update)))
            return false;
        const key = dateKey(day);
        const entries = events(day).slice();
        if (original) {
            const index = entries.indexOf(original);
            if (index < 0) {
                issue = "El evento ha cambiado. Vuelve a seleccionarlo.";
                return false;
            }
            entries.splice(index, 1);
        }
        if (update)
            entries.push({time: update.time, title: update.title.trim()});
        entries.sort((a, b) => a.time.localeCompare(b.time) || a.title.localeCompare(b.title));
        const next = Object.assign({}, days);
        if (entries.length)
            next[key] = entries;
        else
            delete next[key];
        pending = next;
        store.setText(JSON.stringify({version: 1, days: next}) + "\n");
        return true;
    }

    FileView {
        id: store
        path: Paths.config + "/events.json"
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            try {
                const doc = JSON.parse(text());
                if (doc.version !== 1 || typeof doc.days !== "object" || !doc.days || Array.isArray(doc.days))
                    throw Error();
                for (const [day, entries] of Object.entries(doc.days)) {
                    const d = new Date(day + "T12:00:00");
                    if (!Number.isFinite(d.getTime()) || root.dateKey(d) !== day || !Array.isArray(entries)
                            || !entries.every(item => root.validEntry(item)))
                        throw Error();
                }
                root.days = doc.days;
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "No se puede leer la agenda. Se conserva el archivo original.";
            }
        }
        onLoadFailed: reason => {
            root.writable = reason === FileViewError.FileNotFound;
            if (root.writable)
                root.days = {};
            root.issue = root.writable ? "" : "No se pudo acceder a la agenda.";
        }
        onSaved: {
            root.days = root.pending;
            root.issue = "";
            root.pending = null;
        }
        onSaveFailed: {
            root.issue = "No se pudo guardar el evento.";
            root.pending = null;
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.utils

// Per-connector preferences. Store normalized coordinates, desktop IDs and
// local paths only. Editing is transient and never restored on login.
Singleton {
    id: root
    readonly property var widgets: ["clock", "calendar", "performance", "media"]
    property var profiles: ({})
    property string editingScreen
    property string issue
    property bool writable: false
    property bool saving: false
    property bool pending: false
    property string menuScreen

    function connector(screen) {
        const name = typeof screen === "string" ? screen : screen?.name;
        return typeof name === "string" && name.length <= 160 &&
            !["__proto__", "constructor", "prototype"].includes(name) ? name : "";
    }
    function local(path) {
        return typeof path === "string" && path.startsWith("/") && !path.startsWith("//")
            && !/[\x00-\x1f]/.test(path) && path.length <= 4096;
    }
    function validLink(type, value) {
        if (type === "app") return typeof value === "string" && value.length > 0 &&
            value.length < 512 && !/[/\x00-\x1f]/.test(value);
        return (type === "folder" || type === "file") && local(value);
    }
    function shortcutKey(type, value) { return type + ":" + value; }
    function clean(data) {
        const out = {};
        for (const key of ["clean", "icons", ...widgets])
            if (typeof data?.[key] === "boolean") out[key] = data[key];
        if (data?.wallpaper === "" || local(data?.wallpaper)) out.wallpaper = data.wallpaper;
        const seen = new Set(widgets);
        const links = [];
        if (Array.isArray(data?.shortcuts)) {
            for (const link of data.shortcuts) {
                if (!link || !validLink(link.type, link.value)) continue;
                const id = shortcutKey(link.type, link.value);
                if (seen.has(id)) continue;
                seen.add(id);
                links.push({ type:link.type, value:link.value });
            }
        }
        const positions = {};
        for (const id of seen) {
            const point = data?.positions?.[id];
            if (Array.isArray(point) && point.length === 2 && point.every(n => Number.isFinite(n) && n >= 0 && n <= 1))
                positions[id] = point;
        }
        out.shortcuts = links;
        out.positions = positions;
        return out;
    }
    function profile(screen) {
        const name = connector(screen);
        const config = name ? GlobalConfig.forScreen(name) : GlobalConfig;
        return Object.assign({clean:false, clock:config.background.desktopClock.enabled, calendar:false,
            performance:false, media:false, icons:false, wallpaper:"", shortcuts:[], positions:{}},
            name ? profiles[name] : null);
    }
    function update(screen, value) {
        const name = connector(screen);
        if (!writable || !name) return false;
        const next = Object.assign({}, profiles);
        if (value) next[name] = clean(value);
        else delete next[name];
        if (JSON.stringify(next[name]) === JSON.stringify(profiles[name])) return false;
        profiles = next;
        flush();
        return true;
    }
    function set(screen, key, value) {
        if (!["clean", "icons", "wallpaper", "shortcuts", ...widgets].includes(key)) return false;
        const row = Object.assign({}, profiles[connector(screen)]);
        if ((key === "wallpaper" && value !== "" && !local(value)) ||
            (key === "shortcuts" && !Array.isArray(value)) ||
            (!["wallpaper", "shortcuts"].includes(key) && typeof value !== "boolean")) return false;
        row[key] = value;
        if (key === "clean" && value) edit(screen, false);
        return update(screen, row);
    }
    function toggleShortcut(screen, type, value) {
        if (!validLink(type,value)) return false;
        const row = Object.assign({}, profiles[connector(screen)]);
        const all = row.shortcuts ?? [];
        const old = all.filter(s => s.type !== type || s.value !== value);
        if (old.length === all.length) {
            row.shortcuts = all.concat({type,value});
            row.icons = true;
        } else row.shortcuts = old;
        return update(screen,row);
    }
    function place(screen, id, x, y) {
        if (!Number.isFinite(x) || !Number.isFinite(y)) return;
        const row = Object.assign({}, profiles[connector(screen)]);
        const point = n => Math.round(Math.max(0, Math.min(1, n)) * 10000) / 10000;
        const positions = Object.assign({}, row.positions);
        positions[id] = [point(x),point(y)];
        row.positions = positions;
        update(screen, row);
    }
    function resetPositions(screen) {
        const row = Object.assign({}, profiles[connector(screen)]);
        row.positions = {};
        update(screen, row);
    }
    function reset(screen) {
        edit(screen, false);
        update(screen, null);
    }
    function editing(screen) {
        return !!editingScreen && editingScreen === connector(screen);
    }
    function edit(screen, enabled) {
        const name = connector(screen);
        if (!enabled) {
            if (editingScreen === name) editingScreen = "";
            return;
        }
        if (!writable || !name) return;
        if (profile(screen).clean) set(screen, "clean", false);
        menuScreen = "";
        editingScreen = name;
    }
    function flush() {
        if (saving) { pending = true; return; }
        saving = true;
        storage.setText(JSON.stringify(profiles, null, 2) + "\n");
    }
    FileView {
        id: storage
        path: Paths.config + "/desktop.json"
        printErrors: false
        watchChanges: true
        atomicWrites: true
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            if (root.saving) return;
            try {
                const data = JSON.parse(text());
                if (!data || typeof data !== "object" || Array.isArray(data)) throw Error();
                const rows = {};
                for (const key of Object.keys(data)) {
                    if (root.connector(key)) rows[key] = root.clean(data[key]);
                }
                root.profiles = rows;
                root.writable = true;
                root.issue = "";
            } catch (_) {
                root.writable = false;
                root.issue = "No se pudo leer desktop.json. Se conserva el archivo.";
            }
        }
        onLoadFailed: error => {
            if (root.saving) return;
            root.writable = error === FileViewError.FileNotFound;
            if (root.writable) root.profiles = {};
            root.issue = root.writable ? "" : "No se pudo leer la configuración del escritorio.";
        }
        onSaved: {
            root.saving = false;
            root.issue = "";
            if (root.pending) { root.pending = false; root.flush(); }
        }
        onSaveFailed: {
            root.saving = root.pending = false;
            root.issue = "No se pudo guardar la distribución del escritorio.";
        }
    }
}

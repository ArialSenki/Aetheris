pragma Singleton

import Quickshell
import Caelestia.Config
import Caelestia.Models
import qs.utils
import qs.services

Searcher {
    id: root

    readonly property var ranked: list.map(a => a.entry)
    readonly property var frequent: list.filter(a => a.frequency > 0).map(a => a.entry)
    function launch(entry: DesktopEntry): void {
        if (!entry?.id || Strings.testRegexList(GlobalConfig.launcher.hiddenApps, entry.id)) return;
        appDb.incrementFrequency(entry.id);

        if (entry.runInTerminal)
            Quickshell.execDetached({
                command: [...GlobalConfig.general.apps.terminal, `${Quickshell.shellDir}/assets/wrap_term_launch.sh`, ...entry.command],
                workingDirectory: entry.workingDirectory
            });
        else
            entry.execute();
    }

    function search(search: string): var {
        const prefix = GlobalConfig.launcher.specialPrefix;

        if (search.startsWith(`${prefix}i `)) {
            keys = ["id", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}c `)) {
            keys = ["categories", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}d `)) {
            keys = ["comment", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}e `)) {
            keys = ["execString", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}w `)) {
            keys = ["startupClass", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}g `)) {
            keys = ["genericName", "name"];
            weights = [0.9, 0.1];
        } else if (search.startsWith(`${prefix}k `)) {
            keys = ["keywords", "name"];
            weights = [0.9, 0.1];
        } else {
            keys = ["name"];
            weights = [1];

            if (!search.startsWith(`${prefix}t `)) {
                const exact = query(search).map(e => e.entry).filter(Boolean);
                if (search.trim().length < 2) return exact;
                const known = new Set(exact.map(a => a.id));
                const extra = StartMenu.findApps(search,StartMenu.visibleApps);
                return exact.concat(extra.filter(a => !known.has(a.id)));
            }
        }

        const results = query(search.slice(prefix.length + 2)).map(e => e.entry);
        if (search.startsWith(`${prefix}t `))
            return results.filter(a => a.runInTerminal);
        return results;
    }

    function selector(item: var): string {
        return keys.map(k => item[k]).join(" ");
    }

    // Hide and restore immediately, without restarting AppDb's 300 ms
    // desktop rescan. Search and the home page always use the same entries.
    list: appDb.apps.filter(a => !!a.entry && !Strings.testRegexList(GlobalConfig.launcher.hiddenApps, a.id))
    useFuzzy: GlobalConfig.launcher.useFuzzy.apps

    AppDb {
        id: appDb

        path: `${Paths.state}/apps.sqlite`
        favouriteApps: GlobalConfig.launcher.favouriteApps
        entries: DesktopEntries.applications.values
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../state"

Singleton {
    id: root

    property var themes: []
    property var wallpapers: []
    property string currentWallpaper: ""
    property var lastWallpaperByTheme: ({})

    function searchApps(query) {
        const all = (DesktopEntries.applications && DesktopEntries.applications.values)
            ? DesktopEntries.applications.values
            : [];
        const q = (query || "").trim().toLowerCase();
        const scored = [];

        for (let i = 0; i < all.length; i++) {
            const app = all[i];
            if (!app || app.noDisplay) continue;
            const name = String(app.name || "");
            if (!name) continue;
            const generic = String(app.genericName || "");
            const comment = String(app.comment || "");
            const idStr = String(app.id || "");

            if (q.length === 0) {
                scored.push({ score: 1, nameLower: name.toLowerCase(), entry: app });
            } else {
                const nl = name.toLowerCase();
                const gl = generic.toLowerCase();
                const cl = comment.toLowerCase();
                const il = idStr.toLowerCase();
                let sc = 0;
                if (nl.indexOf(q) === 0) sc = 100;
                else if (nl.indexOf(q) !== -1) sc = 70;
                else if (il.indexOf(q) !== -1) sc = 50;
                else if (gl.indexOf(q) !== -1 || cl.indexOf(q) !== -1) sc = 30;
                if (sc > 0) {
                    scored.push({ score: sc, nameLower: nl, entry: app });
                }
            }
        }

        scored.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score;
            return a.nameLower < b.nameLower ? -1 : (a.nameLower > b.nameLower ? 1 : 0);
        });

        const out = [];
        const limit = Math.min(40, scored.length);
        for (let j = 0; j < limit; j++) {
            out.push(scored[j].entry);
        }
        return out;
    }

    function launchApp(entry) {
        if (!entry) return;
        ShellState.closeAll();
        try {
            entry.execute();
        } catch (e) {
            console.warn("[Dynamite] Failed to execute DesktopEntry:", e);
        }
    }

    function refreshCatalogs() {
        if (!themesProc.running) themesProc.running = true;
        if (!wallsProc.running) wallsProc.running = true;
    }

    function applyTheme(themeId) {
        if (!themeId || applyProc.running) return;
        applyProc.command = [ThemeService.ctlPath, "theme", "apply", String(themeId)];
        applyProc.running = true;
    }

    function applyWallpaper(wallName) {
        if (!wallName || applyProc.running) return;
        root.currentWallpaper = String(wallName);
        applyProc.command = [ThemeService.ctlPath, "wallpaper", "set", String(wallName)];
        applyProc.running = true;
    }

    Component.onCompleted: refreshCatalogs()

    Connections {
        target: ShellState
        function onCurrentChanged() {
            if (ShellState.current === "launcher" || ShellState.current === "settings") {
                root.refreshCatalogs();
            }
        }
    }

    Process {
        id: themesProc
        command: [ThemeService.ctlPath, "theme", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.themes) root.themes = d.themes;
                    if (d.lastWallpaperByTheme) root.lastWallpaperByTheme = d.lastWallpaperByTheme;
                } catch (e) {}
            }
        }
    }

    Process {
        id: wallsProc
        command: [ThemeService.ctlPath, "wallpaper", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.wallpapers) root.wallpapers = d.wallpapers;
                    if (d.current !== undefined) root.currentWallpaper = String(d.current);
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc
        onExited: {
            ThemeService.reloadFiles();
            root.refreshCatalogs();
        }
    }
}

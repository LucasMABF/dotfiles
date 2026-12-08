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
    property bool linkThemeWallpaper: false
    property bool busy: applyProc.running
    property string lastError: ""

    // ── on-demand thumbnails + dominant colours (one ffmpeg at a time, newest requests first) ──
    property var thumbQueue: []
    property var thumbRequested: ({})
    function ensureThumb(name) {
        if (!name || root.thumbRequested[name]) return;
        const w = root.wallpapers.find(x => x.name === name);
        if (w && w.thumb && w.families && w.families.length > 0) return;
        const r = Object.assign({}, root.thumbRequested); r[name] = true; root.thumbRequested = r;
        root.thumbQueue = [name].concat(root.thumbQueue);
        pumpThumbs();
    }
    function pumpThumbs() {
        if (thumbProc.running || root.thumbQueue.length === 0) return;
        const next = root.thumbQueue[0];
        root.thumbQueue = root.thumbQueue.slice(1);
        thumbProc.command = [ThemeService.ctlPath, "wallpaper", "thumb", next];
        thumbProc.running = true;
    }
    Process {
        id: thumbProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.ok) {
                        root.wallpapers = root.wallpapers.map(w => w.name === d.name
                            ? Object.assign({}, w, { thumb: d.thumb, color: d.color, base: d.base, families: d.families })
                            : w);
                    }
                } catch (e) {}
                Qt.callLater(root.pumpThumbs);
            }
        }
    }

    function applyWallpaperTo(wallName, output) {
        if (!wallName || applyProc.running) return;
        if (!output) { applyWallpaper(wallName); return; }
        applyProc.command = [ThemeService.ctlPath, "wallpaper", "set", String(wallName), "--output", String(output)];
        applyProc.running = true;
    }
    function themeFromWallpaper(light) {
        if (applyProc.running) return;
        applyProc.command = [ThemeService.ctlPath, "theme", "dynamic"].concat(light ? ["--light"] : []);
        applyProc.running = true;
    }
    function saveCurrentTheme(name) {
        if (!name || applyProc.running) return;
        applyProc.command = [ThemeService.ctlPath, "theme", "save", String(name)];
        applyProc.running = true;
    }
    function deleteTheme(id) {
        if (!id || applyProc.running) return;
        applyProc.command = [ThemeService.ctlPath, "theme", "delete", String(id)];
        applyProc.running = true;
    }
    function setLinkThemeWallpaper(on) {
        root.linkThemeWallpaper = on;
        ThemeService.updateSetting("linkThemeWallpaper", on ? "true" : "false");
    }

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
        function onWallpaperPickerOpenChanged() {
            if (ShellState.wallpaperPickerOpen) root.refreshCatalogs();
        }
    }

    Process {
        id: themesProc
        command: [ThemeService.ctlPath, "theme", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.themes && JSON.stringify(d.themes) !== JSON.stringify(root.themes)) root.themes = d.themes;
                    if (d.lastWallpaperByTheme) root.lastWallpaperByTheme = d.lastWallpaperByTheme;
                    if (d.linkThemeWallpaper !== undefined) root.linkThemeWallpaper = Boolean(d.linkThemeWallpaper);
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
                    if (d.wallpapers) {
                        // keep thumbs/colours generated meanwhile
                        const prev = {};
                        for (const w of root.wallpapers) prev[w.name] = w;
                        const merged = d.wallpapers.map(w => (!w.thumb && prev[w.name] && prev[w.name].thumb)
                            ? Object.assign({}, w, { thumb: prev[w.name].thumb, color: prev[w.name].color,
                                                     base: prev[w.name].base, families: prev[w.name].families })
                            : w);
                        // unchanged listing → keep the same array so open carousels don't rebuild delegates
                        if (JSON.stringify(merged) !== JSON.stringify(root.wallpapers)) {
                            root.wallpapers = merged;
                            root.thumbRequested = ({});
                        }
                    }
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

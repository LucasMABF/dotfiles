pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
    readonly property string ctlPath: homeDir + "/dotfiles/scripts/dynamite-ctl"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")) + "/dynamite"
    readonly property string scriptsDir: homeDir + "/dotfiles/scripts"

    // Raw state.json (all keys, incl. the ones only newer modules read: weather*, activity*, …)
    property var settings: ({})
    function setting(key, fallback) {
        const v = root.settings ? root.settings[key] : undefined;
        return (v === undefined || v === null) ? fallback : v;
    }

    // Theme metadata
    property string themeId: "sapphire"
    property string themeName: "Sapphire"
    property string themeSubtitle: "Escura com destaque azul"
    property string activeWallpaper: "city.png"

    // Semantic colors
    property color bg: "#080a10"
    property color surface: "#101420"
    property color surfaceAlt: "#171d2e"
    property color surfaceHover: "#20283e"
    property color border: "#28334e"
    property color text: "#eef2ff"
    property color textSecondary: "#8e9ab8"
    property color accent: "#3b82f6"
    property color accentSecondary: "#60a5fa"
    property color accentMuted: "#1b3264"
    property color accentText: "#f8fafc"
    property color error: "#f87171"
    property color warning: "#fbbf24"
    property color success: "#34d399"

    // Crisp opaque/near-opaque capsule surfaces (zero compositor rectangular halo)
    readonly property color islandBg: Qt.rgba(bg.r, bg.g, bg.b, 0.99)
    readonly property color cardBg: Qt.rgba(surfaceAlt.r, surfaceAlt.g, surfaceAlt.b, 0.95)
    readonly property color cardHoverBg: Qt.rgba(surfaceHover.r, surfaceHover.g, surfaceHover.b, 0.98)
    readonly property color subtleBorder: Qt.rgba(border.r, border.g, border.b, 0.92)

    // Typography (Propo Nerd Font for crisp non-squished icons, Mono for tabular clock/numbers)
    property string uiFont: "Inter"
    property string monoFont: "JetBrainsMono Nerd Font Mono"
    property string iconFont: "JetBrainsMono Nerd Font Propo"
    property int fontTiny: 11
    property int fontSmall: 12
    property int fontBase: 13
    property int fontMedium: 15
    property int fontLarge: 18
    property int fontTitle: 22

    // Metrics
    property int radiusSmall: 8
    property int radiusMedium: 14
    property int radiusLarge: 24
    property int spacing: 10
    property int padding: 14

    // Mutable user settings (from state.json)
    property string islandMode: "floating"      // "floating" | "notch"
    property real bounce: 0.35                  // 0.0 .. 1.0
    property bool reducedMotion: false
    property string primaryMonitor: "auto"      // "auto" | "all" | "<output>"
    property bool hoverPreview: true
    property int hoverDelayMs: 180
    property bool hideOnFullscreen: true
    property bool reserveSpace: false
    property bool dnd: false
    property bool pacmanBgEnabled: true
    property bool pacmanSoundEnabled: true
    property real pacmanSoundVolume: 0.45

    // Edge-tuck: when idle the island hides inside Hyprland's outer gap (gaps_out top)
    property int edgeGap: 31                    // synced from `hyprctl getoption general:gaps_out`
    readonly property int barHeight: Math.min(24, edgeGap)  // 24px bar + 7px gap below it
    property int tuckDelayMs: 900               // wait after the collapse animation before tucking
    readonly property int tuckHeight: Math.max(3, barHeight - 8)

    Process {
        id: gapsProbe
        running: true
        command: ["hyprctl", "getoption", "general:gaps_out", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    const raw = d.css !== undefined ? String(d.css)
                        : (d.custom !== undefined ? String(d.custom) : String(d.int));
                    const top = parseInt(raw.trim().split(/\s+/)[0]);
                    if (!isNaN(top) && top > 0) root.edgeGap = top;
                } catch (e) {
                    console.warn("[Dynamite] Could not read gaps_out:", e);
                }
            }
        }
    }

    // Re-read the gap whenever Hyprland reloads its config (theme switch, manual edit…)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") gapsProbe.running = true;
        }
    }

    // Computed animation parameters
    readonly property real springVal: reducedMotion ? 18.0 : (3.4 + bounce * 2.6)
    readonly property real dampingVal: reducedMotion ? 1.0 : Math.max(0.32, 0.90 - bounce * 0.50)
    readonly property int animFast: reducedMotion ? 0 : 130
    readonly property int animMed: reducedMotion ? 0 : 210

    function parseThemeText(rawText) {
        if (!rawText || rawText.trim().length === 0) return;
        try {
            const d = JSON.parse(rawText);
            if (d.id) root.themeId = d.id;
            if (d.name) root.themeName = d.name;
            if (d.subtitle !== undefined) root.themeSubtitle = d.subtitle;
            if (d.activeWallpaper) root.activeWallpaper = d.activeWallpaper;
            if (d.colors) {
                const c = d.colors;
                if (c.bg) root.bg = c.bg;
                if (c.surface) root.surface = c.surface;
                if (c.surfaceAlt) root.surfaceAlt = c.surfaceAlt;
                if (c.surfaceHover) root.surfaceHover = c.surfaceHover;
                if (c.border) root.border = c.border;
                if (c.text) root.text = c.text;
                if (c.textSecondary) root.textSecondary = c.textSecondary;
                if (c.accent) root.accent = c.accent;
                if (c.accentSecondary) root.accentSecondary = c.accentSecondary;
                if (c.accentMuted) root.accentMuted = c.accentMuted;
                if (c.accentText) root.accentText = c.accentText;
                if (c.error) root.error = c.error;
                if (c.warning) root.warning = c.warning;
                if (c.success) root.success = c.success;
            }
            if (d.typography) {
                if (d.typography.uiFont) root.uiFont = d.typography.uiFont;
                if (d.typography.monoFont) root.monoFont = d.typography.monoFont;
                if (d.typography.baseSize) root.fontBase = d.typography.baseSize;
            }
            if (d.metrics) {
                if (d.metrics.radiusSmall) root.radiusSmall = d.metrics.radiusSmall;
                if (d.metrics.radiusMedium) root.radiusMedium = d.metrics.radiusMedium;
                if (d.metrics.radiusLarge) root.radiusLarge = d.metrics.radiusLarge;
                if (d.metrics.spacing) root.spacing = d.metrics.spacing;
                if (d.metrics.padding) root.padding = d.metrics.padding;
            }
        } catch (e) {
            console.warn("[Dynamite] Failed to parse active-theme.json:", e);
        }
    }

    function parseStateText(rawText) {
        if (!rawText || rawText.trim().length === 0) return;
        try {
            const s = JSON.parse(rawText);
            root.settings = s;
            root.islandMode = "floating";
            if (s.bounce !== undefined) root.bounce = Number(s.bounce);
            if (s.reducedMotion !== undefined) root.reducedMotion = Boolean(s.reducedMotion);
            if (s.primaryMonitor) root.primaryMonitor = String(s.primaryMonitor);
            if (s.hoverPreview !== undefined) root.hoverPreview = Boolean(s.hoverPreview);
            if (s.hoverDelayMs !== undefined) root.hoverDelayMs = Number(s.hoverDelayMs);
            if (s.hideOnFullscreen !== undefined) root.hideOnFullscreen = Boolean(s.hideOnFullscreen);
            if (s.reserveSpace !== undefined) root.reserveSpace = Boolean(s.reserveSpace);
            if (s.dnd !== undefined) root.dnd = Boolean(s.dnd);
            if (s.pacmanBgEnabled !== undefined) root.pacmanBgEnabled = Boolean(s.pacmanBgEnabled);
            if (s.pacmanSoundEnabled !== undefined) root.pacmanSoundEnabled = Boolean(s.pacmanSoundEnabled);
            if (s.pacmanSoundVolume !== undefined) root.pacmanSoundVolume = Number(s.pacmanSoundVolume);
        } catch (e) {
            console.warn("[Dynamite] Failed to parse state.json:", e);
        }
    }

    function reloadFiles() {
        themeFile.reload();
        stateFile.reload();
    }

    function updateSetting(key, value) {
        if (key === "islandMode") root.islandMode = String(value);
        else if (key === "bounce") root.bounce = Math.max(0.0, Math.min(1.0, Number(value)));
        else if (key === "reducedMotion") root.reducedMotion = Boolean(value);
        else if (key === "primaryMonitor") root.primaryMonitor = String(value);
        else if (key === "hoverPreview") root.hoverPreview = Boolean(value);
        else if (key === "hideOnFullscreen") root.hideOnFullscreen = Boolean(value);
        else if (key === "reserveSpace") root.reserveSpace = Boolean(value);
        else if (key === "dnd") root.dnd = Boolean(value);

        const copy = Object.assign({}, root.settings);
        copy[key] = value;
        root.settings = copy;

        Quickshell.execDetached([root.ctlPath, "settings", "set", String(key), String(value)]);
    }

    FileView {
        id: themeFile
        path: root.stateDir + "/active-theme.json"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.parseThemeText(themeFile.text())
        onFileChanged: themeFile.reload()
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/state.json"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.parseStateText(stateFile.text())
        onFileChanged: stateFile.reload()
    }
}

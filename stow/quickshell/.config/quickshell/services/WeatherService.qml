pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Weather for the Home module. Single source of truth: scripts/dynamite-weather
// (Open-Meteo + on-disk cache). This service only schedules it and exposes the result.
Singleton {
    id: root

    readonly property string location: String(ThemeService.setting("weatherLocation", ""))
    readonly property string units: String(ThemeService.setting("weatherUnits", "metric"))
    readonly property int refreshMin: Math.max(5, Number(ThemeService.setting("weatherRefreshMin", 30)) || 30)

    // status: "idle" (never loaded) | "ok" | "stale" | "error" | "nolocation"
    property string status: "idle"
    property string error: ""
    property bool loading: proc.running
    property var data: ({})

    readonly property bool hasLocation: location.trim().length > 0
    readonly property bool hasData: (status === "ok" || status === "stale") && !!data.current
    readonly property var current: hasData ? data.current : null
    readonly property var hourly: hasData ? (data.hourly || []) : []
    readonly property var daily: hasData ? (data.daily || []) : []
    readonly property string placeName: (data.location && data.location.name) ? data.location.name : location
    readonly property string tempUnit: (data.units && data.units.temperature) ? data.units.temperature : (units === "imperial" ? "°F" : "°C")
    readonly property string windUnit: (data.units && data.units.wind) ? data.units.wind : (units === "imperial" ? "mph" : "km/h")
    readonly property real fetchedAt: Number(data.fetchedAt || 0)

    // Age check also catches a cache that was "ok" when written but is now old (offline laptop)
    property real nowSec: Date.now() / 1000
    readonly property bool isStale: status === "stale"
        || (hasData && fetchedAt > 0 && (nowSec - fetchedAt) > refreshMin * 60 * 2)

    // WMO weather interpretation codes (Open-Meteo docs)
    function label(code) {
        const c = Number(code);
        if (code === null || code === undefined || isNaN(c)) return "—";
        if (c === 0) return "Clear";
        if (c === 1) return "Mostly clear";
        if (c === 2) return "Partly cloudy";
        if (c === 3) return "Overcast";
        if (c === 45 || c === 48) return "Fog";
        if (c >= 51 && c <= 55) return "Drizzle";
        if (c === 56 || c === 57) return "Freezing drizzle";
        if (c >= 61 && c <= 65) return c === 65 ? "Heavy rain" : "Rain";
        if (c === 66 || c === 67) return "Freezing rain";
        if (c >= 71 && c <= 77) return "Snow";
        if (c >= 80 && c <= 82) return c === 82 ? "Heavy showers" : "Showers";
        if (c === 85 || c === 86) return "Snow showers";
        if (c >= 95) return "Thunderstorm";
        return "—";
    }

    function compass(deg) {
        if (deg === null || deg === undefined) return "";
        const dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
        return dirs[Math.round(((Number(deg) % 360) + 360) % 360 / 45) % 8];
    }

    function fmtTemp(v) {
        return (v === null || v === undefined) ? "—" : Math.round(Number(v)) + "°";
    }
    function fmtNum(v, suffix) {
        return (v === null || v === undefined) ? "—" : Math.round(Number(v)) + (suffix || "");
    }
    function ageText() {
        if (!fetchedAt) return "";
        const m = Math.max(0, Math.round((nowSec - fetchedAt) / 60));
        if (m < 1) return "just now";
        if (m < 60) return m + " min ago";
        const h = Math.round(m / 60);
        return h < 48 ? h + " h ago" : Math.round(h / 24) + " d ago";
    }

    function refresh(force) {
        root.nowSec = Date.now() / 1000;
        if (proc.running) return;
        proc.command = [ThemeService.scriptsDir + "/dynamite-weather"].concat(force ? ["--refresh"] : []);
        proc.running = true;
    }

    // Called when the Home view becomes visible: cheap (the script answers from cache when fresh)
    function ensureFresh() {
        root.nowSec = Date.now() / 1000;
        if (root.status === "idle" || root.status === "error" || root.isStale
            || (root.nowSec - root.fetchedAt) > root.refreshMin * 60)
            refresh(false);
    }

    function parse(text) {
        try {
            const d = JSON.parse(text);
            root.status = String(d.state || "error");
            root.error = String(d.error || "");
            if (d.state === "ok" || d.state === "stale") root.data = d;
            else root.data = ({});
        } catch (e) {
            root.status = "error";
            root.error = "invalid backend output";
        }
        root.nowSec = Date.now() / 1000;
    }

    onLocationChanged: locationDebounce.restart()
    onUnitsChanged: locationDebounce.restart()

    Timer {
        id: locationDebounce
        interval: 600
        onTriggered: root.refresh(false)
    }

    Timer {
        // Periodic refresh only when a location is configured (no polling otherwise)
        interval: root.refreshMin * 60 * 1000
        repeat: true
        running: root.hasLocation
        onTriggered: root.refresh(false)
    }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Component.onCompleted: startDelay.start()
    Timer {
        // let ThemeService load state.json first
        id: startDelay
        interval: 1500
        onTriggered: root.refresh(false)
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme"
import "ActivityLogic.js" as Logic

// Activity collector (focus time per app) + query cache for ActivityView.
// Collector and UI are separate: this runs whether or not the view exists; the view only reads
// `summary` and calls query(). Storage/aggregation live in scripts/dynamite-activity (SQLite).
// Only the app id and durations are recorded — never window titles.
Singleton {
    id: root

    readonly property string backend: ThemeService.scriptsDir + "/dynamite-activity"
    readonly property bool trackingEnabled: Boolean(ThemeService.setting("activityTracking", true))
    readonly property int idleSec: Math.max(30, Number(ThemeService.setting("activityIdleSec", 120)) || 120)

    // ── live inputs ──
    readonly property var activeToplevel: Hyprland.activeToplevel
    // Hyprland's activeToplevel is only set after the first focus event, so right after a shell
    // (re)start fall back to the foreign-toplevel protocol's activated window, then to the
    // toplevel Hyprland reports with focusHistoryID 0.
    readonly property string currentApp: {
        try { return root.resolveApp(); } catch (e) { return ""; }
    }
    function resolveApp() {
        const t = activeToplevel;
        if (t) {
            if (t.wayland && t.wayland.appId) return String(t.wayland.appId);
            const ipc = t.lastIpcObject;
            if (ipc && ipc["class"]) return String(ipc["class"]);
        }
        const w = ToplevelManager.activeToplevel;
        if (w && w.activated && w.appId) return String(w.appId);
        const all = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (let i = 0; i < all.length; i++) {
            const o = all[i].lastIpcObject;
            if (o && o.focusHistoryID === 0 && o["class"]) return String(o["class"]);
        }
        return "";
    }
    property bool locked: false
    property real idleSince: 0          // ms epoch of last input when idle started
    readonly property bool idle: idleMon.isIdle
    readonly property bool active: trackingEnabled && !idle && !locked

    // ── collector state ──
    property var logicState: Logic.createState()
    property var pending: []            // closed segments waiting for the next batched write
    property real lastFlush: Date.now()
    readonly property int flushIntervalMs: 5 * 60 * 1000
    readonly property int heartbeatMs: 30 * 1000

    function tick(flush) {
        const now = Date.now();
        const r = Logic.step(root.logicState, now,
            { app: root.currentApp, active: root.active, idleSince: root.idleSince },
            { maxGapMs: root.heartbeatMs * 3, flush: !!flush });
        root.logicState = r.state;
        if (r.segments.length > 0) root.pending = root.pending.concat(r.segments);
        if (flush || now - root.lastFlush >= root.flushIntervalMs) root.writePending();
    }

    function writePending() {
        root.lastFlush = Date.now();
        if (root.pending.length === 0 || writer.running) return;
        writer.command = [root.backend, "record", JSON.stringify(root.pending)];
        root.pending = [];
        writer.running = true;
        root.writeJournal();
    }

    onCurrentAppChanged: tick(false)
    onActiveChanged: tick(false)

    IdleMonitor {
        id: idleMon
        enabled: root.trackingEnabled
        timeout: root.idleSec
        respectInhibitors: true        // video players inhibiting idle keep counting as active
        onIsIdleChanged: {
            root.idleSince = isIdle ? Date.now() - root.idleSec * 1000 : 0;
        }
    }

    // heartbeat: catches suspend gaps, periodic batched writes, lock detection
    Timer {
        interval: root.heartbeatMs
        repeat: true
        running: root.trackingEnabled
        onTriggered: {
            if (!lockProbe.running) lockProbe.running = true;
            root.tick(Date.now() - root.lastFlush >= root.flushIntervalMs);
            root.writeJournal();
        }
    }

    // hyprlock is the locker in this setup; typing the password must not count as app time
    Process {
        id: lockProbe
        command: ["pgrep", "-x", "hyprlock"]
        onExited: function(code) {
            const isLocked = code === 0;
            if (isLocked !== root.locked) root.locked = isLocked;
        }
    }

    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.queryAfterWrite) { root.queryAfterWrite = false; root.runReader(); }
            }
        }
    }
    property bool queryAfterWrite: false

    // Restart safety: a tiny journal (open segment + unsent segments) is rewritten on every
    // heartbeat; on startup whatever the previous instance left there is recorded (credited up
    // to its last heartbeat, so a crash loses at most one heartbeat interval).
    FileView {
        id: journal
        path: ThemeService.stateDir + "/activity-journal.json"
        atomicWrites: true
        printErrors: false
        blockLoading: true
    }
    function writeJournal() {
        const st = root.logicState;
        journal.setText(JSON.stringify({
            v: 1,
            app: st.app, since: st.since, last: Date.now(),
            pending: root.pending
        }));
    }
    function recoverJournal() {
        let j = null;
        try { j = JSON.parse(journal.text()); } catch (e) { j = null; }
        if (!j || j.v !== 1) return;
        let segs = Array.isArray(j.pending) ? j.pending : [];
        if (j.app && j.since && j.last > j.since)
            segs = segs.concat([{ app: j.app, start: j.since / 1000, end: j.last / 1000 }]);
        if (segs.length > 0) Quickshell.execDetached([root.backend, "record", JSON.stringify(segs)]);
    }

    Component.onCompleted: {
        recoverJournal();
        Hyprland.refreshToplevels();
        tick(false);
        writeJournal();
    }

    // ── controls ──
    function setTracking(on) {
        if (!on) { tick(true); writeJournal(); }   // close + write what was collected before pausing
        ThemeService.updateSetting("activityTracking", on ? "true" : "false");
    }
    function clearHistory() {
        root.pending = [];
        root.logicState = Logic.createState();
        root.writeJournal();
        clearer.running = true;
    }
    Process {
        id: clearer
        command: [root.backend, "clear"]
        stdout: StdioCollector { onStreamFinished: root.runReader() }
    }

    // ── query side (used by ActivityView) ──
    property string viewDay: ""
    property var summary: null
    property bool loading: reader.running
    property string error: ""

    function query(day) {
        root.viewDay = day || "";
        // write first so "today" includes the running app, then read
        root.tick(true);
        if (writer.running) root.queryAfterWrite = true;
        else root.runReader();
    }
    function runReader() {
        if (reader.running) { root.pendingQuery = true; return; }
        reader.command = [root.backend, "query"].concat(root.viewDay ? ["--day", root.viewDay] : []);
        reader.running = true;
    }
    property bool pendingQuery: false
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.error) root.error = d.error;
                    else { root.summary = d; root.error = ""; }
                } catch (e) {
                    root.error = "activity backend failed";
                }
                if (root.pendingQuery) { root.pendingQuery = false; Qt.callLater(root.runReader); }
            }
        }
    }
}

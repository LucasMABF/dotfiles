pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"
import "../state"

// Monitor configuration: thin wrapper over scripts/dynamite-display (single source of truth).
// The backend applies a change as a timed trial and a detached watchdog reverts it unless
// confirm() is called — so a broken mode can't leave the user stuck even if the shell dies.
Singleton {
    id: root

    readonly property string backend: ThemeService.scriptsDir + "/dynamite-display"
    readonly property int trialSeconds: 15

    property var outputs: []
    property var persisted: []
    property var trial: null          // {token, output, deadline}
    property string error: ""
    property bool busy: applyProc.running || confirmProc.running || revertProc.running
    property real now: Date.now() / 1000
    readonly property int secondsLeft: trial ? Math.max(0, Math.ceil(trial.deadline - now)) : 0

    function refresh() {
        if (!listProc.running) listProc.running = true;
        else listAgain = true;
    }
    property bool listAgain: false

    function apply(req) {
        if (applyProc.running) return;
        root.error = "";
        const r = Object.assign({ timeout: root.trialSeconds }, req);
        applyProc.command = [root.backend, "apply", JSON.stringify(r)];
        applyProc.running = true;
    }
    function confirm() {
        if (!trial || confirmProc.running) return;
        confirmProc.command = [root.backend, "confirm", trial.token];
        confirmProc.running = true;
    }
    function revert() {
        if (revertProc.running) return;
        revertProc.running = true;
    }

    Process {
        id: listProc
        command: [root.backend, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.outputs = d.outputs || [];
                    root.persisted = d.persisted || [];
                    root.trial = d.trial;
                } catch (e) {
                    root.error = "display backend failed";
                }
                if (root.listAgain) { root.listAgain = false; Qt.callLater(root.refresh); }
            }
        }
    }
    Process {
        id: applyProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.ok) root.trial = { token: d.token, deadline: d.deadline, output: "" };
                    else root.error = d.error || "apply failed";
                } catch (e) { root.error = "apply failed"; }
                root.refresh();
            }
        }
    }
    Process {
        id: confirmProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (!d.ok) root.error = d.error || "confirm failed";
                } catch (e) { root.error = "confirm failed"; }
                root.trial = null;
                root.refresh();
            }
        }
    }
    Process {
        id: revertProc
        command: [root.backend, "revert"]
        stdout: StdioCollector {
            onStreamFinished: { root.trial = null; root.refresh(); }
        }
    }

    // countdown tick only while a trial is pending; re-list once the watchdog had its chance
    Timer {
        interval: 250
        repeat: true
        running: !!root.trial
        onTriggered: {
            root.now = Date.now() / 1000;
            if (root.trial && root.now > root.trial.deadline + 1.5) root.refresh();
        }
    }

    // hotplug: Hyprland monitor events (only matter while the panel is open)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name;
            if (n === "monitoradded" || n === "monitoraddedv2" || n === "monitorremoved" || n === "monitorremovedv2"
                || n === "configreloaded")
                if (ShellState.current === "display") root.refresh();
        }
    }
}

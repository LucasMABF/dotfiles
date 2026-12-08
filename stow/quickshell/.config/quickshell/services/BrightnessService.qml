pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../state"

Singleton {
    id: root

    property bool available: false
    property int percent: 100
    property string device: ""
    property int _pendingPercent: -1

    readonly property string iconGlyph: {
        if (percent < 30) return "󰃞";
        if (percent < 70) return "󰃟";
        return "󰃠";
    }

    function refresh() {
        if (!getProc.running) {
            getProc.running = true;
        }
    }

    function setPercent(pct, showOsd) {
        if (!root.available) return;
        const clamped = Math.max(1, Math.min(100, Math.round(pct)));
        root.percent = clamped;
        root._pendingPercent = clamped;
        applyDebounce.restart();
        if (showOsd) {
            ShellState.triggerOsd("brightness", clamped, false, "Brilho da tela");
        }
    }

    function showExternalOsd(pct) {
        const val = Number(pct);
        if (!isNaN(val)) {
            root.percent = Math.max(0, Math.min(100, Math.round(val)));
        }
        ShellState.triggerOsd("brightness", root.percent, false, "Brilho da tela");
    }

    Component.onCompleted: refresh()

    Timer {
        id: applyDebounce
        interval: 55
        repeat: false
        onTriggered: {
            if (root._pendingPercent >= 1 && !setProc.running) {
                setProc.command = [ThemeService.ctlPath, "brightness", "set", String(root._pendingPercent), "--no-osd"];
                root._pendingPercent = -1;
                setProc.running = true;
            }
        }
    }

    Process {
        id: getProc
        command: [ThemeService.ctlPath, "brightness", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const info = JSON.parse(text);
                    root.available = Boolean(info.available);
                    if (info.percent !== undefined) root.percent = Number(info.percent);
                    if (info.device) root.device = String(info.device);
                } catch (e) {}
            }
        }
    }

    Process {
        id: setProc
        onExited: {
            if (root._pendingPercent >= 1) {
                applyDebounce.restart();
            }
        }
    }
}

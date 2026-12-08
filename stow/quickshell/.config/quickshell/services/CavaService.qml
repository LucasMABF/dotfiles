pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Streams cava's raw ASCII frames ("v1;v2;...;vN;\n", values 0..100) into `values`.
// cava only runs while music is actually playing, so it costs nothing when idle.
Singleton {
    id: root

    readonly property int barCount: 16
    readonly property bool active: MediaService.isPlayingOrHeld
    property var values: []
    property bool available: true       // flips to false if the cava binary is missing / crashes

    function zeros() {
        const z = [];
        for (let i = 0; i < root.barCount; i++) z.push(0);
        return z;
    }

    Component.onCompleted: root.values = zeros()

    Process {
        id: cavaProc
        running: root.active && root.available
        command: ["cava", "-p", Quickshell.shellDir + "/services/cava.conf"]

        stdout: SplitParser {
            onRead: function(line) {
                const parts = line.split(";");
                const out = [];
                for (let i = 0; i < parts.length && out.length < root.barCount; i++) {
                    if (parts[i].length === 0) continue;
                    const v = parseInt(parts[i]);
                    out.push(isNaN(v) ? 0 : Math.max(0, Math.min(100, v)));
                }
                while (out.length < root.barCount) out.push(0);
                root.values = out;
            }
        }

        onExited: function(exitCode) {
            root.values = root.zeros();
            // Non-zero exit while we still wanted it running → cava unavailable, fall back to normal island
            if (exitCode !== 0 && root.active) {
                console.warn("[Dynamite] cava exited with code", exitCode, "— visualizer disabled");
                root.available = false;
            }
        }
    }
}

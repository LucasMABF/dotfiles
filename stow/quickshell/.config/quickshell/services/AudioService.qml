pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../state"

Singleton {
    id: root

    PwObjectTracker {
        objects: Pipewire.nodes ? Pipewire.nodes.values : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool available: Pipewire.ready && sink !== null && sink.audio !== null
    readonly property int volumePercent: available ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: available ? Boolean(sink.audio.muted) : false
    readonly property string sinkName: {
        if (!sink) return "Sem saída de áudio";
        return sink.description || sink.nickname || sink.name || "Saída de áudio";
    }

    readonly property var sinks: {
        const list = [];
        if (!Pipewire.nodes || !Pipewire.nodes.values) return list;
        const vals = Pipewire.nodes.values;
        for (let i = 0; i < vals.length; i++) {
            const n = vals[i];
            if (n && n.isSink && !n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    readonly property string iconGlyph: {
        if (!available || muted || volumePercent === 0) return "󰝟";
        if (volumePercent < 35) return "󰕿";
        if (volumePercent < 70) return "󰖀";
        return "󰕾";
    }

    function setVolume(percent, showOsd) {
        if (!available) return;
        const clamped = Math.max(0, Math.min(150, Math.round(percent)));
        sink.audio.volume = clamped / 100.0;
        if (clamped > 0 && sink.audio.muted) {
            sink.audio.muted = false;
        }
        if (showOsd) {
            ShellState.triggerOsd("volume", clamped, false, root.sinkName);
        }
    }

    function stepVolume(delta) {
        setVolume(root.volumePercent + delta, true);
    }

    function toggleMute(showOsd) {
        if (!available) return;
        const nextMuted = !sink.audio.muted;
        sink.audio.muted = nextMuted;
        if (showOsd !== false) {
            ShellState.triggerOsd("volume", root.volumePercent, nextMuted, root.sinkName);
        }
    }

    function selectSink(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function showCurrentOsd() {
        ShellState.triggerOsd("volume", root.volumePercent, root.muted, root.sinkName);
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../state"

Singleton {
    id: root

    readonly property var playersList: (Mpris.players && Mpris.players.values) ? Mpris.players.values : []

    readonly property var activePlayer: {
        if (!playersList || playersList.length === 0) return null;
        for (let i = 0; i < playersList.length; i++) {
            const p = playersList[i];
            if (p && p.isPlaying) return p;
        }
        return playersList[0];
    }

    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool isPlaying: hasPlayer && Boolean(activePlayer.isPlaying)

    // Keep music module & Cava visible for 30s after pausing
    property bool holdActive: false
    readonly property bool isPlayingOrHeld: isPlaying || (hasPlayer && holdActive)

    onIsPlayingChanged: {
        if (isPlaying) {
            pauseHoldTimer.stop();
            root.holdActive = true;
        } else if (hasPlayer && root.holdActive) {
            pauseHoldTimer.restart();
        } else {
            pauseHoldTimer.stop();
            root.holdActive = false;
        }
    }

    onHasPlayerChanged: {
        if (!hasPlayer) {
            pauseHoldTimer.stop();
            root.holdActive = false;
        }
    }

    Timer {
        id: pauseHoldTimer
        interval: 30000
        repeat: false
        onTriggered: root.holdActive = false
    }
    readonly property string title: (hasPlayer && activePlayer.trackTitle) ? activePlayer.trackTitle : "No active media"
    readonly property string artist: (hasPlayer && activePlayer.trackArtist) ? activePlayer.trackArtist : (hasPlayer ? (activePlayer.identity || "Player") : "Play audio or video")
    readonly property string album: (hasPlayer && activePlayer.trackAlbum) ? activePlayer.trackAlbum : ""
    readonly property string artUrl: (hasPlayer && activePlayer.trackArtUrl) ? activePlayer.trackArtUrl : ""
    readonly property string playerName: (hasPlayer && activePlayer.identity) ? activePlayer.identity : ""
    readonly property bool canGoNext: hasPlayer && Boolean(activePlayer.canGoNext)
    readonly property bool canGoPrevious: hasPlayer && Boolean(activePlayer.canGoPrevious)
    readonly property bool canToggle: hasPlayer && (Boolean(activePlayer.canTogglePlaying) || Boolean(activePlayer.canPlay) || Boolean(activePlayer.canPause))

    property real positionSec: 0
    readonly property real lengthSec: (hasPlayer && activePlayer.lengthSupported && activePlayer.length > 0) ? activePlayer.length : 0
    readonly property real progress: lengthSec > 0 ? Math.max(0, Math.min(1, positionSec / lengthSec)) : 0

    function formatTime(sec) {
        if (!sec || sec < 0 || !isFinite(sec)) return "0:00";
        const total = Math.floor(sec);
        const m = Math.floor(total / 60);
        const s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    function togglePlaying() {
        if (!activePlayer) return;
        activePlayer.togglePlaying();
    }

    function next() {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
    }

    function previous() {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
    }

    function restartOrPrevious() {
        if (!activePlayer) return;
        if (positionSec > 3.0 && activePlayer.canSeek) {
            activePlayer.position = 0;
            positionSec = 0;
        } else if (activePlayer.canGoPrevious) {
            activePlayer.previous();
        }
    }

    onActivePlayerChanged: {
        positionSec = (activePlayer && activePlayer.positionSupported) ? activePlayer.position : 0;
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.isPlaying && !ShellState.isCollapsed
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionSupported) {
                root.positionSec = root.activePlayer.position;
            }
        }
    }
}

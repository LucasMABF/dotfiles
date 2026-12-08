pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../state"
import "../theme"
import "MediaClassifier.js" as Classifier

Singleton {
    id: root

    // playerctld only proxies the other players: listing it would duplicate the active track
    readonly property var playersList: {
        const raw = (Mpris.players && Mpris.players.values) ? Mpris.players.values : [];
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const p = raw[i];
            if (!p) continue;
            if (String(p.dbusName || "").indexOf("playerctld") !== -1) continue;
            out.push(p);
        }
        return out;
    }

    function keyOf(p) { return p ? String(p.dbusName || p.identity || "") : ""; }

    // ── Stable player selection (see MediaClassifier.choosePlayer) ──
    property string currentKey: ""
    property string pinnedKey: ""          // set by cyclePlayer(); cleared when that player goes away

    readonly property var activePlayer: {
        const list = playersList;
        if (list.length === 0) return null;
        const states = [];
        for (let i = 0; i < list.length; i++) states.push({ key: keyOf(list[i]), isPlaying: Boolean(list[i].isPlaying) });
        const k = Classifier.choosePlayer(states, root.currentKey, root.pinnedKey);
        for (let j = 0; j < list.length; j++) if (keyOf(list[j]) === k) return list[j];
        return list[0];
    }
    onActivePlayerChanged: {
        // deferred: writing currentKey synchronously would re-enter the activePlayer binding
        const k = keyOf(activePlayer);
        if (activePlayer) Qt.callLater(function() { root.currentKey = k; });
        positionSec = (activePlayer && activePlayer.positionSupported) ? activePlayer.position : 0;
    }
    onPlayersListChanged: {
        if (root.pinnedKey) {
            let found = false;
            for (let i = 0; i < playersList.length; i++) if (keyOf(playersList[i]) === root.pinnedKey) found = true;
            if (!found) root.pinnedKey = "";
        }
    }

    function cyclePlayer() {
        const list = playersList;
        if (list.length < 2) return;
        let idx = 0;
        for (let i = 0; i < list.length; i++) if (list[i] === activePlayer) idx = i;
        const nxt = list[(idx + 1) % list.length];
        root.pinnedKey = keyOf(nxt);
        root.currentKey = root.pinnedKey;
    }

    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool isPlaying: hasPlayer && Boolean(activePlayer.isPlaying)
    readonly property int playerCount: playersList.length

    // Keep music module & Cava visible for 30s after pausing (and while the vinyl popover is open,
    // so a paused track can still be resumed from it)
    property bool holdActive: false
    readonly property bool isPlayingOrHeld: isPlaying || (hasPlayer && (holdActive || ShellState.mediaPopupOpen))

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

    Connections {
        target: ShellState
        function onMediaPopupOpenChanged() {
            // closing the popover on a paused track restarts the normal 30s grace period
            if (!ShellState.mediaPopupOpen && root.hasPlayer && !root.isPlaying) {
                root.holdActive = true;
                pauseHoldTimer.restart();
            }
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
    readonly property bool hasTrackArtist: hasPlayer && Boolean(activePlayer.trackArtist)
    readonly property string album: (hasPlayer && activePlayer.trackAlbum) ? activePlayer.trackAlbum : ""
    readonly property string artUrl: (hasPlayer && activePlayer.trackArtUrl) ? activePlayer.trackArtUrl : ""
    readonly property string playerName: (hasPlayer && activePlayer.identity) ? activePlayer.identity : ""
    readonly property bool canGoNext: hasPlayer && Boolean(activePlayer.canGoNext)
    readonly property bool canGoPrevious: hasPlayer && Boolean(activePlayer.canGoPrevious)
    readonly property bool canToggle: hasPlayer && (Boolean(activePlayer.canTogglePlaying) || Boolean(activePlayer.canPlay) || Boolean(activePlayer.canPause))
    readonly property bool canSeek: hasPlayer && Boolean(activePlayer.canSeek)

    property real positionSec: 0
    readonly property real lengthSec: (hasPlayer && activePlayer.lengthSupported && activePlayer.length > 0) ? activePlayer.length : 0
    readonly property real progress: lengthSec > 0 ? Math.max(0, Math.min(1, positionSec / lengthSec)) : 0

    // ── Music vs video classification ──
    readonly property var playerInfo: {
        if (!activePlayer) return null;
        const md = activePlayer.metadata || {};
        return {
            identity: activePlayer.identity || "",
            desktopEntry: activePlayer.desktopEntry || "",
            dbusName: activePlayer.dbusName || "",
            url: md["xesam:url"] || "",
            trackId: md["mpris:trackid"] || ""
        };
    }
    property var userRules: null           // ~/.config/dynamite/media-rules.json (optional)
    property var sourcePrefs: ({})         // ~/.local/state/dynamite/media-prefs.json
    readonly property var classification: Classifier.classify(playerInfo, userRules, sourcePrefs)
    readonly property bool isMusic: hasPlayer && classification.kind === "music"
    readonly property string sourceKey: classification.source
    readonly property string sourcePreference: (sourcePrefs && sourcePrefs[sourceKey]) ? sourcePrefs[sourceKey] : "auto"

    function setSourcePreference(pref) {
        if (!sourceKey) return;
        const next = Object.assign({}, root.sourcePrefs || {});
        if (pref === "music" || pref === "video") next[sourceKey] = pref;
        else delete next[sourceKey];
        root.sourcePrefs = next;
        prefsFile.setText(JSON.stringify(next, null, 2) + "\n");
    }

    // auto → music → video → auto
    function cycleSourcePreference() {
        const order = ["auto", "music", "video"];
        const nxt = order[(order.indexOf(sourcePreference) + 1) % order.length];
        setSourcePreference(nxt);
        const label = nxt === "auto" ? "automático" : (nxt === "music" ? "sempre música" : "sempre vídeo");
        Quickshell.execDetached([ThemeService.ctlPath, "notify", "Mídia", "Fonte \"" + sourceKey + "\": " + label]);
        return nxt;
    }

    FileView {
        id: prefsFile
        path: ThemeService.stateDir + "/media-prefs.json"
        watchChanges: true
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try { root.sourcePrefs = JSON.parse(prefsFile.text() || "{}") || {}; }
            catch (e) { root.sourcePrefs = {}; }
        }
        onFileChanged: prefsFile.reload()
    }

    FileView {
        id: rulesFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (ThemeService.homeDir + "/.config")) + "/dynamite/media-rules.json"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: {
            try { root.userRules = JSON.parse(rulesFile.text() || "{}"); }
            catch (e) { console.warn("[Dynamite] invalid media-rules.json:", e); root.userRules = null; }
        }
        onFileChanged: rulesFile.reload()
    }

    // Vinyl angle lives here so closing / reopening the popover keeps it
    property real vinylAngle: 0

    function formatTime(sec) {
        if (!sec || sec < 0 || !isFinite(sec)) return "0:00";
        const total = Math.floor(sec);
        const m = Math.floor(total / 60);
        const s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    function togglePlaying() {
        if (!activePlayer || !canToggle) return;
        if (activePlayer.canTogglePlaying) activePlayer.togglePlaying();
        else if (activePlayer.isPlaying && activePlayer.canPause) activePlayer.pause();
        else if (!activePlayer.isPlaying && activePlayer.canPlay) activePlayer.play();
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

    Timer {
        interval: 1000
        repeat: true
        running: root.isPlaying && (!ShellState.isCollapsed || ShellState.mediaPopupOpen)
        triggeredOnStart: true
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionSupported) {
                root.positionSec = root.activePlayer.position;
            }
        }
    }
}

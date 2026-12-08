.pragma library

// Conservative music-vs-video classifier for MPRIS players.
//
// MPRIS has no universal "this is music" flag, so this combines, in order:
//   1. a manual per-source preference (user choice always wins)
//   2. the media URL (xesam:url) host / file extension, when the player exposes it
//   3. the MPRIS track id scheme (e.g. spotify:track vs spotify:episode)
//   4. the player identity (dedicated music players only)
// Title / artist / cover art are NEVER used as proof: browsers and generic players
// fill them for videos too. Anything not covered by an explicit rule is "unknown",
// and only "music" shows the vinyl.
//
// Result: { kind: "music" | "video" | "other" | "unknown", reason: string, source: string }

var DEFAULT_RULES = {
    // Matched against desktopEntry / identity / dbus name (lower-case substring).
    musicPlayers: [
        "spotify", "spotify_player", "spotifyd", "ncspot", "rhythmbox", "lollypop", "amberol",
        "elisa", "strawberry", "clementine", "quodlibet", "audacious", "cmus", "mpd", "mpdris",
        "deadbeef", "tauon", "g4music", "gapless", "harmonoid", "cider", "feishin",
        "sublime-music", "tidal-hifi", "termusic", "musikcube", "youtube-music", "pear-desktop",
        "museeks", "sonixd", "supersonic", "euphonica", "plexamp"
    ],
    videoPlayers: ["celluloid", "totem", "org.gnome.totem", "haruna", "smplayer", "kodi", "showtime", "clapper", "stremio", "jellyfin"],
    // Players that can play both: only URL / file evidence decides.
    genericPlayers: ["mpv", "vlc", "firefox", "zen", "chromium", "chrome", "brave", "vivaldi", "edge", "librewolf", "floorp", "kdeconnect", "plasma-browser-integration"],
    musicHosts: [
        "music.youtube.com", "open.spotify.com", "soundcloud.com", "bandcamp.com", "music.apple.com",
        "deezer.com", "listen.tidal.com", "tidal.com", "music.amazon.", "pandora.com", "last.fm",
        "music.yandex.", "qobuz.com", "napster.com", "audiomack.com", "mixcloud.com"
    ],
    videoHosts: [
        "youtube.com", "youtu.be", "twitch.tv", "netflix.com", "primevideo.com", "disneyplus.com",
        "vimeo.com", "max.com", "hbomax.com", "hulu.com", "crunchyroll.com", "dailymotion.com",
        "globoplay.globo.com", "tv.apple.com", "kick.com", "odysee.com", "peertube"
    ],
    audioExtensions: ["mp3", "flac", "ogg", "oga", "opus", "m4a", "aac", "wav", "wv", "ape", "alac", "aiff", "dsf"],
    videoExtensions: ["mkv", "mp4", "webm", "avi", "mov", "m4v", "wmv", "flv", "ts", "m2ts", "mpg", "mpeg", "3gp"]
};

function lc(v) { return String(v === undefined || v === null ? "" : v).toLowerCase(); }

function anyMatch(haystack, needles) {
    for (var i = 0; i < needles.length; i++) {
        if (needles[i] && haystack.indexOf(lc(needles[i])) !== -1) return needles[i];
    }
    return "";
}

function mergeRules(base, extra) {
    var out = {};
    for (var k in base) out[k] = base[k].slice();
    if (extra && typeof extra === "object") {
        for (var k2 in extra) {
            if (Array.isArray(extra[k2])) {
                // "replace:<key>" fully replaces a list; otherwise lists are extended
                if (k2.indexOf("replace:") === 0) out[k2.slice(8)] = extra[k2].slice();
                else out[k2] = (out[k2] || []).concat(extra[k2]);
            }
        }
    }
    return out;
}

// Stable key used for manual preferences: desktop entry, else identity, else bus name.
function sourceKey(info) {
    var de = lc(info && info.desktopEntry);
    if (de) return de;
    var id = lc(info && info.identity);
    if (id) return id;
    return lc(info && info.dbusName).replace(/^org\.mpris\.mediaplayer2\./, "").replace(/\.instance.*$/, "");
}

function urlHost(url) {
    var m = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#:]+)/i.exec(String(url || ""));
    return m ? lc(m[1]) : "";
}

function hostMatches(host, list) {
    for (var i = 0; i < list.length; i++) {
        var h = lc(list[i]);
        if (!h) continue;
        if (h.charAt(h.length - 1) === ".") {           // prefix rule, e.g. "music.amazon."
            if (host.indexOf(h) === 0 || host.indexOf("." + h) !== -1) return list[i];
        } else if (host === h || host.slice(-(h.length + 1)) === "." + h) {
            return list[i];
        } else if (h.indexOf(".") === -1 && host.indexOf(h) !== -1) {  // bare keyword, e.g. "peertube"
            return list[i];
        }
    }
    return "";
}

function urlExtension(url) {
    var path = String(url || "").split(/[?#]/)[0];
    var m = /\.([a-z0-9]{1,5})$/i.exec(path);
    return m ? lc(m[1]) : "";
}

// info: { identity, desktopEntry, dbusName, url, trackId }
// overrides: { "<sourceKey>": "music" | "video" | "auto" }
function classify(info, rulesExtra, overrides) {
    var rules = mergeRules(DEFAULT_RULES, rulesExtra);
    var key = sourceKey(info);
    var result = function(kind, reason) { return { kind: kind, reason: reason, source: key }; };

    if (!info) return result("unknown", "sem player");

    var pref = overrides ? overrides[key] : undefined;
    if (pref === "music" || pref === "video") return result(pref, "preferência manual");

    var url = String(info.url || "");
    var host = urlHost(url);
    if (host) {
        // music hosts are checked first: music.youtube.com must beat youtube.com
        var mh = hostMatches(host, rules.musicHosts);
        if (mh) return result("music", "site de música (" + host + ")");
        var vh = hostMatches(host, rules.videoHosts);
        if (vh) return result("video", "site de vídeo (" + host + ")");
    }
    var ext = urlExtension(url);
    if (ext) {
        if (rules.audioExtensions.indexOf(ext) !== -1) return result("music", "arquivo de áudio (." + ext + ")");
        if (rules.videoExtensions.indexOf(ext) !== -1) return result("video", "arquivo de vídeo (." + ext + ")");
    }

    var trackId = lc(info.trackId);
    if (trackId.indexOf("spotify:episode") !== -1 || trackId.indexOf("/episode/") !== -1) {
        return result("other", "episódio de podcast");
    }
    if (trackId.indexOf("spotify:ad") !== -1) return result("other", "anúncio");

    var ident = [lc(info.desktopEntry), lc(info.identity), lc(info.dbusName)].join(" ");
    // generic players first: a browser called "Firefox" must never match a music rule by accident
    var gp = anyMatch(ident, rules.genericPlayers);
    if (gp) return result("unknown", "player genérico sem URL conclusiva (" + gp + ")");
    var mp = anyMatch(ident, rules.musicPlayers);
    if (mp) return result("music", "player de música (" + mp + ")");
    var vp = anyMatch(ident, rules.videoPlayers);
    if (vp) return result("video", "player de vídeo (" + vp + ")");

    return result("unknown", "sem regra para esta fonte");
}

// Stable player choice:
//  - a manually pinned player wins while it exists
//  - the currently shown player is kept while it plays
//  - otherwise the first playing player is taken
//  - with nothing playing, the shown player stays (so a paused track can be resumed)
// players: [{ key, isPlaying }], returns the chosen key or "".
function choosePlayer(players, currentKey, pinnedKey) {
    if (!players || players.length === 0) return "";
    var byKey = {};
    for (var i = 0; i < players.length; i++) byKey[players[i].key] = players[i];
    if (pinnedKey && byKey[pinnedKey]) return pinnedKey;
    if (currentKey && byKey[currentKey] && byKey[currentKey].isPlaying) return currentKey;
    for (var j = 0; j < players.length; j++) {
        if (players[j].isPlaying) return players[j].key;
    }
    if (currentKey && byKey[currentKey]) return currentKey;
    return players[0].key;
}

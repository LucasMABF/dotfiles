// Run: node --test tests/media_classifier.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const src = readFileSync(new URL("../stow/quickshell/.config/quickshell/services/MediaClassifier.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(src, ctx);
const { classify, choosePlayer, sourceKey } = ctx;

const kind = (info, extra, ov) => classify(info, extra, ov).kind;

test("dedicated music players are music", () => {
    assert.equal(kind({ identity: "Spotify", desktopEntry: "spotify", dbusName: "org.mpris.MediaPlayer2.spotify", trackId: "spotify:track:abc" }), "music");
    assert.equal(kind({ identity: "Music Player Daemon", dbusName: "org.mpris.MediaPlayer2.mpd" }), "music");
});

test("spotify podcasts and ads are not music", () => {
    assert.equal(kind({ identity: "Spotify", desktopEntry: "spotify", trackId: "spotify:episode:xyz" }), "other");
    assert.equal(kind({ identity: "Spotify", desktopEntry: "spotify", trackId: "spotify:ad:1" }), "other");
});

test("browser without URL is ambiguous even with title/artist/cover", () => {
    const r = classify({ identity: "Mozilla Firefox", desktopEntry: "firefox", dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_53", title: "Song", artist: "Band", artUrl: "file:///x.png" });
    assert.equal(r.kind, "unknown");
});

test("browser URL decides: YouTube Music vs YouTube", () => {
    const b = { identity: "Chromium", desktopEntry: "chromium" };
    assert.equal(kind({ ...b, url: "https://music.youtube.com/watch?v=1" }), "music");
    assert.equal(kind({ ...b, url: "https://www.youtube.com/watch?v=1" }), "video");
    assert.equal(kind({ ...b, url: "https://open.spotify.com/track/1" }), "music");
    assert.equal(kind({ ...b, url: "https://www.twitch.tv/x" }), "video");
    assert.equal(kind({ ...b, url: "https://example.org/page" }), "unknown");
});

test("host matching is suffix-safe", () => {
    const b = { identity: "Chromium" };
    assert.equal(kind({ ...b, url: "https://notyoutube.com.evil.net/x" }), "unknown");
    assert.equal(kind({ ...b, url: "https://artist.bandcamp.com/track/x" }), "music");
    assert.equal(kind({ ...b, url: "https://music.amazon.com.br/x" }), "music");
});

test("generic local players use file extension", () => {
    assert.equal(kind({ identity: "mpv", url: "file:///home/u/Music/a.flac" }), "music");
    assert.equal(kind({ identity: "mpv", url: "file:///home/u/Videos/a.mkv" }), "video");
    assert.equal(kind({ identity: "VLC media player", url: "file:///x/y" }), "unknown");
});

test("video players are video", () => {
    assert.equal(kind({ identity: "Celluloid", desktopEntry: "io.github.celluloid_player.Celluloid" }), "video");
});

test("manual preference per source wins", () => {
    const fx = { identity: "Mozilla Firefox", desktopEntry: "firefox", url: "https://www.youtube.com/watch?v=1" };
    assert.equal(kind(fx, null, { firefox: "music" }), "music");
    assert.equal(kind(fx, null, { firefox: "auto" }), "video");
    assert.equal(kind({ identity: "Spotify", desktopEntry: "spotify" }, null, { spotify: "video" }), "video");
});

test("user rules extend or replace lists", () => {
    const p = { identity: "MyPlayer", desktopEntry: "myplayer" };
    assert.equal(kind(p), "unknown");
    assert.equal(kind(p, { musicPlayers: ["myplayer"] }), "music");
    assert.equal(kind({ identity: "Spotify" }, { "replace:musicPlayers": [] }), "unknown");
});

test("missing player / sourceKey fallbacks", () => {
    assert.equal(classify(null).kind, "unknown");
    assert.equal(sourceKey({ dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_53" }), "firefox");
});

test("player selection is stable", () => {
    const P = (key, isPlaying) => ({ key, isPlaying });
    assert.equal(choosePlayer([], "a", ""), "");
    // current keeps focus while playing, even if another starts
    assert.equal(choosePlayer([P("a", true), P("b", true)], "b", ""), "b");
    // current paused, other playing -> switch
    assert.equal(choosePlayer([P("a", false), P("b", true)], "a", ""), "b");
    // nothing playing -> keep paused current (resume stays reachable)
    assert.equal(choosePlayer([P("a", false), P("b", false)], "b", ""), "b");
    // current closed -> first playing or first
    assert.equal(choosePlayer([P("a", false), P("c", true)], "gone", ""), "c");
    assert.equal(choosePlayer([P("a", false)], "gone", ""), "a");
    // pin wins while it exists
    assert.equal(choosePlayer([P("a", true), P("b", false)], "a", "b"), "b");
    assert.equal(choosePlayer([P("a", true)], "a", "b"), "a");
});

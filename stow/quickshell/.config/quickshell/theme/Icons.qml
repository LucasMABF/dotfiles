pragma Singleton

import QtQuick
import Quickshell

// Central icon map for Dynamite. Every glyph is a Material Design codepoint from the
// Nerd Font already used by the shell (ThemeService.iconFont), so new modules reuse the
// exact same icon family as the existing island / control center. New code must look
// icons up here instead of embedding literal glyphs.
Singleton {
    id: root

    function g(cp) { return String.fromCodePoint(cp); }

    // ── Generic UI ──
    readonly property string close: g(0xF0156)
    readonly property string check: g(0xF012C)
    readonly property string search: g(0xF0349)
    readonly property string refresh: g(0xF0450)
    readonly property string trash: g(0xF01B4)
    readonly property string chevronLeft: g(0xF0141)
    readonly property string chevronRight: g(0xF0142)
    readonly property string chevronDown: g(0xF0140)
    readonly property string chevronUp: g(0xF0143)
    readonly property string settings: g(0xF0493)
    readonly property string home: g(0xF02DC)
    readonly property string dashboard: g(0xF056E)
    readonly property string apps: g(0xF003B)
    readonly property string palette: g(0xF03D8)
    readonly property string wallpaper: g(0xF0E09)
    readonly property string lock: g(0xF033E)
    readonly property string link: g(0xF0337)
    readonly property string linkOff: g(0xF0338)
    readonly property string eye: g(0xF0208)
    readonly property string eyeOff: g(0xF0209)
    readonly property string star: g(0xF04CE)
    readonly property string save: g(0xF0193)
    readonly property string calendar: g(0xF00ED)
    readonly property string mapMarker: g(0xF034E)
    readonly property string bell: g(0xF009A)
    readonly property string power: g(0xF0425)

    // ── Media ──
    readonly property string play: g(0xF040A)
    readonly property string pause: g(0xF03E4)
    readonly property string next: g(0xF04AD)
    readonly property string previous: g(0xF04AE)
    readonly property string music: g(0xF0388)
    readonly property string musicNote: g(0xF075A)
    readonly property string album: g(0xF0025)

    // ── Connectivity (same glyphs as NetworkBluetoothService / ControlCenterView) ──
    readonly property string wifiOff: g(0xF092D)
    readonly property string wifiNone: g(0xF092F)
    readonly property string ethernet: g(0xF0200)
    readonly property string bluetooth: g(0xF00AF)
    readonly property string bluetoothOff: g(0xF00B2)
    readonly property string bluetoothConnected: g(0xF00B1)
    readonly property string bluetoothAudio: g(0xF00B0)
    readonly property string headphones: g(0xF02CB)
    readonly property string keyboard: g(0xF030C)
    readonly property string mouse: g(0xF037D)
    readonly property string phone: g(0xF011C)
    readonly property string speaker: g(0xF04C3)
    readonly property string gamepad: g(0xF0297)

    // signal 0..100 → nf-md wifi-strength-{1..4}[-lock]
    function wifi(signal, secured) {
        const bases = [0xF091F, 0xF0922, 0xF0925, 0xF0928];
        const lvl = signal >= 75 ? 3 : (signal >= 50 ? 2 : (signal >= 25 ? 1 : 0));
        return g(bases[lvl] + (secured ? 2 : 0));
    }

    // BlueZ `Icon` property (freedesktop icon names) → glyph
    function bluetoothDevice(iconName) {
        const n = String(iconName || "");
        if (n.indexOf("headset") !== -1 || n.indexOf("headphone") !== -1) return headphones;
        if (n.indexOf("audio") !== -1 || n.indexOf("speaker") !== -1) return speaker;
        if (n.indexOf("keyboard") !== -1) return keyboard;
        if (n.indexOf("mouse") !== -1 || n.indexOf("tablet") !== -1) return mouse;
        if (n.indexOf("phone") !== -1) return phone;
        if (n.indexOf("joypad") !== -1 || n.indexOf("gaming") !== -1) return gamepad;
        return bluetooth;
    }

    // ── Weather (WMO weather codes, as returned by Open-Meteo) ──
    readonly property string thermometer: g(0xF050F)
    readonly property string humidity: g(0xF058E)
    readonly property string wind: g(0xF059D)
    readonly property string umbrella: g(0xF054A)

    function weather(code, isDay) {
        const c = Number(code);
        if (c === 0 || c === 1) return isDay ? g(0xF0599) : g(0xF0594);
        if (c === 2) return isDay ? g(0xF0595) : g(0xF0F31);
        if (c === 3) return g(0xF0590);
        if (c === 45 || c === 48) return g(0xF0591);
        if (c >= 51 && c <= 57) return g(0xF0597);
        if ((c >= 61 && c <= 63) || c === 80 || c === 81) return g(0xF0597);
        if (c === 65 || c === 82) return g(0xF0596);
        if (c === 66 || c === 67) return g(0xF067F);
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return g(0xF0598);
        if (c >= 95) return g(0xF0593);
        return g(0xF0590);
    }

    // ── Activity / Display ──
    readonly property string chart: g(0xF0128)
    readonly property string clock: g(0xF0150)
    readonly property string monitor: g(0xF0379)
    readonly property string monitors: g(0xF037A)
}

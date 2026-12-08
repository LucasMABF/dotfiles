import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import "../theme"
import "../state"
import "../services"

// macOS-style top menu bar living inside Hyprland's top outer gap (ThemeService.edgeGap)
Item {
    id: root

    readonly property alias leftHitItem: leftCluster
    readonly property alias rightHitItem: rightCluster
    readonly property alias dateHitItem: datePill
    readonly property alias mediaHitItem: mediaPill

    readonly property int wsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id)
        ? Hyprland.focusedWorkspace.id : 1
    property string kbLayoutCode: "US"
    property bool inSpecialWs: Boolean(
        Hyprland.focusedMonitor
        && Hyprland.focusedMonitor.lastIpcObject
        && Hyprland.focusedMonitor.lastIpcObject.specialWorkspace
        && String(Hyprland.focusedMonitor.lastIpcObject.specialWorkspace.name || "").length > 0
    )

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return;
            if (event.name === "activelayout") {
                const parts = String(event.data || "").split(",");
                const lname = (parts.length > 1 ? parts[1] : parts[0]).toLowerCase();
                const nextCode = lname.indexOf("portuguese") !== -1 || lname.indexOf("brazil") !== -1 || lname.indexOf("br") !== -1 ? "BR" : "US";
                if (root.kbLayoutCode !== nextCode) {
                    root.kbLayoutCode = nextCode;
                    Quickshell.execDetached(["notify-send", "Keyboard Layout", nextCode === "BR" ? "Portuguese (ABNT2)" : "English (US International)"]);
                }
            }
            if (event.name === "activespecial" || event.name === "activespecialv2") {
                const d = String(event.data || "");
                root.inSpecialWs = d.indexOf("special:") === 0;
            }
        }
    }
    property int _prevWsId: -1
    onWsIdChanged: {
        if (_prevWsId !== -1 && wsId !== _prevWsId && ThemeService.pacmanSoundEnabled && ThemeService.pacmanSoundVolume > 0.01) {
            Quickshell.execDetached(["pw-play", "--volume", String(ThemeService.pacmanSoundVolume), "/home/dan/.config/quickshell/assets/pacman-waka.wav"]);
        }
        _prevWsId = wsId;
    }
    Component.onCompleted: _prevWsId = wsId

    SystemClock {
        id: barClock
        precision: SystemClock.Minutes
    }

    readonly property string enDateStr: {
        const d = barClock.date;
        const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()];
    }
    readonly property string enTimeStr: Qt.formatTime(barClock.date, "HH:mm")
    // When Cava takes over the center island, the clock pushes the date up into this slot
    readonly property bool showTimeInsteadOfDate: MediaService.isPlayingOrHeld && CavaService.available

    property bool bgAppsExpanded: false
    property bool tailscaleUp: false
    property bool sunshineUp: false
    property bool openclawUp: false

    Process {
        id: svcProbe
        command: ["sh", "-c", "ts=0; if [ -S \"/run/user/$(id -u)/tailscaled.sock\" ] && [ -x /home/dan/.local/opt/tailscale/tailscale ]; then /home/dan/.local/opt/tailscale/tailscale --socket=\"/run/user/$(id -u)/tailscaled.sock\" status --json 2>/dev/null | grep -qE '\"BackendState\":[[:space:]]*\"Running\"' && ts=1; fi; if [ \"$ts\" = \"0\" ] && command -v tailscale >/dev/null 2>&1; then tailscale status --json 2>/dev/null | grep -qE '\"BackendState\":[[:space:]]*\"Running\"' && ts=1; fi; ss=$(pgrep -x sunshine >/dev/null 2>&1 && echo 1 || echo 0); oc=$( (systemctl --user is-active --quiet openclaw-gateway.service 2>/dev/null || pgrep -f 'openclaw/dist/index\\.js[[:space:]]+gateway' >/dev/null 2>&1) && echo 1 || echo 0); echo \"${ts}:${ss}:${oc}\""]
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim().split(":");
                if (p.length >= 3) {
                    root.tailscaleUp = (p[0] === "1");
                    root.sunshineUp = (p[1] === "1");
                    root.openclawUp = (p[2] === "1");
                }
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: svcProbe.running = true
    }

    function svcVectorSvg(kind, active, hovered) {
        const fg = hovered ? String(ThemeService.accent) : (active ? String(ThemeService.text) : String(ThemeService.textSecondary));
        const a2 = active ? String(ThemeService.accentSecondary) : String(ThemeService.textSecondary);
        let body = "";
        if (kind === "tailscale") {
            body = `
              <circle cx="16" cy="20" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="32" cy="20" r="4.8" fill="${fg}"/>
              <circle cx="48" cy="20" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="16" cy="34" r="4.8" fill="${fg}"/>
              <circle cx="32" cy="34" r="4.8" fill="${a2}"/>
              <circle cx="48" cy="34" r="4.8" fill="${fg}"/>
              <circle cx="16" cy="48" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="32" cy="48" r="4.8" fill="${fg}"/>
              <circle cx="48" cy="48" r="4.8" fill="${fg}" opacity="0.45"/>
            `;
        } else if (kind === "sunshine") {
            body = `
              <circle cx="32" cy="32" r="11" fill="none" stroke="${fg}" stroke-width="4.2"/>
              <path d="M32 8v7M32 49v7M8 32h7M49 32h7M15 15l5 5M44 44l5 5M49 15l-5 5M20 44l-5 5" stroke="${a2}" stroke-width="4.2" stroke-linecap="round"/>
            `;
        } else if (kind === "openclaw") {
            body = `
              <g transform="translate(32, 32) scale(0.88) translate(-32, -32)">
                <path d="M10.5 47.5 C9.5 43.5 13 39.5 17.8 40.2 L21.2 45.8 C17.5 50 11.8 51 10.5 47.5 Z" fill="${a2}"/>
                <path d="M17.5 41.5 C14.5 31 19.5 17.5 31 12.5 C41.5 8 52 12 54.5 20.5 C55.1 22.4 52.8 23.6 51.2 22.1 C47.2 18.4 40.5 18.2 35.2 21.8 C31 24.6 29.2 28.8 29.8 33 L22.8 44.5 C20.2 44.5 18.3 43.3 17.5 41.5 Z" fill="${fg}"/>
                <path d="M26 46 L32.2 35.8 C36.5 38 43.2 37.8 48 33.5 C49.6 32 51.9 33.2 51.2 35.3 C48.5 43.2 39.2 49 30.2 47.6 C28.5 47.3 27 46.7 26 46 Z" fill="${a2}"/>
              </g>
            `;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function isVisibleTrayItem(item) {
        if (!item) return false;
        const id = (item.id ? String(item.id) : "").toLowerCase();
        const title = (item.title ? String(item.title) : "").toLowerCase();
        const key = id + " " + title;
        if (key.indexOf("nm-applet") !== -1 || key.indexOf("networkmanager") !== -1) return false;
        return true;
    }

    function hasVisibleTrayItems() {
        if (!SystemTray.items || !SystemTray.items.values) return false;
        const list = SystemTray.items.values;
        for (let i = 0; i < list.length; i++) {
            if (isVisibleTrayItem(list[i])) return true;
        }
        return false;
    }

    function trayItemInfo(item) {
        const id = ((item && item.id) ? String(item.id) : "");
        const title = ((item && item.title) ? String(item.title) : "");
        const tip = ((item && item.tooltipTitle) ? String(item.tooltipTitle) : "");
        const ic = ((item && item.icon) ? String(item.icon) : "");
        const key = (id + " " + title + " " + tip + " " + ic).toLowerCase();
        if (key.indexOf("vesktop") !== -1) return { key: "vesktop", label: "Vesktop" };
        if (key.indexOf("discord") !== -1) return { key: "discord", label: "Discord" };
        if (key.indexOf("antigravity") !== -1 || id.toLowerCase().indexOf("chrome_status_icon") !== -1) return { key: "antigravity", label: "Antigravity" };
        if (key.indexOf("spotify") !== -1) return { key: "spotify", label: "Spotify" };
        if (key.indexOf("obs") !== -1) return { key: "obs", label: "OBS" };
        const raw = tip || title || id || "App";
        return { key: (id || title || raw).toLowerCase(), label: raw };
    }

    function trayVectorSvg(item, hovered) {
        const id = ((item && item.id) ? String(item.id) : "").toLowerCase();
        const title = ((item && item.title) ? String(item.title) : "").toLowerCase();
        const tipTitle = ((item && item.tooltipTitle) ? String(item.tooltipTitle) : "").toLowerCase();
        const tipDesc = ((item && item.tooltipDescription) ? String(item.tooltipDescription) : "").toLowerCase();
        const ic = ((item && item.icon) ? String(item.icon) : "").toLowerCase();
        const key = id + " " + title + " " + tipTitle + " " + tipDesc + " " + ic;
        const fg = hovered ? String(ThemeService.accent) : String(ThemeService.text);
        const a2 = String(ThemeService.accentSecondary);

        let body = "";
        if (key.indexOf("discord") !== -1 || key.indexOf("vesktop") !== -1) {
            body = `
              <g transform="translate(5, 8) scale(2.25)">
                <path fill="${fg}" d="M20.317 4.37a19.791 19.791 0 0 0-4.885-1.515.074.074 0 0 0-.079.037c-.21.375-.444.864-.608 1.25a18.27 18.27 0 0 0-5.487 0 12.64 12.64 0 0 0-.617-1.25.077.077 0 0 0-.079-.037A19.736 19.736 0 0 0 3.677 4.37a.07.07 0 0 0-.032.027C.533 9.046-.32 13.58.099 18.057a.082.082 0 0 0 .031.057 19.9 19.9 0 0 0 5.993 3.03.078.078 0 0 0 .084-.028c.462-.63.874-1.295 1.226-1.994a.076.076 0 0 0-.041-.106 13.107 13.107 0 0 1-1.872-.892.077.077 0 0 1-.008-.128 10.2 10.2 0 0 0 .372-.292.074.074 0 0 1 .077-.01c3.928 1.793 8.18 1.793 12.062 0a.074.074 0 0 1 .078.01c.12.098.246.198.373.292a.077.077 0 0 1-.006.127 12.299 12.299 0 0 1-1.873.892.077.077 0 0 0-.041.107c.36.698.772 1.362 1.225 1.993a.076.076 0 0 0 .084.028 19.839 19.839 0 0 0 6.002-3.03.077.077 0 0 0 .032-.054c.5-5.177-.838-9.674-3.549-13.66a.061.061 0 0 0-.031-.03zM8.02 15.33c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.956-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.956 2.418-2.157 2.418zm7.975 0c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.955-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.946 2.418-2.157 2.418z"/>
              </g>
            `;
        } else if (key.indexOf("antigravity") !== -1 || id.indexOf("chrome_status_icon") !== -1) {
            body = `
              <path d="M32 8L53 52H42L32 30L22 52H11L32 8Z" fill="${fg}"/>
              <path d="M23 42Q32 36.5 41 42" fill="none" stroke="${a2}" stroke-width="4" stroke-linecap="round"/>
            `;
        } else if (key.indexOf("tailscale") !== -1) {
            body = `
              <circle cx="16" cy="20" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="32" cy="20" r="4.8" fill="${fg}"/>
              <circle cx="48" cy="20" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="16" cy="34" r="4.8" fill="${fg}"/>
              <circle cx="32" cy="34" r="4.8" fill="${a2}"/>
              <circle cx="48" cy="34" r="4.8" fill="${fg}"/>
              <circle cx="16" cy="48" r="4.8" fill="${fg}" opacity="0.45"/>
              <circle cx="32" cy="48" r="4.8" fill="${fg}"/>
              <circle cx="48" cy="48" r="4.8" fill="${fg}" opacity="0.45"/>
            `;
        } else if (key.indexOf("sunshine") !== -1) {
            body = `
              <circle cx="32" cy="32" r="11" fill="none" stroke="${fg}" stroke-width="4.2"/>
              <path d="M32 8v7M32 49v7M8 32h7M49 32h7M15 15l5 5M44 44l5 5M49 15l-5 5M20 44l-5 5" stroke="${a2}" stroke-width="4.2" stroke-linecap="round"/>
            `;
        } else if (key.indexOf("spotify") !== -1) {
            body = `
              <circle cx="32" cy="32" r="22" fill="none" stroke="${fg}" stroke-width="4"/>
              <path d="M19 26c8.5-2.5 18.5-2 26 1.6M21.5 34c7-2 15-1.5 21 1.4M24 41.5c5.2-1.4 11.2-1 16 1.1" fill="none" stroke="${fg}" stroke-width="3.6" stroke-linecap="round"/>
            `;
        } else if (key.indexOf("obs") !== -1) {
            body = `
              <circle cx="32" cy="32" r="21" fill="none" stroke="${fg}" stroke-width="4.2"/>
              <circle cx="32" cy="22" r="6" fill="none" stroke="${fg}" stroke-width="3.2"/>
              <circle cx="23" cy="37" r="6" fill="none" stroke="${fg}" stroke-width="3.2"/>
              <circle cx="41" cy="37" r="6" fill="none" stroke="${fg}" stroke-width="3.2"/>
            `;
        } else {
            return "";
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function pacmanVectorSvg(isActive, isOccupied, ghostColor, hovered, powerUp) {
        let body = "";
        if (isActive) {
            if (powerUp) {
                body = `
                  <path d="M31 32 L53 18 A26 26 0 1 0 53 46 Z" fill="#fef3c7" stroke="#ffffff" stroke-width="2.4" stroke-linejoin="round"/>
                  <circle cx="34" cy="17.5" r="3.2" fill="#0f172a"/>
                  <circle cx="57" cy="32" r="4.5" fill="#fef3c7"/>
                `;
            } else {
                body = `
                  <path d="M32 32 L54 19 A25 25 0 1 0 54 45 Z" fill="#fde68a"/>
                  <circle cx="35" cy="18" r="3.2" fill="#0f172a"/>
                `;
            }
        } else if (isOccupied) {
            if (powerUp) {
                // Frightened blue ghost with wavy mouth
                body = `
                  <path d="M12 31 C12 18 20 10 32 10 C44 10 52 18 52 31 L52 52 L45.5 46 L39 52 L32 46 L25 52 L18.5 46 L12 52 Z" fill="#3b59c8"/>
                  <rect x="21" y="24" width="6" height="6" rx="1.5" fill="#f8fafc"/>
                  <rect x="37" y="24" width="6" height="6" rx="1.5" fill="#f8fafc"/>
                  <path d="M18 40 L23 36 L28 40 L32 36 L36 40 L41 36 L46 40" fill="none" stroke="#f8fafc" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>
                `;
            } else {
                body = `
                  <path d="M12 31 C12 18 20 10 32 10 C44 10 52 18 52 31 L52 52 L45.5 46 L39 52 L32 46 L25 52 L18.5 46 L12 52 Z" fill="${ghostColor}"/>
                  <ellipse cx="24" cy="27" rx="5.2" ry="6.4" fill="#ffffff"/>
                  <ellipse cx="40" cy="27" rx="5.2" ry="6.4" fill="#ffffff"/>
                  <circle cx="25.5" cy="27.5" r="2.6" fill="#0f172a"/>
                  <circle cx="41.5" cy="27.5" r="2.6" fill="#0f172a"/>
                `;
            }
        } else {
            const dotCol = powerUp ? "#fef3c7" : (hovered ? String(ThemeService.accent) : String(ThemeService.textSecondary));
            const op = (hovered || powerUp) ? "0.9" : "0.45";
            body = `<circle cx="32" cy="32" r="5.5" fill="${dotCol}" opacity="${op}"/>`;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function switchWorkspace(id) {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
        } else {
            Hyprland.dispatch("workspace " + id);
        }
    }

    function hasWindowsInWs(id) {
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return false;
        const list = Hyprland.workspaces.values;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && w.id === id) return true;
        }
        return false;
    }

    readonly property string activeAppLabel: {
        const tl = Hyprland.activeToplevel;
        if (!tl) return "Desktop";
        let raw = "";
        if (tl.wayland && tl.wayland.appId) {
            raw = String(tl.wayland.appId);
        } else if (tl.title) {
            raw = String(tl.title);
        }
        if (!raw) return "Desktop";
        // Strip reverse-DNS prefix (e.g. org.mozilla.firefox -> firefox)
        const parts = raw.split(".");
        const shortName = parts.length > 1 && parts[parts.length - 1].length > 0
            ? parts[parts.length - 1]
            : raw;
        return shortName.charAt(0).toUpperCase() + shortName.slice(1);
    }

    // 5% translucent backdrop spanning the top gap (paired with Hyprland layer blur)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.05)

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Qt.rgba(ThemeService.border.r, ThemeService.border.g, ThemeService.border.b, 0.20)
        }
    }

    // ── LEFT CLUSTER: System Logo + Active App + Menu Items ──
    Row {
        id: leftCluster
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        spacing: 2

        // System / Launcher Logo
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: Math.max(16, root.height - 4)
            radius: 5
            color: logoMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰣇"
                font.family: ThemeService.iconFont
                font.pixelSize: 13
                color: ThemeService.text
            }

            MouseArea {
                id: logoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleState("launcher", "apps")
            }
        }

        // Active Application Name (bold, macOS style)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(132, activeAppTxt.implicitWidth + 12)
            height: Math.max(16, root.height - 4)
            radius: 5
            color: appMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            Text {
                id: activeAppTxt
                anchors.centerIn: parent
                width: Math.min(120, implicitWidth)
                elide: Text.ElideRight
                text: root.activeAppLabel
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontTiny
                font.weight: Font.Bold
                color: ThemeService.text
            }

            MouseArea {
                id: appMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleState("expanded", "")
            }
        }

        // Mini Now Playing (icon pops in, then title — artist types out progressively; stays 30s after pausing)
        Rectangle {
            id: mediaPill
            readonly property bool active: MediaService.isPlayingOrHeld
            readonly property string fullText: MediaService.artist
                ? (MediaService.title + " — " + MediaService.artist)
                : MediaService.title
            property int revealedChars: 0

            function startReveal() {
                typeTimer.stop();
                typeDelayTimer.stop();
                revealedChars = ThemeService.reducedMotion ? fullText.length : 0;
                if (!ThemeService.reducedMotion && active) {
                    typeDelayTimer.restart();
                }
            }

            onActiveChanged: {
                if (!active) ShellState.mediaPillHovered = false;
                if (active) {
                    startReveal();
                } else {
                    typeDelayTimer.stop();
                    typeTimer.stop();
                }
            }

            onFullTextChanged: {
                if (active) startReveal();
            }

            Component.onCompleted: if (active) startReveal()

            Timer {
                id: typeDelayTimer
                interval: 160
                repeat: false
                onTriggered: typeTimer.restart()
            }

            Timer {
                id: typeTimer
                interval: 22
                repeat: true
                onTriggered: {
                    if (mediaPill.revealedChars < mediaPill.fullText.length) {
                        mediaPill.revealedChars += 1;
                    } else {
                        typeTimer.stop();
                    }
                }
            }

            visible: opacity > 0.01
            opacity: active ? 1.0 : 0.0
            anchors.verticalCenter: parent.verticalCenter
            width: active ? Math.min(240, mediaRow.implicitWidth + 12) : 0
            height: Math.max(16, root.height - 4)
            radius: 5
            clip: true
            color: mediaMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            Behavior on opacity {
                enabled: !ThemeService.reducedMotion
                NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
            }
            Behavior on width {
                enabled: !ThemeService.reducedMotion
                NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
            }

            Row {
                id: mediaRow
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    id: mediaIcon
                    readonly property bool isSpotify: MediaService.playerName.toLowerCase().indexOf("spotify") !== -1
                    anchors.verticalCenter: parent.verticalCenter
                    text: isSpotify ? "" : "󰎈"
                    font.family: ThemeService.iconFont
                    font.pixelSize: isSpotify ? 12 : 11
                    color: ThemeService.accent
                    scale: mediaPill.active ? 1.0 : 0.2
                    opacity: mediaPill.active ? 1.0 : 0.0
                    transformOrigin: Item.Center

                    Behavior on scale {
                        enabled: !ThemeService.reducedMotion
                        SpringAnimation { spring: 4.5; damping: 0.48; epsilon: 0.01 }
                    }
                    Behavior on opacity {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(206, implicitWidth)
                    elide: Text.ElideRight
                    text: mediaPill.fullText.slice(0, mediaPill.revealedChars)
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.text
                }
            }

            property int tapCount: 0
            Timer {
                id: mediaTapTimer
                interval: 320
                repeat: false
                onTriggered: {
                    const taps = mediaPill.tapCount;
                    mediaPill.tapCount = 0;
                    if (taps === 1) {
                        MediaService.togglePlaying();
                    } else if (taps === 2) {
                        MediaService.next();
                    } else if (taps >= 3) {
                        MediaService.restartOrPrevious();
                    }
                }
            }

            // Hover feeds the vinyl popover (never starts playback by itself)
            HoverHandler {
                onHoveredChanged: ShellState.mediaPillHovered = hovered && mediaPill.active
            }

            MouseArea {
                id: mediaMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        // Manual per-source preference: auto → music → video
                        MediaService.cycleSourcePreference();
                        return;
                    }
                    mediaPill.tapCount += 1;
                    mediaTapTimer.restart();
                }
            }
        }
    }

    // ── RIGHT CLUSTER: Workspace, Wi-Fi, Volume, Date, Battery, Control Center ──
    Row {
        id: rightCluster
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        spacing: 2

        // Collapsible Background Apps Capsule (filled sphere when collapsed, outline when expanded)
        Rectangle {
            id: bgAppsCapsule
            visible: root.tailscaleUp || root.sunshineUp || root.openclawUp || root.hasVisibleTrayItems()
            anchors.verticalCenter: parent.verticalCenter
            height: Math.max(18, root.height - 4)
            implicitWidth: bgAppsRow.implicitWidth + 10
            radius: height / 2
            color: root.bgAppsExpanded
                ? Qt.rgba(ThemeService.surfaceAlt.r, ThemeService.surfaceAlt.g, ThemeService.surfaceAlt.b, 0.78)
                : "transparent"
            border.width: root.bgAppsExpanded ? 1 : 0
            border.color: ThemeService.subtleBorder

            Behavior on implicitWidth {
                enabled: !ThemeService.reducedMotion
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
            Behavior on color { ColorAnimation { duration: 120 } }

            Row {
                id: bgAppsRow
                anchors.centerIn: parent
                spacing: 2

                // Expanded background app icons
                Row {
                    id: bgIconsStrip
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    visible: root.bgAppsExpanded

                    Rectangle {
                        visible: root.tailscaleUp
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: Math.max(16, root.height - 6)
                        radius: 5
                        color: tsMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

                        Image {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            source: root.svcVectorSvg("tailscale", root.tailscaleUp, tsMouse.containsMouse)
                            sourceSize: Qt.size(26, 26)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        MouseArea {
                            id: tsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    ShellState.openTrayMenu("tailscale", "Tailscale", tsMouse.mapToItem(root, tsMouse.width / 2, 0).x);
                                } else {
                                    Quickshell.execDetached(["sh", "-c", "ip=$(/home/dan/.local/bin/tailscale ip -4 2>/dev/null | head -n1); [ -z \"$ip\" ] && ip=$(tailscale ip -4 2>/dev/null | head -n1); notify-send 'Tailscale' \"Connected: ${ip:-Running}\""]);
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.openclawUp
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: Math.max(16, root.height - 6)
                        radius: 5
                        color: ocMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

                        Image {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            source: root.svcVectorSvg("openclaw", root.openclawUp, ocMouse.containsMouse)
                            sourceSize: Qt.size(26, 26)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        MouseArea {
                            id: ocMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    ShellState.openTrayMenu("openclaw", "OpenClaw", ocMouse.mapToItem(root, ocMouse.width / 2, 0).x);
                                } else {
                                    Quickshell.execDetached(["/home/dan/dotfiles/scripts/open-web-tool.sh", "OpenClaw", "http://127.0.0.1:18789"]);
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.sunshineUp
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: Math.max(16, root.height - 6)
                        radius: 5
                        color: ssMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

                        Image {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            source: root.svcVectorSvg("sunshine", root.sunshineUp, ssMouse.containsMouse)
                            sourceSize: Qt.size(26, 26)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        MouseArea {
                            id: ssMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    ShellState.openTrayMenu("sunshine", "Sunshine", ssMouse.mapToItem(root, ssMouse.width / 2, 0).x);
                                } else {
                                    Quickshell.execDetached(["/home/dan/dotfiles/scripts/open-web-tool.sh", "Sunshine", "https://localhost:47990"]);
                                }
                            }
                        }
                    }

                    Repeater {
                        model: SystemTray.items
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool showItem: root.isVisibleTrayItem(modelData)
                            readonly property string customSvg: root.trayVectorSvg(modelData, trayMouse.containsMouse)

                            visible: showItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: showItem ? 20 : 0
                            height: Math.max(16, root.height - 6)
                            radius: 5
                            color: trayMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: 13
                                height: 13
                                source: parent.customSvg.length > 0 ? parent.customSvg : (modelData.icon || "")
                                sourceSize: Qt.size(26, 26)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            MouseArea {
                                id: trayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        const info = root.trayItemInfo(modelData);
                                        ShellState.openTrayMenu(info.key, info.label, trayMouse.mapToItem(root, trayMouse.width / 2, 0).x);
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        modelData.secondaryActivate();
                                    } else {
                                        modelData.activate();
                                    }
                                }
                            }
                        }
                    }
                }

                // Sphere toggle button: filled when collapsed, outline when expanded
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: Math.max(16, root.height - 6)

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: root.bgAppsExpanded
                            ? "transparent"
                            : (sphereMouse.containsMouse ? ThemeService.accent : ThemeService.textSecondary)
                        border.width: root.bgAppsExpanded ? 1.5 : 0
                        border.color: sphereMouse.containsMouse ? ThemeService.accent : ThemeService.text

                        Behavior on color { ColorAnimation { duration: 100 } }
                    }

                    MouseArea {
                        id: sphereMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.bgAppsExpanded = !root.bgAppsExpanded
                    }
                }
            }
        }

        // 5-Workspace Pac-Man strip inside classic arcade maze capsule
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: Math.max(18, root.height - 4)
            implicitWidth: pacmanRow.implicitWidth + 10
            radius: height / 2
            color: ThemeService.pacmanBgEnabled ? "#14161f" : "transparent"
            border.width: ThemeService.pacmanBgEnabled ? 1 : 0
            border.color: ThemeService.pacmanBgEnabled ? "#7aa2f7" : "transparent"

        Row {
            id: pacmanRow
            anchors.centerIn: parent
            spacing: 1

            readonly property var ghostColors: [
                "#fca5a5", // Blinky (vermelho)
                "#f9a8d4", // Pinky (rosa)
                "#7dd3fc", // Inky (ciano)
                "#fdba74"  // Clyde (laranja)
            ]

            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    readonly property int wsNum: index + 1
                    readonly property bool isActive: root.wsId === wsNum
                    readonly property bool isOccupied: root.hasWindowsInWs(wsNum)
                    readonly property int ghostIdx: (root.wsId >= 1 && root.wsId <= 5 && wsNum > root.wsId)
                        ? (index - 1) : index

                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: Math.max(16, root.height - 4)
                    radius: 5
                    color: wsItemMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

                    Image {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: root.pacmanVectorSvg(
                            parent.isActive,
                            parent.isOccupied,
                            parent.parent.ghostColors[parent.ghostIdx % 4],
                            wsItemMouse.containsMouse,
                            root.inSpecialWs
                        )
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    MouseArea {
                        id: wsItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchWorkspace(parent.wsNum)
                    }
                }
            }
        }
        }

        // Bluetooth (before Wi-Fi; click toggles or opens Control Center)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: btIconTxt.implicitWidth + 8
            height: Math.max(16, root.height - 4)
            radius: 5
            color: btMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            Text {
                id: btIconTxt
                anchors.centerIn: parent
                readonly property bool isOn: NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled
                readonly property bool isConnected: isOn && NetworkBluetoothService.btConnectedName.length > 0
                text: isConnected ? "󰂱" : (isOn ? "󰂯" : "󰂲")
                font.family: ThemeService.iconFont
                font.pixelSize: 12
                color: isConnected
                    ? ThemeService.accent
                    : (isOn ? ThemeService.text : ThemeService.textSecondary)
                opacity: isOn ? 1.0 : 0.45
            }

            MouseArea {
                id: btMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton || !NetworkBluetoothService.btAvailable) {
                        ShellState.openState("control", "");
                    } else {
                        NetworkBluetoothService.toggleBluetooth();
                    }
                }
            }
        }

        // Wi-Fi
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: macWifiCanvas.width + 8
            height: Math.max(16, root.height - 4)
            radius: 5
            color: wifiMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            // macOS-style SF Wi-Fi icon (2 concentric rounded arcs + dot = 3 levels, or slash when disabled)
            Canvas {
                id: macWifiCanvas
                anchors.centerIn: parent
                width: 14
                height: 11
                antialiasing: true

                readonly property bool enabled: NetworkBluetoothService.wifiAvailable && NetworkBluetoothService.wifiEnabled
                readonly property bool connected: NetworkBluetoothService.wifiConnected
                readonly property int signal: NetworkBluetoothService.wifiSignal
                readonly property color fg: ThemeService.text
                readonly property color fgDim: Qt.rgba(ThemeService.textSecondary.r, ThemeService.textSecondary.g, ThemeService.textSecondary.b, 0.35)

                onEnabledChanged: requestPaint()
                onConnectedChanged: requestPaint()
                onSignalChanged: requestPaint()
                onFgChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const cx = width / 2;
                    const cy = height - 2.0;
                    const startA = -Math.PI * 0.76;
                    const endA   = -Math.PI * 0.24;

                    ctx.lineCap = "round";
                    ctx.lineWidth = 1.55;

                    // 2 concentric arcs (outer to inner) + 1 dot = 3 levels (tight spacing to dot)
                    const radii = [7.1, 4.0];
                    const thresholds = [65, 30];
                    for (let i = 0; i < 2; i++) {
                        const lit = enabled && connected && signal >= thresholds[i];
                        ctx.strokeStyle = lit ? fg : fgDim;
                        ctx.beginPath();
                        ctx.arc(cx, cy, radii[i], startA, endA);
                        ctx.stroke();
                    }

                    // Bottom dot (level 1, closer to inner arc)
                    ctx.fillStyle = (enabled && connected) ? fg : fgDim;
                    ctx.beginPath();
                    ctx.arc(cx, cy - 0.3, 1.4, 0, Math.PI * 2);
                    ctx.fill();

                    // Diagonal slash when Wi-Fi is off/unavailable (macOS wifi.slash)
                    if (!enabled) {
                        ctx.strokeStyle = ThemeService.textSecondary;
                        ctx.lineWidth = 1.4;
                        ctx.beginPath();
                        ctx.moveTo(2.5, 1.2);
                        ctx.lineTo(width - 2.5, height - 1.2);
                        ctx.stroke();
                    }
                }
            }

            MouseArea {
                id: wifiMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    ShellState.wifiSelectorOpen = true;
                    ShellState.openState("control", "");
                }
            }
        }

        // Volume (icon only — percentage stays in the island; click mute, wheel step)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: macVolCanvas.width + 8
            height: Math.max(16, root.height - 4)
            radius: 5
            color: volMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            // Rounded macOS/Flaticon-style speaker: 0 waves (<50%), 1 wave (50-70%), 2 waves (>70%)
            Canvas {
                id: macVolCanvas
                anchors.centerIn: parent
                width: 14
                height: 12
                    antialiasing: true

                    readonly property bool muted: AudioService.muted
                    readonly property int vol: AudioService.volumePercent
                    readonly property color fg: muted ? ThemeService.error : ThemeService.text

                    onMutedChanged: requestPaint()
                    onVolChanged: requestPaint()
                    onFgChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();

                        // Speaker body (rounded cone)
                        ctx.fillStyle = fg;
                        ctx.strokeStyle = fg;
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";
                        ctx.lineWidth = 1.2;

                        ctx.beginPath();
                        ctx.moveTo(1.8, 4.3);
                        ctx.lineTo(3.8, 4.3);
                        ctx.lineTo(6.8, 2.0);
                        ctx.lineTo(6.8, 10.0);
                        ctx.lineTo(3.8, 7.7);
                        ctx.lineTo(1.8, 7.7);
                        ctx.closePath();
                        ctx.fill();
                        ctx.stroke();

                        if (muted) {
                            // Muted diagonal slash
                            ctx.lineWidth = 1.45;
                            ctx.beginPath();
                            ctx.moveTo(2.0, 1.4);
                            ctx.lineTo(13.2, 10.6);
                            ctx.stroke();
                            return;
                        }

                        // Sound waves: 0 (<30%), 1 (30..59%), 2 (>=60%)
                        const waveCount = vol >= 60 ? 2 : (vol >= 30 ? 1 : 0);
                        const radii = [2.8, 5.2];
                        const cy = height / 2;
                        const cx = 7.2;
                        ctx.lineWidth = 1.35;

                        for (let i = 0; i < waveCount; i++) {
                            ctx.beginPath();
                            ctx.arc(cx, cy, radii[i], -Math.PI * 0.30, Math.PI * 0.30);
                            ctx.stroke();
                        }
                    }
                }

            MouseArea {
                id: volMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: AudioService.toggleMute(false)
                onWheel: function(wheel) {
                    AudioService.stepVolume(wheel.angleDelta.y > 0 ? 5 : -5);
                }
            }
        }

        // Day of week & date in English (e.g. "Sun 29 Nov"); when Cava takes the center, time pushes date up from below
        Rectangle {
            id: datePill
            anchors.verticalCenter: parent.verticalCenter
            width: (root.showTimeInsteadOfDate ? timeSlotTxt.implicitWidth : dateSlotTxt.implicitWidth) + 8
            height: Math.max(16, root.height - 4)
            radius: 5
            clip: true
            color: ShellState.calendarPopupOpen
                ? Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.22)
                : (dateMouse.containsMouse ? ThemeService.surfaceHover : "transparent")

            Behavior on width {
                enabled: !ThemeService.reducedMotion
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            Text {
                id: dateSlotTxt
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.showTimeInsteadOfDate ? -height : Math.round((parent.height - height) / 2)
                opacity: root.showTimeInsteadOfDate ? 0.0 : 1.0
                text: root.enDateStr
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontTiny
                font.weight: Font.Medium
                color: ShellState.calendarPopupOpen ? ThemeService.accent : ThemeService.text

                Behavior on y {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            Text {
                id: timeSlotTxt
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.showTimeInsteadOfDate ? Math.round((parent.height - height) / 2) : parent.height
                opacity: root.showTimeInsteadOfDate ? 1.0 : 0.0
                text: root.enTimeStr
                font.family: ThemeService.monoFont
                font.pixelSize: ThemeService.fontTiny
                font.weight: Font.DemiBold
                color: ShellState.calendarPopupOpen ? ThemeService.accent : ThemeService.text

                Behavior on y {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            MouseArea {
                id: dateMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleCalendarPopup()
            }
        }

        // Horizontal continuous battery with left terminal nub (only shown when unplugged / on battery)
        Rectangle {
            visible: PowerBatteryService.hasBattery && PowerBatteryService.onBattery && !PowerBatteryService.charging
            anchors.verticalCenter: parent.verticalCenter
            width: macBatCanvas.width + 8
            height: Math.max(16, root.height - 4)
            radius: 5
            color: batMouse.containsMouse ? ThemeService.surfaceHover : "transparent"

            Canvas {
                id: macBatCanvas
                anchors.centerIn: parent
                width: 18
                height: 9
                antialiasing: true

                readonly property int pct: PowerBatteryService.percentage
                readonly property bool plugged: !PowerBatteryService.onBattery || PowerBatteryService.charging
                readonly property color bodyCol: ThemeService.text
                readonly property color fillCol: plugged
                    ? ThemeService.success
                    : (pct <= 20 ? ThemeService.error : ThemeService.text)

                onPctChanged: requestPaint()
                onPluggedChanged: requestPaint()
                onBodyColChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();

                    // Positive terminal nub on the left
                    ctx.fillStyle = bodyCol;
                    ctx.beginPath();
                    ctx.roundedRect(1.0, 3.1, 1.3, 2.8, 0.6, 0.6);
                    ctx.fill();

                    // Horizontal outer shell
                    ctx.strokeStyle = bodyCol;
                    ctx.lineWidth = 1.1;
                    ctx.beginPath();
                    ctx.roundedRect(2.9, 1.2, 14.0, 6.6, 1.6, 1.6);
                    ctx.stroke();

                    // Continuous fill (100% green when plugged in; gradual pct when on battery)
                    const ratio = plugged ? 1.0 : Math.max(0.0, Math.min(1.0, pct / 100.0));
                    if (ratio > 0) {
                        const innerX = 4.3;
                        const innerY = 2.5;
                        const innerW = 11.2;
                        const innerH = 4.0;
                        const fillW = Math.max(1.2, innerW * ratio);

                        ctx.fillStyle = fillCol;
                        ctx.beginPath();
                        ctx.roundedRect(innerX + (innerW - fillW), innerY, fillW, innerH, 0.7, 0.7);
                        ctx.fill();
                    }
                }
            }

            MouseArea {
                id: batMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleState("control", "")
            }
        }

        // Control Center (gear icon only — notifications have their own module next to the Island)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: Math.max(16, root.height - 4)
            radius: 5
            color: ShellState.current === "control"
                ? Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.22)
                : (ccMouse.containsMouse ? ThemeService.surfaceHover : "transparent")

            Text {
                anchors.centerIn: parent
                text: "󰒓"
                font.family: ThemeService.iconFont
                font.pixelSize: 12
                color: ShellState.current === "control" ? ThemeService.accent : ThemeService.text
            }

            MouseArea {
                id: ccMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.toggleState("control", "")
            }
        }
    }
}

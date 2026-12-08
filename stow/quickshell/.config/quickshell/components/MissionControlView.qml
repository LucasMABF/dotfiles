import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

Item {
    id: root

    property int selectedIndex: 0
    property var draggingToplevel: null
    property string draggingTitle: ""
    property string draggingAppKey: "generic"
    property real dragCursorX: 0
    property real dragCursorY: 0

    readonly property int activeHyprWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id)
        ? Hyprland.focusedWorkspace.id
        : 1

    readonly property string wallpaperSource: {
        const w = CatalogService.currentWallpaper || ThemeService.activeWallpaper || "";
        if (!w) return "";
        if (w.indexOf("/") === 0) return "file://" + w;
        return "file://" + ThemeService.homeDir + "/dotfiles/wallpapers/" + w;
    }

    // Recompute window lists reactively whenever Hyprland toplevels, workspace scope, or search query change
    readonly property var allToplevels: {
        const out = [];
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return out;
        const list = Hyprland.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || !t.workspace) continue;
            out.push(t);
        }
        return out;
    }

    readonly property bool hasScratchpadWindows: {
        for (let i = 0; i < allToplevels.length; i++) {
            const t = allToplevels[i];
            const wsName = (t.workspace && t.workspace.name) ? String(t.workspace.name) : "";
            const wsId = (t.workspace && t.workspace.id !== undefined) ? t.workspace.id : 0;
            if (wsId < 0 || wsName.indexOf("special:") === 0) return true;
        }
        return false;
    }

    // Spaces shown in the top macOS Spaces Strip: 1..5 always, 6..8 if occupied/active, plus Scratchpad (-99) if occupied
    readonly property var spaceItems: {
        const items = [];
        for (let id = 1; id <= 8; id++) {
            const count = countWindowsInSpace(id);
            if (id <= 5 || count > 0 || activeHyprWsId === id || ShellState.overviewWorkspaceId === id) {
                items.push({
                    wsId: id,
                    label: "Desktop " + id,
                    shortLabel: String(id),
                    isSpecial: false,
                    winCount: count
                });
            }
        }
        if (hasScratchpadWindows || ShellState.overviewWorkspaceId === -99) {
            items.push({
                wsId: -99,
                label: "Scratchpad",
                shortLabel: "S",
                isSpecial: true,
                winCount: countWindowsInSpace(-99)
            });
        }
        return items;
    }

    readonly property var filteredWindows: {
        const q = (ShellState.overviewQuery || "").trim().toLowerCase();
        const scope = (q.length > 0) ? -1 : ShellState.overviewWorkspaceId;
        const out = [];

        for (let i = 0; i < allToplevels.length; i++) {
            const t = allToplevels[i];
            if (!t || !t.workspace) continue;

            const wsId = t.workspace.id;
            const wsName = String(t.workspace.name || "");
            const isSpec = (wsId < 0 || wsName.indexOf("special:") === 0);

            if (scope === -99) {
                if (!isSpec) continue;
            } else if (scope > 0) {
                if (wsId !== scope) continue;
            }

            if (q.length > 0) {
                const appId = appIdFor(t).toLowerCase();
                const appLabel = appLabelFor(t).toLowerCase();
                const title = String(t.title || "").toLowerCase();
                if (title.indexOf(q) === -1 && appId.indexOf(q) === -1 && appLabel.indexOf(q) === -1) {
                    continue;
                }
            }
            out.push(t);
        }
        return out;
    }

    onFilteredWindowsChanged: {
        if (selectedIndex >= filteredWindows.length) {
            selectedIndex = Math.max(0, filteredWindows.length - 1);
        }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        focusTimer.restart();
    }

    Connections {
        target: ShellState
        function onOverviewOpenChanged() {
            if (ShellState.overviewOpen) {
                root.selectedIndex = 0;
                Hyprland.refreshToplevels();
                focusTimer.restart();
            } else {
                root.draggingToplevel = null;
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 30
        repeat: false
        onTriggered: {
            if (ShellState.overviewOpen) {
                searchInput.forceActiveFocus();
            }
        }
    }

    function countWindowsInSpace(spaceId) {
        let n = 0;
        for (let i = 0; i < allToplevels.length; i++) {
            const t = allToplevels[i];
            if (!t || !t.workspace) continue;
            const wsId = t.workspace.id;
            const wsName = String(t.workspace.name || "");
            const isSpec = (wsId < 0 || wsName.indexOf("special:") === 0);
            if (spaceId === -99) {
                if (isSpec) n++;
            } else if (wsId === spaceId) {
                n++;
            }
        }
        return n;
    }

    function appsInSpace(spaceId) {
        const found = [];
        const seen = {};
        for (let i = 0; i < allToplevels.length; i++) {
            const t = allToplevels[i];
            if (!t || !t.workspace) continue;
            const wsId = t.workspace.id;
            const wsName = String(t.workspace.name || "");
            const isSpec = (wsId < 0 || wsName.indexOf("special:") === 0);
            if (spaceId === -99) {
                if (!isSpec) continue;
            } else if (wsId !== spaceId) {
                continue;
            }
            const key = appKeyFor(t);
            if (!seen[key] && found.length < 4) {
                seen[key] = true;
                found.push(key);
            }
        }
        return found;
    }

    function appIdFor(t) {
        if (!t) return "";
        if (t.wayland && t.wayland.appId) return String(t.wayland.appId);
        if (t.lastIpcObject && t.lastIpcObject["class"]) return String(t.lastIpcObject["class"]);
        return "";
    }

    function appKeyFor(t) {
        const appId = appIdFor(t).toLowerCase();
        const title = String((t && t.title) ? t.title : "").toLowerCase();
        if (title.indexOf("openclaw") !== -1 || appId.indexOf("openclaw") !== -1) return "openclaw";
        if (appId.indexOf("antigravity") !== -1) return "antigravity";
        if (appId.indexOf("zen") !== -1 || appId.indexOf("firefox") !== -1) return "zen";
        if (appId.indexOf("kitty") !== -1) return "kitty";
        if (appId.indexOf("spotify") !== -1 || title.indexOf("spotify") !== -1) return "spotify";
        if (appId.indexOf("nautilus") !== -1 || appId.indexOf("files") !== -1) return "nautilus";
        if (appId.indexOf("discord") !== -1 || appId.indexOf("vesktop") !== -1) return "discord";
        return "generic";
    }

    function appLabelFor(t) {
        const key = appKeyFor(t);
        if (key === "kitty") return "Terminal";
        if (key === "zen") return "Zen Browser";
        if (key === "antigravity") return "Antigravity";
        if (key === "spotify") return "Spotify";
        if (key === "nautilus") return "Files";
        if (key === "discord") return "Discord";
        if (key === "openclaw") return "OpenClaw";
        const raw = appIdFor(t);
        if (!raw) return "Application";
        const parts = raw.split(".");
        const tail = parts[parts.length - 1];
        return tail.charAt(0).toUpperCase() + tail.slice(1);
    }

    function spaceBadgeFor(t) {
        if (!t || !t.workspace) return "";
        const wsId = t.workspace.id;
        const wsName = String(t.workspace.name || "");
        if (wsId < 0 || wsName.indexOf("special:") === 0) {
            return wsName.indexOf("minimize") !== -1 ? "Minimized" : "Scratchpad";
        }
        return "Desktop " + wsId;
    }

    function vectorSvgForKey(key, accentHighlight) {
        const a1 = String(ThemeService.accent);
        const a2 = String(ThemeService.accentSecondary);
        const am = String(ThemeService.accentMuted);
        const fg = String(ThemeService.text);
        const strokeMain = accentHighlight ? fg : a2;

        let body = "";
        if (key === "kitty") {
            body = `
              <rect x="6" y="10" width="52" height="44" rx="10" fill="${am}" stroke="${a1}" stroke-width="3"/>
              <path d="M16 24l9 8-9 8" fill="none" stroke="${strokeMain}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>
              <line x1="30" y1="40" x2="46" y2="40" stroke="${a2}" stroke-width="4.5" stroke-linecap="round"/>
            `;
        } else if (key === "zen") {
            body = `
              <circle cx="32" cy="32" r="22" fill="none" stroke="${a1}" stroke-width="5"/>
              <circle cx="32" cy="32" r="13.5" fill="none" stroke="${a2}" stroke-width="4" stroke-dasharray="56 22" stroke-linecap="round"/>
              <circle cx="32" cy="32" r="5" fill="${strokeMain}"/>
            `;
        } else if (key === "antigravity") {
            body = `
              <defs>
                <linearGradient id="agmc" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stop-color="${a2}"/>
                  <stop offset="100%" stop-color="${a1}"/>
                </linearGradient>
              </defs>
              <path d="M32 9L52 51H41.5L32 30.5L22.5 51H12L32 9Z" fill="url(#agmc)" stroke="${strokeMain}" stroke-width="1.8" stroke-linejoin="round"/>
              <path d="M24 41.5Q32 36 40 41.5" fill="none" stroke="${fg}" stroke-width="3.2" stroke-linecap="round"/>
              <circle cx="32" cy="14" r="2.6" fill="${fg}"/>
            `;
        } else if (key === "spotify") {
            body = `
              <circle cx="32" cy="32" r="23" fill="${am}" stroke="${a1}" stroke-width="3"/>
              <path d="M18 25.5c9.5-2.8 20.5-2.3 29 1.8" fill="none" stroke="${strokeMain}" stroke-width="4.2" stroke-linecap="round"/>
              <path d="M20.5 34c7.8-2.2 16.8-1.7 23.8 1.6" fill="none" stroke="${a2}" stroke-width="3.8" stroke-linecap="round"/>
              <path d="M23 42c6-1.6 13-1.2 18.5 1.3" fill="none" stroke="${a1}" stroke-width="3.2" stroke-linecap="round"/>
            `;
        } else if (key === "nautilus") {
            body = `
              <path d="M8 16c0-3.3 2.7-6 6-6h12.5c2 0 3.8 1 4.9 2.6L34 16h16c3.3 0 6 2.7 6 6v26c0 3.3-2.7 6-6 6H14c-3.3 0-6-2.7-6-6V16z" fill="${am}" stroke="${a1}" stroke-width="2.5"/>
              <rect x="8" y="22" width="48" height="32" rx="7" fill="${a1}"/>
              <line x1="15" y1="28.5" x2="49" y2="28.5" stroke="${fg}" stroke-opacity="0.55" stroke-width="2.4" stroke-linecap="round"/>
            `;
        } else if (key === "discord") {
            body = `
              <circle cx="32" cy="32" r="23" fill="${am}" stroke="${a1}" stroke-width="3"/>
              <rect x="16" y="21" width="32" height="22" rx="9" fill="${a1}"/>
              <circle cx="26" cy="32" r="3.2" fill="${fg}"/>
              <circle cx="38" cy="32" r="3.2" fill="${fg}"/>
            `;
        } else if (key === "openclaw") {
            body = `
              <path d="M10.5 47.5 C9.5 43.5 13 39.5 17.8 40.2 L21.2 45.8 C17.5 50 11.8 51 10.5 47.5 Z" fill="${a2}"/>
              <path d="M17.5 41.5 C14.5 31 19.5 17.5 31 12.5 C41.5 8 52 12 54.5 20.5 C55.1 22.4 52.8 23.6 51.2 22.1 C47.2 18.4 40.5 18.2 35.2 21.8 C31 24.6 29.2 28.8 29.8 33 L22.8 44.5 C20.2 44.5 18.3 43.3 17.5 41.5 Z" fill="${fg}"/>
              <path d="M26 46 L32.2 35.8 C36.5 38 43.2 37.8 48 33.5 C49.6 32 51.9 33.2 51.2 35.3 C48.5 43.2 39.2 49 30.2 47.6 C28.5 47.3 27 46.7 26 46 Z" fill="${a1}"/>
            `;
        } else {
            body = `
              <rect x="9" y="12" width="46" height="40" rx="9" fill="${am}" stroke="${a1}" stroke-width="3"/>
              <line x1="9" y1="23" x2="55" y2="23" stroke="${a2}" stroke-width="2.5"/>
              <circle cx="17" cy="17.5" r="2.2" fill="${fg}"/>
              <circle cx="24" cy="17.5" r="2.2" fill="${a2}"/>
            `;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function normalizedAddress(t) {
        if (!t || !t.address) return "";
        const raw = String(t.address);
        return raw.indexOf("0x") === 0 ? raw : ("0x" + raw);
    }

    function switchToWorkspaceAndClose(wsId) {
        ShellState.closeOverview();
        if (wsId === -99) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.workspace.toggle_special('magic')");
            } else {
                Hyprland.dispatch("togglespecialworkspace magic");
            }
            return;
        }
        if (wsId > 0) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
            } else {
                Hyprland.dispatch("workspace " + wsId);
            }
        }
    }

    function openFirstEmptyWorkspace() {
        for (let id = 1; id <= 8; id++) {
            if (countWindowsInSpace(id) === 0) {
                switchToWorkspaceAndClose(id);
                return;
            }
        }
        switchToWorkspaceAndClose(8);
    }

    function focusToplevel(t) {
        if (!t) return;
        const addr = normalizedAddress(t);
        const ws = t.workspace;
        const wsId = ws ? ws.id : 0;
        const wsName = ws ? String(ws.name || "") : "";

        ShellState.closeOverview();

        if (wsName.indexOf("special:minimize") === 0 && addr) {
            // Restore minimized window onto active workspace before focusing
            const targetWs = root.activeHyprWsId > 0 ? root.activeHyprWsId : 1;
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.window.move({ workspace = " + targetWs + ", address = '" + addr + "' })");
            } else {
                Hyprland.dispatch("movetoworkspace " + targetWs + ",address:" + addr);
            }
        } else if (wsName.indexOf("special:") === 0) {
            const specName = wsName.replace("special:", "");
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + specName + "')");
            } else {
                Hyprland.dispatch("togglespecialworkspace " + specName);
            }
        } else if (wsId > 0 && wsId !== root.activeHyprWsId) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
            } else {
                Hyprland.dispatch("workspace " + wsId);
            }
        }

        if (t.wayland && typeof t.wayland.activate === "function") {
            t.wayland.activate();
        } else if (addr) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.window.focus({ address = '" + addr + "' })");
            } else {
                Hyprland.dispatch("focuswindow address:" + addr);
            }
        }
    }

    function closeToplevel(t) {
        if (!t) return;
        const addr = normalizedAddress(t);
        if (!addr) return;
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.window.close({ address = '" + addr + "' })");
        } else {
            Hyprland.dispatch("closewindow address:" + addr);
        }
        refreshAfterActionTimer.restart();
    }

    function moveToplevelToSpace(t, targetSpaceId) {
        if (!t) return;
        const addr = normalizedAddress(t);
        if (!addr) return;
        if (targetSpaceId === -99) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.window.move({ workspace = 'special:magic', address = '" + addr + "' })");
            } else {
                Hyprland.dispatch("movetoworkspacesilent special:magic,address:" + addr);
            }
        } else if (targetSpaceId > 0) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.window.move({ workspace = " + targetSpaceId + ", address = '" + addr + "' })");
            } else {
                Hyprland.dispatch("movetoworkspacesilent " + targetSpaceId + ",address:" + addr);
            }
        }
        refreshAfterActionTimer.restart();
    }

    Timer {
        id: refreshAfterActionTimer
        interval: 80
        repeat: false
        onTriggered: Hyprland.refreshToplevels()
    }

    // ── Backdrop (Compositor-blurred via dynamite-overview-blur layer rule) ──
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.74)

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeOverview()
        }
    }

    // ── Top Spaces Strip (macOS Mission Control Desktop Bar) ──
    Rectangle {
        id: spacesBarContainer
        anchors.top: parent.top
        anchors.topMargin: ThemeService.barHeight + 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 48, spacesRow.implicitWidth + 28)
        height: 112
        radius: ThemeService.radiusLarge
        color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.82)
        border.width: 1
        border.color: ThemeService.subtleBorder

        // Absorb clicks on bar container so backdrop doesn't dismiss
        MouseArea { anchors.fill: parent }

        Row {
            id: spacesRow
            anchors.centerIn: parent
            spacing: 12

            // 1. "All Spaces" Panoramic Toggle Card
            Item {
                width: 108
                height: 92

                readonly property bool isSelected: ShellState.overviewWorkspaceId === -1 || ShellState.overviewQuery.length > 0

                Rectangle {
                    id: allSpacesCard
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 106
                    height: 68
                    radius: ThemeService.radiusMedium
                    color: parent.isSelected
                        ? Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.22)
                        : (allSpacesMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                    border.width: parent.isSelected ? 2 : 1
                    border.color: parent.isSelected ? ThemeService.accent : ThemeService.subtleBorder
                    scale: allSpacesMouse.containsMouse ? 1.03 : 1.0

                    Behavior on scale {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                    }
                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    // Mini 2x2 Exposé icon grid motif
                    Grid {
                        anchors.centerIn: parent
                        columns: 2
                        spacing: 5

                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: index === 0 ? 22 : 18
                                height: 13
                                radius: 3.5
                                color: allSpacesCard.parent.isSelected ? ThemeService.accent : ThemeService.textSecondary
                                opacity: index === 0 ? 0.95 : 0.55
                            }
                        }
                    }

                    // Total window count badge
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        height: 18
                        width: Math.max(18, totalCntTxt.implicitWidth + 8)
                        radius: 9
                        color: allSpacesCard.parent.isSelected ? ThemeService.accent : ThemeService.surfaceAlt
                        border.width: 1
                        border.color: ThemeService.subtleBorder

                        Text {
                            id: totalCntTxt
                            anchors.centerIn: parent
                            text: String(root.allToplevels.length)
                            font.family: ThemeService.monoFont
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: allSpacesCard.parent.isSelected ? ThemeService.accentText : ThemeService.text
                        }
                    }

                    MouseArea {
                        id: allSpacesMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.overviewQuery = "";
                            ShellState.overviewWorkspaceId = -1;
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                Text {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "All Spaces"
                    font.family: ThemeService.uiFont
                    font.pixelSize: 11
                    font.weight: parent.isSelected ? Font.DemiBold : Font.Medium
                    color: parent.isSelected ? ThemeService.accent : ThemeService.textSecondary
                }
            }

            // Vertical divider
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 64
                color: ThemeService.subtleBorder
            }

            // 2. Desktop Spaces Cards (1..5 + occupied 6..8 + Scratchpad)
            Repeater {
                model: root.spaceItems

                delegate: Item {
                    id: spaceDelegate
                    required property var modelData
                    required property int index

                    readonly property int spaceId: modelData.wsId
                    readonly property bool isCurrentHypr: !modelData.isSpecial && root.activeHyprWsId === spaceId
                    readonly property bool isSelected: ShellState.overviewQuery.length === 0 && ShellState.overviewWorkspaceId === spaceId
                    readonly property var spaceApps: root.appsInSpace(spaceId)
                    readonly property int cardW: root.spaceItems.length > 6 ? 96 : 118
                    property bool dropHovered: false

                    width: cardW + 4
                    height: 92

                    ClippingRectangle {
                        id: miniDesktop
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: spaceDelegate.cardW
                        height: 68
                        radius: ThemeService.radiusMedium
                        antialiasing: true
                        contentInsideBorder: true
                        color: ThemeService.cardBg
                        border.pixelAligned: true
                        border.width: (spaceDelegate.dropHovered || spaceDelegate.isSelected) ? 2 : 1
                        border.color: spaceDelegate.dropHovered
                            ? ThemeService.success
                            : (spaceDelegate.isSelected
                                ? ThemeService.accent
                                : (spaceMouse.containsMouse ? ThemeService.accentSecondary : ThemeService.subtleBorder))
                        scale: spaceDelegate.dropHovered ? 1.07 : (spaceMouse.containsMouse ? 1.03 : 1.0)

                        Behavior on scale {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                        }

                        // Wallpaper miniature background
                        Image {
                            anchors.fill: parent
                            source: root.wallpaperSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize: Qt.size(236, 136)
                            opacity: 0.55
                        }

                        // Subtle dark glass vignette for icon contrast
                        Rectangle {
                            anchors.fill: parent
                            color: spaceDelegate.dropHovered
                                ? Qt.rgba(ThemeService.success.r, ThemeService.success.g, ThemeService.success.b, 0.24)
                                : Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, spaceDelegate.isSelected ? 0.26 : 0.44)
                        }

                        // App icons present on this Space (or empty subtle label)
                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            visible: spaceDelegate.spaceApps.length > 0

                            Repeater {
                                model: spaceDelegate.spaceApps
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 24
                                    height: 24
                                    radius: 7
                                    color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.88)
                                    border.width: 1
                                    border.color: ThemeService.subtleBorder

                                    Image {
                                        anchors.centerIn: parent
                                        width: 16
                                        height: 16
                                        sourceSize: Qt.size(32, 32)
                                        source: root.vectorSvgForKey(modelData, true)
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: spaceDelegate.spaceApps.length === 0
                            text: spaceDelegate.modelData.isSpecial ? "Empty" : "—"
                            font.family: ThemeService.monoFont
                            font.pixelSize: 11
                            color: ThemeService.textSecondary
                            opacity: 0.65
                        }

                        // Active Hyprland workspace indicator dot (top-left)
                        Rectangle {
                            visible: spaceDelegate.isCurrentHypr
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 6
                            width: 7
                            height: 7
                            radius: 3.5
                            color: ThemeService.accent
                        }

                        // Window count pill (top-right)
                        Rectangle {
                            visible: spaceDelegate.modelData.winCount > 0
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 5
                            height: 16
                            width: Math.max(16, spCnt.implicitWidth + 7)
                            radius: 8
                            color: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.78)
                            border.width: 1
                            border.color: ThemeService.subtleBorder

                            Text {
                                id: spCnt
                                anchors.centerIn: parent
                                text: String(spaceDelegate.modelData.winCount)
                                font.family: ThemeService.monoFont
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                color: ThemeService.text
                            }
                        }

                        MouseArea {
                            id: spaceMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellState.overviewQuery = "";
                                if (ShellState.overviewWorkspaceId === spaceDelegate.spaceId || spaceDelegate.modelData.winCount === 0) {
                                    root.switchToWorkspaceAndClose(spaceDelegate.spaceId);
                                } else {
                                    ShellState.overviewWorkspaceId = spaceDelegate.spaceId;
                                    if (!spaceDelegate.modelData.isSpecial && spaceDelegate.spaceId > 0) {
                                        if (Hyprland.usingLua) {
                                            Hyprland.dispatch("hl.dsp.focus({ workspace = " + spaceDelegate.spaceId + " })");
                                        } else {
                                            Hyprland.dispatch("workspace " + spaceDelegate.spaceId);
                                        }
                                    }
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // Drop target for dragging window cards onto this Space
                        DropArea {
                            anchors.fill: parent
                            keys: ["dynamite-window"]
                            onEntered: spaceDelegate.dropHovered = true
                            onExited: spaceDelegate.dropHovered = false
                            onDropped: function(drop) {
                                spaceDelegate.dropHovered = false;
                                if (root.draggingToplevel) {
                                    root.moveToplevelToSpace(root.draggingToplevel, spaceDelegate.spaceId);
                                    root.draggingToplevel = null;
                                }
                                drop.accept();
                            }
                        }
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: spaceDelegate.modelData.label
                        font.family: ThemeService.uiFont
                        font.pixelSize: 11
                        font.weight: (spaceDelegate.isSelected || spaceDelegate.isCurrentHypr) ? Font.DemiBold : Font.Normal
                        color: spaceDelegate.dropHovered
                            ? ThemeService.success
                            : (spaceDelegate.isSelected ? ThemeService.accent : (spaceDelegate.isCurrentHypr ? ThemeService.text : ThemeService.textSecondary))
                    }
                }
            }

            // 3. "+" New Empty Space Button
            Item {
                width: 48
                height: 92

                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 44
                    height: 68
                    radius: ThemeService.radiusMedium
                    color: newSpaceMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                    border.width: 1
                    border.color: newSpaceMouse.containsMouse ? ThemeService.accent : ThemeService.subtleBorder

                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.family: ThemeService.uiFont
                        font.pixelSize: 22
                        font.weight: Font.Light
                        color: newSpaceMouse.containsMouse ? ThemeService.accent : ThemeService.textSecondary
                    }

                    MouseArea {
                        id: newSpaceMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openFirstEmptyWorkspace()
                    }
                }

                Text {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "New"
                    font.family: ThemeService.uiFont
                    font.pixelSize: 11
                    color: ThemeService.textSecondary
                }
            }
        }
    }

    // ── Search / Filter Pill + Keyboard Controller ──
    Rectangle {
        id: searchPill
        anchors.top: spacesBarContainer.bottom
        anchors.topMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        width: 340
        height: 36
        radius: 18
        color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.88)
        border.width: 1
        border.color: searchInput.activeFocus && ShellState.overviewQuery.length > 0
            ? ThemeService.accent
            : ThemeService.subtleBorder

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: searchInput.forceActiveFocus()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: "󰍉"
                font.family: ThemeService.iconFont
                font.pixelSize: 14
                color: ShellState.overviewQuery.length > 0 ? ThemeService.accent : ThemeService.textSecondary
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchInput.text.length === 0
                    text: "Filter open windows…"
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.textSecondary
                    opacity: 0.72
                }

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: ThemeService.text
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontBase
                    selectionColor: ThemeService.accent
                    selectedTextColor: ThemeService.accentText
                    text: ShellState.overviewQuery

                    onTextChanged: {
                        if (ShellState.overviewQuery !== text) {
                            ShellState.overviewQuery = text;
                        }
                        root.selectedIndex = 0;
                    }

                    Connections {
                        target: ShellState
                        function onOverviewQueryChanged() {
                            if (searchInput.text !== ShellState.overviewQuery) {
                                searchInput.text = ShellState.overviewQuery;
                            }
                        }
                    }

                    Keys.onPressed: function(event) {
                        const count = root.filteredWindows.length;
                        if (event.key === Qt.Key_Escape) {
                            ShellState.handleEscape();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (count > 0 && root.selectedIndex >= 0 && root.selectedIndex < count) {
                                root.focusToplevel(root.filteredWindows[root.selectedIndex]);
                            }
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Tab) {
                            if (count > 0) {
                                root.selectedIndex = (root.selectedIndex + 1) % count;
                            }
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Backtab) {
                            if (count > 0) {
                                root.selectedIndex = (root.selectedIndex - 1 + count) % count;
                            }
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Right && (searchInput.text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                            if (count > 0) root.selectedIndex = (root.selectedIndex + 1) % count;
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Left && (searchInput.text.length === 0 || (event.modifiers & Qt.ControlModifier))) {
                            if (count > 0) root.selectedIndex = (root.selectedIndex - 1 + count) % count;
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Down) {
                            if (count > 0) {
                                root.selectedIndex = Math.min(count - 1, root.selectedIndex + exposeStage.cols);
                            }
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Up) {
                            if (count > 0) {
                                root.selectedIndex = Math.max(0, root.selectedIndex - exposeStage.cols);
                            }
                            event.accepted = true;
                            return;
                        }
                        // Alt+1..8 or Alt+0 jumps directly to a Space
                        if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                            const num = event.key - Qt.Key_0;
                            ShellState.overviewQuery = "";
                            ShellState.overviewWorkspaceId = num;
                            event.accepted = true;
                            return;
                        }
                        if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_0) {
                            ShellState.overviewQuery = "";
                            ShellState.overviewWorkspaceId = -1;
                            event.accepted = true;
                            return;
                        }
                    }
                }
            }

            // Clear query button
            Rectangle {
                visible: ShellState.overviewQuery.length > 0
                width: 20
                height: 20
                radius: 10
                color: clearMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surfaceAlt

                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 10
                    color: ThemeService.textSecondary
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellState.overviewQuery = "";
                        searchInput.forceActiveFocus();
                    }
                }
            }
        }
    }

    // ── Center Exposé Window Stage ──
    Item {
        id: exposeStage
        anchors.top: searchPill.bottom
        anchors.topMargin: 18
        anchors.bottom: hintFooter.top
        anchors.bottomMargin: 14
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 44
        anchors.rightMargin: 44

        readonly property int winCount: root.filteredWindows.length
        readonly property int cols: {
            if (winCount <= 1) return 1;
            if (winCount <= 4) return 2;
            if (winCount <= 6) return 3;
            return 4;
        }
        readonly property int rows: Math.max(1, Math.ceil(winCount / cols))
        readonly property real gridSpacing: winCount <= 2 ? 26 : 20
        readonly property real maxCardW: Math.floor(
            Math.min(
                winCount === 1 ? width * 0.60 : (width - gridSpacing * (cols - 1)) / cols,
                winCount === 1 ? 860 : 540
            )
        )
        readonly property real maxCardH: Math.floor(
            Math.min(
                winCount === 1 ? height * 0.78 : (height - gridSpacing * (rows - 1)) / rows,
                winCount === 1 ? 520 : 340
            )
        )

        // Empty state when selected Space or search filter has 0 matching windows
        Column {
            anchors.centerIn: parent
            spacing: 10
            visible: exposeStage.winCount === 0

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 58
                height: 58
                radius: 29
                color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.78)
                border.width: 1
                border.color: ThemeService.subtleBorder

                Text {
                    anchors.centerIn: parent
                    text: ShellState.overviewQuery.length > 0 ? "󰍉" : "󰖯"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 24
                    color: ThemeService.accent
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ShellState.overviewQuery.length > 0
                    ? "No windows match \"" + ShellState.overviewQuery + "\""
                    : "No Open Windows on This Desktop"
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontMedium
                font.weight: Font.DemiBold
                color: ThemeService.text
            }

            Rectangle {
                visible: ShellState.overviewQuery.length === 0 && root.allToplevels.length > 0 && ShellState.overviewWorkspaceId !== -1
                anchors.horizontalCenter: parent.horizontalCenter
                height: 30
                width: showAllBtnTxt.implicitWidth + 24
                radius: 15
                color: showAllHover.containsMouse ? ThemeService.accent : ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.accent

                Text {
                    id: showAllBtnTxt
                    anchors.centerIn: parent
                    text: "Show All " + root.allToplevels.length + " Open Windows"
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    font.weight: Font.Medium
                    color: showAllHover.containsMouse ? ThemeService.accentText : ThemeService.accent
                }

                MouseArea {
                    id: showAllHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.overviewWorkspaceId = -1
                }
            }
        }

        // Centered responsive Exposé grid
        Grid {
            id: windowGrid
            anchors.centerIn: parent
            visible: exposeStage.winCount > 0
            columns: exposeStage.cols
            spacing: exposeStage.gridSpacing
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            Repeater {
                model: root.filteredWindows

                delegate: Item {
                    id: cardSlot
                    required property var modelData
                    required property int index

                    readonly property var winObj: modelData
                    readonly property var waylandHandle: (winObj && winObj.wayland) ? winObj.wayland : null
                    readonly property string appKey: root.appKeyFor(winObj)
                    readonly property string appName: root.appLabelFor(winObj)
                    readonly property string winTitle: (winObj && winObj.title && String(winObj.title).length > 0)
                        ? String(winObj.title)
                        : appName
                    readonly property bool isSelected: root.selectedIndex === index
                    readonly property bool isHovered: cardMouse.containsMouse || closeBtnMouse.containsMouse
                    readonly property bool showWsBadge: ShellState.overviewWorkspaceId === -1 || ShellState.overviewQuery.length > 0

                    width: exposeStage.maxCardW
                    height: exposeStage.maxCardH

                    Item {
                        id: cardBody
                        anchors.fill: parent
                        scale: cardMouse.dragActive ? 0.95 : ((cardSlot.isHovered || cardSlot.isSelected) ? 1.024 : 1.0)
                        opacity: cardMouse.dragActive ? 0.45 : 1.0

                        Behavior on scale {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast }
                        }

                        // Window Preview Surface
                        ClippingRectangle {
                            id: previewFrame
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 16
                            radius: ThemeService.radiusMedium
                            antialiasing: true
                            contentInsideBorder: true
                            color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.92)
                            border.pixelAligned: true
                            border.width: (cardSlot.isHovered || cardSlot.isSelected) ? 2 : 1
                            border.color: cardSlot.isHovered
                                ? ThemeService.accent
                                : (cardSlot.isSelected ? ThemeService.accentSecondary : ThemeService.subtleBorder)

                            // Fallback vector preview before first DMA-BUF frame arrives (or XWayland minimized)
                            Column {
                                anchors.centerIn: parent
                                spacing: 10
                                visible: !liveScreencopy.hasContent

                                Image {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 56
                                    height: 56
                                    sourceSize: Qt.size(112, 112)
                                    source: root.vectorSvgForKey(cardSlot.appKey, true)
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.min(240, previewFrame.width - 32)
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: cardSlot.winTitle
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontSmall
                                    color: ThemeService.textSecondary
                                }
                            }

                            // Zero-copy GPU Window Thumbnail via hyprland-toplevel-export-v1
                            ScreencopyView {
                                id: liveScreencopy
                                anchors.centerIn: parent
                                captureSource: (ShellState.overviewOpen && cardSlot.waylandHandle)
                                    ? cardSlot.waylandHandle
                                    : null
                                live: cardSlot.isHovered && ShellState.overviewOpen
                                paintCursor: false
                                constraintSize: Qt.size(
                                    Math.max(120, previewFrame.width - 6),
                                    Math.max(80, previewFrame.height - 6)
                                )
                                visible: hasContent
                            }

                            // Workspace badge pill (top-left, shown in All Spaces / Search mode)
                            Rectangle {
                                visible: cardSlot.showWsBadge
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: 10
                                height: 22
                                width: wsTagTxt.implicitWidth + 14
                                radius: 11
                                color: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.84)
                                border.width: 1
                                border.color: ThemeService.subtleBorder

                                Text {
                                    id: wsTagTxt
                                    anchors.centerIn: parent
                                    text: root.spaceBadgeFor(cardSlot.winObj)
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: ThemeService.accentSecondary
                                }
                            }
                        }

                        // Click, Middle-Click Close, and Drag-to-Space Handler
                        MouseArea {
                            id: cardMouse
                            anchors.fill: previewFrame
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            property point pressPos: Qt.point(0, 0)
                            property bool dragActive: false

                            onEntered: root.selectedIndex = cardSlot.index

                            onPressed: function(mouse) {
                                if (mouse.button === Qt.LeftButton) {
                                    pressPos = Qt.point(mouse.x, mouse.y);
                                    dragActive = false;
                                }
                            }

                            onPositionChanged: function(mouse) {
                                if (!(mouse.buttons & Qt.LeftButton)) return;
                                const dx = mouse.x - pressPos.x;
                                const dy = mouse.y - pressPos.y;
                                if (!dragActive && (dx * dx + dy * dy) > 81) {
                                    dragActive = true;
                                    root.draggingToplevel = cardSlot.winObj;
                                    root.draggingTitle = cardSlot.winTitle;
                                    root.draggingAppKey = cardSlot.appKey;
                                }
                                if (dragActive) {
                                    const pt = cardMouse.mapToItem(root, mouse.x, mouse.y);
                                    root.dragCursorX = pt.x;
                                    root.dragCursorY = pt.y;
                                }
                            }

                            onReleased: function(mouse) {
                                if (mouse.button === Qt.MiddleButton) {
                                    root.closeToplevel(cardSlot.winObj);
                                    return;
                                }
                                if (dragActive) {
                                    dragProxy.Drag.drop();
                                    dragActive = false;
                                    root.draggingToplevel = null;
                                } else if (mouse.button === Qt.LeftButton) {
                                    root.focusToplevel(cardSlot.winObj);
                                }
                            }

                            onCanceled: {
                                dragActive = false;
                                root.draggingToplevel = null;
                            }
                        }

                        // Hover Close ("×") Button (macOS Mission Control corner badge)
                        Rectangle {
                            id: closeBtn
                            visible: cardSlot.isHovered && !cardMouse.dragActive
                            anchors.top: previewFrame.top
                            anchors.right: previewFrame.right
                            anchors.margins: 9
                            width: 26
                            height: 26
                            radius: 13
                            color: closeBtnMouse.containsMouse
                                ? ThemeService.error
                                : Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.88)
                            border.width: 1
                            border.color: closeBtnMouse.containsMouse ? ThemeService.error : ThemeService.subtleBorder

                            Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 12
                                color: closeBtnMouse.containsMouse ? "#ffffff" : ThemeService.text
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeToplevel(cardSlot.winObj)
                            }
                        }

                        // Floating macOS App Icon + Window Title Pill anchored along bottom edge
                        Rectangle {
                            id: titleCapsule
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 32
                            width: Math.min(parent.width - 20, titleRow.implicitWidth + 20)
                            radius: 16
                            color: (cardSlot.isHovered || cardSlot.isSelected)
                                ? ThemeService.cardHoverBg
                                : ThemeService.islandBg
                            border.width: 1
                            border.color: (cardSlot.isHovered || cardSlot.isSelected)
                                ? ThemeService.accent
                                : ThemeService.subtleBorder

                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: 8

                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20
                                    height: 20
                                    sourceSize: Qt.size(40, 40)
                                    source: root.vectorSvgForKey(cardSlot.appKey, true)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(exposeStage.maxCardW - 72, implicitWidth)
                                    elide: Text.ElideRight
                                    text: cardSlot.winTitle
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontSmall
                                    font.weight: Font.Medium
                                    color: ThemeService.text
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Subtle Bottom Gesture & Shortcut Hint Footer ──
    Row {
        id: hintFooter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 16
        opacity: 0.72

        Text {
            text: "Click to focus  •  Drag to top bar to move Space  •  4-finger swipe down or Esc to close"
            font.family: ThemeService.uiFont
            font.pixelSize: ThemeService.fontTiny
            color: ThemeService.textSecondary
        }
    }

    // ── Floating Drag Proxy Ghost (activates DropAreas in Top Spaces Strip) ──
    Rectangle {
        id: dragProxy
        visible: root.draggingToplevel !== null
        x: root.dragCursorX - width / 2
        y: root.dragCursorY - height / 2
        width: 184
        height: 40
        radius: 20
        color: ThemeService.islandBg
        border.width: 1.5
        border.color: ThemeService.accent
        z: 100

        Drag.active: root.draggingToplevel !== null
        Drag.keys: ["dynamite-window"]
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2

        Row {
            anchors.centerIn: parent
            spacing: 8

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                sourceSize: Qt.size(40, 40)
                source: root.vectorSvgForKey(root.draggingAppKey, true)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 132
                elide: Text.ElideRight
                text: root.draggingTitle
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontSmall
                font.weight: Font.DemiBold
                color: ThemeService.text
            }
        }
    }
}

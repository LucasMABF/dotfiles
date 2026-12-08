import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

// macOS-style bottom-flush glass dock with parabolic icon magnification ("magnetism").
// Shown only when the focused workspace has 0 open windows.
Item {
    id: root

    required property bool shown

    // Mouse X inside dockRow (-1 when pointer is outside)
    property real pointerX: -1
    property bool pointerInside: false

    // Offset from the Dock's horizontal center to the 5th (rightmost) Downloads Stack icon center
    readonly property real downloadsCenterOffset: (dockRow.width > 0) ? (dockRow.width / 2 - 21) : 96

    readonly property var pinnedApps: [
        { id: "kitty",       label: "Terminal",    iconName: "kitty",              glyph: "󰆍", cmd: ["uwsm-app", "--", "kitty"] },
        { id: "zen",         label: "Zen",         iconPath: "/home/dan/.local/opt/zen-browser/browser/chrome/icons/default/default128.png", iconName: "zen-browser", glyph: "󰈹", cmd: ["uwsm-app", "--", "/home/dan/.local/bin/zen-browser"] },
        { id: "antigravity", label: "Antigravity", iconPath: Qt.resolvedUrl("../assets/antigravity.png"), iconName: "antigravity", glyph: "󰨞", cmd: ["uwsm-app", "--", "/home/dan/.local/bin/antigravity", "--ozone-platform=wayland", "--enable-wayland-ime"] },
        { id: "spotify",     label: "Spotify",     iconName: "spotify-client",     glyph: "", cmd: ["uwsm-app", "--", "spotify-launcher"] },
        { id: "downloads",   label: "Downloads",   isStack: true,                  glyph: "󰉍", cmd: ["uwsm-app", "--", "nautilus", "/home/dan/Downloads"] }
    ]

    function vectorSvgFor(appId, hovered) {
        const a1 = String(ThemeService.accent);
        const a2 = String(ThemeService.accentSecondary);
        const am = String(ThemeService.accentMuted);
        const fg = String(ThemeService.text);
        const bg = String(ThemeService.surface);
        const strokeMain = hovered ? fg : a2;

        let body = "";
        if (appId === "kitty") {
            body = `
              <rect x="6" y="10" width="52" height="44" rx="10" fill="${am}" stroke="${a1}" stroke-width="2.5"/>
              <path d="M16 24l9 8-9 8" fill="none" stroke="${strokeMain}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
              <line x1="30" y1="40" x2="46" y2="40" stroke="${a2}" stroke-width="4" stroke-linecap="round"/>
            `;
        } else if (appId === "zen") {
            body = `
              <circle cx="32" cy="32" r="22" fill="none" stroke="${a1}" stroke-width="4.5"/>
              <circle cx="32" cy="32" r="13.5" fill="none" stroke="${a2}" stroke-width="3.5" stroke-dasharray="56 22" stroke-linecap="round"/>
              <circle cx="32" cy="32" r="5" fill="${strokeMain}"/>
            `;
        } else if (appId === "antigravity") {
            body = `
              <defs>
                <linearGradient id="ag" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stop-color="${a2}"/>
                  <stop offset="100%" stop-color="${a1}"/>
                </linearGradient>
              </defs>
              <path d="M32 9L52 51H41.5L32 30.5L22.5 51H12L32 9Z" fill="url(#ag)" stroke="${strokeMain}" stroke-width="1.5" stroke-linejoin="round"/>
              <path d="M24 41.5Q32 36 40 41.5" fill="none" stroke="${fg}" stroke-width="3.2" stroke-linecap="round"/>
              <circle cx="32" cy="14" r="2.6" fill="${fg}"/>
            `;
        } else if (appId === "spotify") {
            body = `
              <circle cx="32" cy="32" r="23" fill="${am}" stroke="${a1}" stroke-width="2.5"/>
              <path d="M18 25.5c9.5-2.8 20.5-2.3 29 1.8" fill="none" stroke="${strokeMain}" stroke-width="3.8" stroke-linecap="round"/>
              <path d="M20.5 34c7.8-2.2 16.8-1.7 23.8 1.6" fill="none" stroke="${a2}" stroke-width="3.4" stroke-linecap="round"/>
              <path d="M23 42c6-1.6 13-1.2 18.5 1.3" fill="none" stroke="${a1}" stroke-width="3" stroke-linecap="round"/>
            `;
        } else if (appId === "downloads") {
            const hasItems = DownloadsService.totalCount > 0;
            const sheets = hasItems ? `
              <rect x="16" y="8.5" width="31" height="20" rx="4" fill="${fg}" fill-opacity="0.52" transform="rotate(-6 32 18)"/>
              <rect x="15.5" y="11.5" width="33" height="20" rx="4" fill="${a2}" fill-opacity="0.88" transform="rotate(4 32 21)"/>
            ` : "";
            body = `
              <defs>
                <linearGradient id="dlf" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stop-color="${a2}"/>
                  <stop offset="100%" stop-color="${a1}"/>
                </linearGradient>
              </defs>
              ${sheets}
              <path d="M8 19c0-3.1 2.5-5.5 5.6-5.5h12c1.9 0 3.7 1 4.7 2.5l2.1 3H50.4c3.1 0 5.6 2.4 5.6 5.5v24c0 3.1-2.5 5.5-5.6 5.5H13.6C10.5 54 8 51.6 8 48.5V19z" fill="${am}" stroke="${a1}" stroke-width="2.2"/>
              <rect x="8" y="24" width="48" height="30" rx="7" fill="url(#dlf)"/>
              <path d="M32 30.5v11.5m0 0l-4.6-4.6M32 42l4.6-4.6" fill="none" stroke="${bg}" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
            `;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function findEntry(appId) {
        const list = CatalogService.allApps || [];
        const q = appId.toLowerCase();
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e) continue;
            const eid = (e.id || "").toLowerCase();
            const ename = (e.name || "").toLowerCase();
            if (eid.indexOf(q) !== -1 || ename.indexOf(q) !== -1) return e;
        }
        return null;
    }

    function findRunningToplevel(appId) {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return null;
        const list = Hyprland.toplevels.values;
        const q = appId.toLowerCase();
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t) continue;
            const cls = (t.wayland && t.wayland.appId ? String(t.wayland.appId) : "").toLowerCase();
            const title = (t.title ? String(t.title) : "").toLowerCase();
            if (cls.indexOf(q) !== -1 || title.indexOf(q) !== -1) return t;
        }
        return null;
    }

    function isRunning(appId) {
        return findRunningToplevel(appId) !== null;
    }

    function focusRunningApp(appId) {
        const t = findRunningToplevel(appId);
        if (!t) return false;
        if (t.workspace && t.workspace.id) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.focus({ workspace = " + t.workspace.id + " })");
            } else {
                Hyprland.dispatch("workspace " + t.workspace.id);
            }
        }
        if (t.wayland && typeof t.wayland.activate === "function") {
            t.wayland.activate();
        } else if (t.address) {
            const addr = String(t.address).indexOf("0x") === 0 ? String(t.address) : ("0x" + String(t.address));
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.window.focus({ address = '" + addr + "' })");
            } else {
                Hyprland.dispatch("focuswindow address:" + addr);
            }
        }
        return true;
    }

    // Smooth macOS bell-curve magnification factor (0.0 .. 1.0) for an icon at `centerX`
    function magFor(centerX) {
        if (!root.pointerInside || root.pointerX < 0 || ThemeService.reducedMotion) return 0.0;
        const radius = 92.0;
        const dist = Math.abs(root.pointerX - centerX);
        if (dist >= radius) return 0.0;
        return 0.5 * (1.0 + Math.cos(Math.PI * dist / radius));
    }

    implicitWidth: Math.max(360, dockPill.implicitWidth + 40)
    implicitHeight: 96

    // Frosted macOS glass shelf flush against the bottom edge of the screen
    ClippingRectangle {
        id: dockPill
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.shown ? (parent.height - height) : (parent.height + 12)
        opacity: root.shown ? 1.0 : 0.0

        implicitWidth: dockRow.implicitWidth + 24
        height: 58
        topLeftRadius: 18
        topRightRadius: 18
        bottomLeftRadius: 0
        bottomRightRadius: 0
        antialiasing: true
        contentInsideBorder: true
        color: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.56)
        border.pixelAligned: true
        border.width: 1
        border.color: Qt.rgba(ThemeService.border.r, ThemeService.border.g, ThemeService.border.b, 0.65)

        Behavior on y {
            enabled: !ThemeService.reducedMotion
            SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.25 }
        }
        Behavior on opacity {
            enabled: !ThemeService.reducedMotion
            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
        }
    }

    // Icon row sits above dockPill (unclipped!) so magnified icons & tooltips pop cleanly above the shelf
    Row {
        id: dockRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: dockPill.y + 5
        opacity: dockPill.opacity
        height: 50
        spacing: 6

        // Non-stealing pointer tracker across the whole dock for smooth neighbor magnification
        HoverHandler {
            id: dockHover
            onPointChanged: {
                root.pointerInside = hovered;
                root.pointerX = point.position.x;
            }
            onHoveredChanged: {
                root.pointerInside = hovered;
                if (!hovered) root.pointerX = -1;
            }
        }

        Repeater {
            model: root.pinnedApps
            delegate: Item {
                id: appSlot
                required property var modelData
                readonly property var entry: root.findEntry(modelData.id)
                readonly property string resolvedIcon: root.vectorSvgFor(modelData.id, itemMouse.containsMouse)
                readonly property bool isStackSlot: Boolean(modelData.isStack)
                readonly property bool running: isStackSlot
                    ? ShellState.downloadsFanOpen
                    : root.isRunning(modelData.id)
                readonly property real mag: root.magFor(x + width / 2)

                width: 42 + Math.round(14 * mag)
                height: 50

                Behavior on width {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    id: iconTile
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2 - 11 * appSlot.mag
                    width: 40
                    height: 40
                    radius: 11
                    scale: 1.0 + 0.42 * appSlot.mag
                    transformOrigin: Item.Bottom
                    color: (itemMouse.containsMouse || (appSlot.isStackSlot && ShellState.downloadsFanOpen))
                        ? ThemeService.surfaceHover
                        : ThemeService.cardBg
                    border.width: (appSlot.isStackSlot && ShellState.downloadsFanOpen) ? 1.5 : 1
                    border.color: (itemMouse.containsMouse || (appSlot.isStackSlot && ShellState.downloadsFanOpen))
                        ? ThemeService.accent
                        : ThemeService.subtleBorder

                    Behavior on scale {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
                    }
                    Behavior on y {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
                    }
                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    Image {
                        id: dockImg
                        anchors.fill: parent
                        anchors.margins: 6
                        source: appSlot.resolvedIcon
                        sourceSize: Qt.size(96, 96)
                        visible: appSlot.resolvedIcon.length > 0 && status === Image.Ready
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        asynchronous: false
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: appSlot.resolvedIcon.length === 0 || dockImg.status !== Image.Ready
                        text: appSlot.modelData.glyph
                        font.family: ThemeService.iconFont
                        font.pixelSize: 20
                        color: itemMouse.containsMouse ? ThemeService.accent : ThemeService.text
                    }
                }

                // Running indicator dot (macOS style)
                Rectangle {
                    visible: appSlot.running
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    width: 4
                    height: 4
                    radius: 2
                    color: ThemeService.accent
                }

                MouseArea {
                    id: itemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        if (appSlot.isStackSlot) {
                            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                DownloadsService.openFolder();
                            } else {
                                ShellState.toggleDownloadsFan();
                            }
                            return;
                        }
                        if (mouse.button !== Qt.LeftButton) return;
                        ShellState.closeDownloadsFan();
                        ShellState.hideDockReveal();
                        if (root.focusRunningApp(appSlot.modelData.id)) return;
                        if (appSlot.entry) {
                            CatalogService.launchApp(appSlot.entry);
                        } else {
                            Quickshell.execDetached(appSlot.modelData.cmd);
                        }
                    }
                }
            }
        }

    }
}

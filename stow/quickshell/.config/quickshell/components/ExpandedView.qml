import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

Item {
    id: root

    readonly property real contentHeight: expandedCol.implicitHeight
    readonly property int focusedWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? Hyprland.focusedWorkspace.id : 1

    function switchWorkspace(wsId) {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
        } else {
            Hyprland.dispatch("workspace " + wsId);
        }
    }

    function appsInWs(wsId) {
        const found = [];
        const seen = {};
        function add(id) {
            if (!seen[id]) {
                seen[id] = true;
                found.push(id);
            }
        }
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return found;
        const list = Hyprland.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || !t.workspace || t.workspace.id !== wsId) continue;
            const appId = (t.wayland && t.wayland.appId ? String(t.wayland.appId) : "").toLowerCase();
            const title = (t.title ? String(t.title) : "").toLowerCase();

            // OpenClaw (CLI in terminal or WebUI in browser/PWA)
            if (title.indexOf("openclaw") !== -1 || appId.indexOf("openclaw") !== -1) {
                add("openclaw");
                continue;
            }
            if (appId.indexOf("antigravity") !== -1) {
                add("antigravity");
            } else if (appId.indexOf("zen") !== -1) {
                add("zen");
            } else if (appId.indexOf("discord") !== -1 || appId.indexOf("vesktop") !== -1 || appId.indexOf("armcord") !== -1 || appId.indexOf("webcord") !== -1) {
                add("discord");
            } else if (appId.indexOf("spotify") !== -1 || title.indexOf("spotify") !== -1) {
                add("spotify");
            } else if (appId.indexOf("kitty") !== -1) {
                add("kitty");
            }
        }
        return found;
    }

    function wsVectorSvg(appId, onActive) {
        const a1 = onActive ? String(ThemeService.accentText) : String(ThemeService.accent);
        const a2 = onActive ? String(ThemeService.accentText) : String(ThemeService.accentSecondary);
        const am = onActive ? String(ThemeService.accent) : String(ThemeService.accentMuted);
        const fg = onActive ? String(ThemeService.accentText) : String(ThemeService.text);

        let body = "";
        if (appId === "kitty") {
            body = `
              <rect x="6" y="10" width="52" height="44" rx="10" fill="${am}" stroke="${a1}" stroke-width="3.5"/>
              <path d="M16 24l9 8-9 8" fill="none" stroke="${fg}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
              <line x1="30" y1="40" x2="46" y2="40" stroke="${a2}" stroke-width="5" stroke-linecap="round"/>
            `;
        } else if (appId === "antigravity") {
            body = `
              <defs>
                <linearGradient id="agw" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stop-color="${a2}"/>
                  <stop offset="100%" stop-color="${a1}"/>
                </linearGradient>
              </defs>
              <path d="M32 9L52 51H41.5L32 30.5L22.5 51H12L32 9Z" fill="url(#agw)" stroke="${fg}" stroke-width="2" stroke-linejoin="round"/>
              <path d="M24 41.5Q32 36 40 41.5" fill="none" stroke="${fg}" stroke-width="3.5" stroke-linecap="round"/>
              <circle cx="32" cy="14" r="2.8" fill="${fg}"/>
            `;
        } else if (appId === "zen") {
            body = `
              <circle cx="32" cy="32" r="22" fill="none" stroke="${a1}" stroke-width="5.5"/>
              <circle cx="32" cy="32" r="13" fill="none" stroke="${a2}" stroke-width="4.5" stroke-dasharray="54 22" stroke-linecap="round"/>
              <circle cx="32" cy="32" r="5" fill="${fg}"/>
            `;
        } else if (appId === "spotify") {
            body = `
              <circle cx="32" cy="32" r="23" fill="${am}" stroke="${a1}" stroke-width="3.5"/>
              <path d="M18 25.5c9.5-2.8 20.5-2.3 29 1.8" fill="none" stroke="${fg}" stroke-width="4.5" stroke-linecap="round"/>
              <path d="M20.5 34c7.8-2.2 16.8-1.7 23.8 1.6" fill="none" stroke="${a2}" stroke-width="4" stroke-linecap="round"/>
              <path d="M23 42c6-1.6 13-1.2 18.5 1.3" fill="none" stroke="${a1}" stroke-width="3.5" stroke-linecap="round"/>
            `;
        } else if (appId === "discord") {
            body = `
              <g transform="translate(5, 8) scale(2.25)">
                <path fill="${fg}" d="M20.317 4.37a19.791 19.791 0 0 0-4.885-1.515.074.074 0 0 0-.079.037c-.21.375-.444.864-.608 1.25a18.27 18.27 0 0 0-5.487 0 12.64 12.64 0 0 0-.617-1.25.077.077 0 0 0-.079-.037A19.736 19.736 0 0 0 3.677 4.37a.07.07 0 0 0-.032.027C.533 9.046-.32 13.58.099 18.057a.082.082 0 0 0 .031.057 19.9 19.9 0 0 0 5.993 3.03.078.078 0 0 0 .084-.028c.462-.63.874-1.295 1.226-1.994a.076.076 0 0 0-.041-.106 13.107 13.107 0 0 1-1.872-.892.077.077 0 0 1-.008-.128 10.2 10.2 0 0 0 .372-.292.074.074 0 0 1 .077-.01c3.928 1.793 8.18 1.793 12.062 0a.074.074 0 0 1 .078.01c.12.098.246.198.373.292a.077.077 0 0 1-.006.127 12.299 12.299 0 0 1-1.873.892.077.077 0 0 0-.041.107c.36.698.772 1.362 1.225 1.993a.076.076 0 0 0 .084.028 19.839 19.839 0 0 0 6.002-3.03.077.077 0 0 0 .032-.054c.5-5.177-.838-9.674-3.549-13.66a.061.061 0 0 0-.031-.03zM8.02 15.33c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.956-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.956 2.418-2.157 2.418zm7.975 0c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.955-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.946 2.418-2.157 2.418z"/>
              </g>
            `;
        } else if (appId === "openclaw") {
            body = `
              <path d="M10.5 47.5 C9.5 43.5 13 39.5 17.8 40.2 L21.2 45.8 C17.5 50 11.8 51 10.5 47.5 Z" fill="${a2}"/>
              <path d="M17.5 41.5 C14.5 31 19.5 17.5 31 12.5 C41.5 8 52 12 54.5 20.5 C55.1 22.4 52.8 23.6 51.2 22.1 C47.2 18.4 40.5 18.2 35.2 21.8 C31 24.6 29.2 28.8 29.8 33 L22.8 44.5 C20.2 44.5 18.3 43.3 17.5 41.5 Z" fill="${fg}"/>
              <path d="M26 46 L32.2 35.8 C36.5 38 43.2 37.8 48 33.5 C49.6 32 51.9 33.2 51.2 35.3 C48.5 43.2 39.2 49 30.2 47.6 C28.5 47.3 27 46.7 26 46 Z" fill="${a1}"/>
            `;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${body}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function hasWindowsInWs(wsId) {
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return false;
        const list = Hyprland.workspaces.values;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && w.id === wsId) return true;
        }
        return false;
    }

    ColumnLayout {
        id: expandedCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        // 1. Workspace selector strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: ThemeService.radiusMedium
            color: ThemeService.cardBg
            border.width: 1
            border.color: ThemeService.subtleBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                Repeater {
                    model: 8
                    delegate: Rectangle {
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property bool isActive: root.focusedWsId === wsId
                        readonly property bool isOccupied: root.hasWindowsInWs(wsId)
                        readonly property var wsApps: root.appsInWs(wsId)

                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: ThemeService.radiusSmall
                        color: isActive ? ThemeService.accent : (wsHover.containsMouse ? ThemeService.surfaceHover : "transparent")
                        border.width: (!isActive && isOccupied) ? 1 : 0
                        border.color: ThemeService.border

                        Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(wsId)
                                font.family: ThemeService.monoFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: isActive ? Font.Bold : Font.Medium
                                color: isActive ? ThemeService.accentText : (isOccupied ? ThemeService.text : ThemeService.textSecondary)
                            }

                            Repeater {
                                model: wsApps.slice(0, 3)
                                delegate: Image {
                                    required property string modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 12
                                    height: 12
                                    source: root.wsVectorSvg(modelData, isActive)
                                    sourceSize: Qt.size(24, 24)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                            }
                        }

                        MouseArea {
                            id: wsHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.switchWorkspace(parent.wsId)
                        }
                    }
                }
            }
        }

        // 2. Media Player Card (MPRIS — shown only when media is playing or within 30s after pausing)
        Rectangle {
            visible: MediaService.isPlayingOrHeld
            Layout.fillWidth: true
            Layout.preferredHeight: 102
            radius: ThemeService.radiusMedium
            color: ThemeService.cardBg
            border.width: 1
            border.color: ThemeService.subtleBorder

            RowLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 12

                // Album Cover Art (shader-clipped rounded corners)
                ClippingRectangle {
                    Layout.preferredWidth: 74
                    Layout.preferredHeight: 74
                    radius: ThemeService.radiusSmall
                    antialiasing: true
                    color: ThemeService.surfaceHover

                    Image {
                        anchors.fill: parent
                        source: MediaService.artUrl
                        fillMode: Image.PreserveAspectCrop
                        visible: MediaService.artUrl.length > 0 && status === Image.Ready
                        asynchronous: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: MediaService.artUrl.length === 0
                        text: MediaService.isPlaying ? "󰎈" : "󰝚"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 28
                        color: MediaService.isPlaying ? ThemeService.accent : ThemeService.textSecondary
                    }
                }

                // Track Info + Progress + Controls
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.title
                        elide: Text.ElideRight
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontMedium
                        font.weight: Font.DemiBold
                        color: ThemeService.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.artist
                        elide: Text.ElideRight
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ThemeService.textSecondary
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4
                        radius: 2
                        color: ThemeService.surfaceHover
                        visible: MediaService.lengthSec > 0

                        Rectangle {
                            width: parent.width * MediaService.progress
                            height: parent.height
                            radius: 2
                            color: ThemeService.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: MediaService.lengthSec > 0
                                ? (MediaService.formatTime(MediaService.positionSec) + " / " + MediaService.formatTime(MediaService.lengthSec))
                                : (MediaService.playerName || "MPRIS")
                            font.family: ThemeService.monoFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                        }

                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: [
                                { icon: "󰒮", enabled: MediaService.canGoPrevious, act: "prev" },
                                { icon: MediaService.isPlaying ? "󰏤" : "󰐊", enabled: MediaService.canToggle, act: "toggle", primary: true },
                                { icon: "󰒭", enabled: MediaService.canGoNext, act: "next" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.preferredWidth: modelData.primary ? 32 : 28
                                Layout.preferredHeight: 28
                                radius: 14
                                opacity: modelData.enabled ? 1.0 : 0.38
                                color: modelData.primary
                                    ? ThemeService.accent
                                    : (mBtnArea.containsMouse && modelData.enabled ? ThemeService.surfaceHover : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData.icon
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 15
                                    color: parent.modelData.primary ? ThemeService.accentText : ThemeService.text
                                }

                                MouseArea {
                                    id: mBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: parent.modelData.enabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (parent.modelData.act === "prev") MediaService.previous();
                                        else if (parent.modelData.act === "toggle") MediaService.togglePlaying();
                                        else if (parent.modelData.act === "next") MediaService.next();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. Instant System Palette Switcher Bar (1-click theme switch right on Dashboard)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: ThemeService.radiusMedium
            color: ThemeService.cardBg
            border.width: 1
            border.color: ThemeService.subtleBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "󰏘"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 15
                    color: ThemeService.accent
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: ThemeService.themeName
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    font.weight: Font.Medium
                    color: ThemeService.text
                }

                RowLayout {
                    spacing: 6
                    Repeater {
                        model: CatalogService.themes
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCurTheme: ThemeService.themeId === modelData.id
                            Layout.preferredWidth: isCurTheme ? 24 : 20
                            Layout.preferredHeight: isCurTheme ? 24 : 20
                            radius: height / 2
                            color: modelData.colors ? modelData.colors.accent : ThemeService.accent
                            border.width: isCurTheme ? 2 : 1
                            border.color: isCurTheme ? ThemeService.text : Qt.rgba(1, 1, 1, 0.25)

                            Behavior on Layout.preferredWidth { NumberAnimation { duration: ThemeService.animFast } }
                            Behavior on Layout.preferredHeight { NumberAnimation { duration: ThemeService.animFast } }

                            Rectangle {
                                visible: parent.isCurTheme
                                anchors.centerIn: parent
                                width: 6
                                height: 6
                                radius: 3
                                color: modelData.colors ? modelData.colors.bg : ThemeService.bg
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CatalogService.applyTheme(modelData.id)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: morePalTxt.implicitWidth + 14
                    radius: 12
                    color: morePalMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface

                    Text {
                        id: morePalTxt
                        anchors.centerIn: parent
                        text: "Galeria ›"
                        font.family: ThemeService.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: ThemeService.textSecondary
                    }

                    MouseArea {
                        id: morePalMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.openState("launcher", "themes")
                    }
                }
            }
        }

        // 4. Quick Surface Navigation Dock
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { icon: "󰒓", label: "Central",  target: "control",  tab: "",           badge: true },
                    { icon: "󰍉", label: "Apps",     target: "launcher", tab: "apps" },
                    { icon: "󰏘", label: "Temas",    target: "launcher", tab: "themes" },
                    { icon: "󰸉", label: "Fundos",   target: "launcher", tab: "wallpapers" },
                    { icon: "󰒔", label: "Ajustes",  target: "settings", tab: "" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    radius: ThemeService.radiusMedium
                    color: navArea.containsMouse ? ThemeService.cardHoverBg : ThemeService.cardBg
                    border.width: 1
                    border.color: navArea.containsMouse ? ThemeService.accent : ThemeService.subtleBorder

                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.icon
                            font.family: ThemeService.iconFont
                            font.pixelSize: 16
                            color: ThemeService.accent
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.text
                        }
                    }

                    Rectangle {
                        visible: Boolean(modelData.badge) && NotificationService.unreadCount > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        height: 15
                        width: Math.max(15, navBadgeTxt.implicitWidth + 8)
                        radius: 7.5
                        color: ThemeService.accent

                        Text {
                            id: navBadgeTxt
                            anchors.centerIn: parent
                            text: String(NotificationService.unreadCount)
                            font.family: ThemeService.monoFont
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: ThemeService.accentText
                        }
                    }

                    MouseArea {
                        id: navArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.openState(modelData.target, modelData.tab)
                    }
                }
            }
        }
    }
}

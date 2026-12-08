import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "theme"
import "state"
import "services"
import "components"

ShellRoot {
    // Instantiate the activity collector at startup (singletons are lazy); it runs
    // independently of the Activity view and only when tracking is enabled.
    readonly property bool activityCollectorRunning: ActivityService.trackingEnabled
    id: root

    // Initialize singletons eagerly so NotificationServer, PipeWire trackers & catalogs register immediately
    Component.onCompleted: {
        const _n = NotificationService.unreadCount;
        const _a = AudioService.available;
        const _b = BrightnessService.available;
        const _t = ThemeService.themeId;
        const _c = CatalogService.wallpapers.length;
        const _d = DownloadsService.totalCount;
    }

    // External IPC control (`qs ipc call <target> <method> [args...]`)
    IpcHandler {
        target: "island"

        function toggle(): string {
            ShellState.toggleState("expanded", "");
            return ShellState.current;
        }
        function reveal(): string {
            ShellState.toggleReveal();
            return ShellState.tucked ? "tucked" : "revealed";
        }
        function expanded(): string {
            ShellState.toggleState("expanded", "");
            return ShellState.current;
        }
        function network(tab: string): string {
            ShellState.openState("network", tab === "bluetooth" ? "bluetooth" : "wifi");
            return ShellState.current + ":" + ShellState.networkTab;
        }
        function home(): string {
            ShellState.toggleState("home", "");
            return ShellState.current;
        }
        function clearNotifications(): string {
            NotificationService.clearHistory();
            return "cleared";
        }
        function open(stateName: string): string {
            ShellState.openState(stateName, "");
            return ShellState.current;
        }
        function launcher(): string {
            ShellState.toggleState("launcher", "apps");
            return ShellState.current;
        }
        function themes(): string {
            ShellState.toggleWallpaperPicker("themes");
            return ShellState.wallpaperPickerOpen ? "themes" : "closed";
        }
        function wallpapers(): string {
            ShellState.toggleWallpaperPicker("wallpapers");
            return ShellState.wallpaperPickerOpen ? "wallpapers" : "closed";
        }
        function control(): string {
            ShellState.toggleState("control", "");
            return ShellState.current;
        }
        function calendar(): string {
            ShellState.toggleCalendarPopup();
            return ShellState.calendarPopupOpen ? "open" : "closed";
        }
        function settings(): string {
            ShellState.toggleState("settings", "");
            return ShellState.current;
        }
        function close(): string {
            ShellState.closeAll();
            return ShellState.current;
        }
        function status(): string {
            return JSON.stringify({
                state: ShellState.current,
                tab: ShellState.launcherTab,
                theme: ThemeService.themeId,
                wallpaper: CatalogService.currentWallpaper || ThemeService.activeWallpaper,
                islandMode: ThemeService.islandMode,
                edgeGap: ThemeService.edgeGap,
                unreadNotifications: NotificationService.unreadCount,
                activeAlert: NotificationService.hasActiveAlert
            });
        }
        function setMode(modeName: string): string {
            if (modeName === "floating" || modeName === "notch") {
                ThemeService.updateSetting("islandMode", modeName);
            }
            return ThemeService.islandMode;
        }
    }

    IpcHandler {
        target: "media"

        // Toggle the vinyl popover with keyboard focus (Space play/pause, ←/→ prev/next, Esc close)
        function popup(): string {
            ShellState.toggleMediaPopupPinned();
            return ShellState.mediaPopupPinned ? "open" : "closed";
        }
        // pref: "music" | "video" | "auto" for the currently shown source
        function classify(pref: string): string {
            MediaService.setSourcePreference(pref);
            return MediaService.sourceKey + ":" + MediaService.sourcePreference;
        }
        function cyclePlayer(): string {
            MediaService.cyclePlayer();
            return MediaService.playerName;
        }
        function status(): string {
            return JSON.stringify({
                player: MediaService.playerName,
                source: MediaService.sourceKey,
                playing: MediaService.isPlaying,
                kind: MediaService.classification.kind,
                reason: MediaService.classification.reason,
                preference: MediaService.sourcePreference,
                players: MediaService.playerCount,
                popupOpen: ShellState.mediaPopupOpen,
                vinylAngle: Math.round(MediaService.vinylAngle * 10) / 10
            });
        }
    }

    IpcHandler {
        target: "net"
        // Known / open networks connect, secured new ones open the password prompt
        function wifiConnect(ssid: string): string {
            ShellState.openState("network", "wifi");
            NetworkBluetoothService.connectWifi(ssid);
            return NetworkBluetoothService.wifiPasswordFor.length > 0 ? "password-required" : "connecting";
        }
        function status(): string {
            const S = NetworkBluetoothService;
            return JSON.stringify({
                wifi: { available: S.wifiAvailable, enabled: S.wifiEnabled, ssid: S.wifiSsid, signal: S.wifiSignal,
                        scanning: S.wifiScanning, networks: S.wifiNetworks.map(n => n.ssid + "|" + n.signal + "|" + n.security + (n.known ? "|known" : "")),
                        passwordFor: S.wifiPasswordFor, error: S.wifiError },
                bluetooth: { available: S.btAvailable, enabled: S.btEnabled, scanning: S.btScanning,
                        devices: S.btDevices.map(d => d.name + "|" + d.mac + (d.paired ? "|paired" : "") + (d.connected ? "|connected" : "")
                                                  + (d.batteryAvailable ? "|bat " + d.battery : "")) },
                ethernet: S.ethernetConnected
            });
        }
    }

    IpcHandler {
        target: "display"
        function open(): string { ShellState.openState("display", ""); return "display"; }
        function keep(): string { DisplayService.confirm(); return "confirm requested"; }
        function revert(): string { DisplayService.revert(); return "revert requested"; }
        function status(): string {
            return JSON.stringify({ outputs: DisplayService.outputs.map(o => o.output + " " + o.mode + " x" + o.scale),
                                    trial: DisplayService.trial, error: DisplayService.error });
        }
    }

    IpcHandler {
        target: "activity"
        function status(): string {
            return JSON.stringify({
                tracking: ActivityService.trackingEnabled,
                active: ActivityService.active,
                idle: ActivityService.idle,
                locked: ActivityService.locked,
                app: ActivityService.currentApp,
                pending: ActivityService.pending.length
            });
        }
        function pause(): string { ActivityService.setTracking(false); return "paused"; }
        function resume(): string { ActivityService.setTracking(true); return "tracking"; }
        function flush(): string { ActivityService.tick(true); return "flushed"; }
        function clear(): string { ActivityService.clearHistory(); return "cleared"; }
    }

    IpcHandler {
        target: "weather"
        function refresh(): string {
            WeatherService.refresh(true);
            return "refreshing";
        }
        function status(): string {
            return JSON.stringify({
                status: WeatherService.status,
                error: WeatherService.error,
                location: WeatherService.placeName,
                stale: WeatherService.isStale,
                loading: WeatherService.loading
            });
        }
    }

    IpcHandler {
        target: "osd"

        function showVolume(): string {
            AudioService.showCurrentOsd();
            return String(AudioService.volumePercent);
        }
        function showBrightness(pct: string): string {
            BrightnessService.showExternalOsd(pct);
            return String(BrightnessService.percent);
        }
    }

    IpcHandler {
        target: "shell"

        function refreshState(): string {
            ThemeService.reloadFiles();
            CatalogService.refreshCatalogs();
            NetworkBluetoothService.refresh();
            BrightnessService.refresh();
            return ThemeService.themeId + ":" + ShellState.current;
        }
    }

    function resolveInitialOverviewScope(): int {
        const ws = Hyprland.focusedWorkspace;
        const wsId = (ws && ws.id && ws.id > 0) ? ws.id : 1;
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return wsId;
        const list = Hyprland.toplevels.values;
        let currentCount = 0;
        let totalCount = 0;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || !t.workspace) continue;
            totalCount++;
            if (t.workspace.id === wsId) currentCount++;
        }
        return (currentCount > 0 || totalCount === 0) ? wsId : -1;
    }

    IpcHandler {
        target: "overview"

        function open(): string {
            Hyprland.refreshToplevels();
            if (!ShellState.overviewOpen) {
                ShellState.openOverview(root.resolveInitialOverviewScope());
            }
            return "open";
        }
        function close(): string {
            ShellState.closeOverview();
            return "closed";
        }
        function toggle(): string {
            Hyprland.refreshToplevels();
            if (ShellState.overviewOpen) {
                ShellState.closeOverview();
                return "closed";
            }
            ShellState.openOverview(root.resolveInitialOverviewScope());
            return "open";
        }
        function all(): string {
            Hyprland.refreshToplevels();
            ShellState.openOverview(-1);
            return "all";
        }
        function swipeDown(): string {
            if (ShellState.overviewOpen) {
                ShellState.closeOverview();
                return "closed-overview";
            }
            if (ShellState.isInteractiveOpen || ShellState.calendarPopupOpen || ShellState.dockTouchRevealed || ShellState.downloadsFanOpen) {
                ShellState.closeAll();
                return "closed-panel";
            }
            if (Hyprland.usingLua) {
                Hyprland.dispatch("hl.dsp.workspace.toggle_special('magic')");
            } else {
                Hyprland.dispatch("togglespecialworkspace magic");
            }
            return "toggled-scratchpad";
        }
        function status(): string {
            return JSON.stringify({
                open: ShellState.overviewOpen,
                workspaceScope: ShellState.overviewWorkspaceId,
                query: ShellState.overviewQuery
            });
        }
    }

    IpcHandler {
        target: "downloads"

        function toggle(): string {
            DownloadsService.refresh();
            ShellState.toggleDownloadsFan();
            return ShellState.downloadsFanOpen ? "open" : "closed";
        }
        function open(): string {
            DownloadsService.refresh();
            ShellState.openDownloadsFan();
            return "open";
        }
        function close(): string {
            ShellState.closeDownloadsFan();
            ShellState.hideDockReveal();
            return "closed";
        }
        function status(): string {
            return JSON.stringify({
                open: ShellState.downloadsFanOpen,
                totalCount: DownloadsService.totalCount,
                shownCount: (DownloadsService.recentItems || []).length
            });
        }
    }

    IpcHandler {
        target: "dock"

        function toggle(): string {
            if (ShellState.overviewOpen) {
                ShellState.closeOverview();
                return "closed-overview";
            }
            ShellState.toggleDockReveal();
            return ShellState.dockTouchRevealed ? "shown" : "hidden";
        }
        function show(): string {
            if (ShellState.overviewOpen) {
                ShellState.closeOverview();
                return "closed-overview";
            }
            ShellState.showDockReveal();
            return "shown";
        }
        function hide(): string {
            ShellState.hideDockReveal();
            return "hidden";
        }
    }

    // Per-monitor Unified Dynamic Island Surface
    Variants {
        model: Quickshell.screens

        delegate: Scope {
            id: screenScope
            required property var modelData

            readonly property var hyprMon: modelData ? Hyprland.monitorFor(modelData) : null
            readonly property bool isRealScreen: Boolean(
                modelData
                && modelData.name
                && modelData.name.length > 0
                && !modelData.name.startsWith("Placeholder")
                && modelData.width > 0
                && modelData.height > 0
                && hyprMon
            )
            readonly property bool shouldShowOnScreen: {
                if (!isRealScreen) return false;
                const pref = ThemeService.primaryMonitor;
                if (pref === "all") return true;
                if (pref === "auto") {
                    if (Hyprland.focusedMonitor) {
                        return hyprMon && hyprMon.name === Hyprland.focusedMonitor.name;
                    }
                    return modelData.name === Quickshell.screens[0].name;
                }
                return modelData.name === pref || Quickshell.screens.length === 1;
            }

            readonly property bool activeWsFullscreen: Boolean(
                hyprMon && hyprMon.activeWorkspace && hyprMon.activeWorkspace.hasFullscreen
            )

            readonly property bool hideIslandForFullscreen: ThemeService.hideOnFullscreen
                && activeWsFullscreen
                && !ShellState.isInteractiveOpen
                && !ShellState.isNotifState
                && !ShellState.isOsdState
                && !ShellState.downloadsFanOpen

            // True only when the focused workspace has 0 open windows
            readonly property bool activeWsEmpty: {
                const ws = Hyprland.focusedWorkspace;
                if (!ws) return false;
                if (!Hyprland.toplevels || !Hyprland.toplevels.values) {
                    return !ws.toplevels || !ws.toplevels.values || ws.toplevels.values.length === 0;
                }
                const list = Hyprland.toplevels.values;
                for (let i = 0; i < list.length; i++) {
                    const t = list[i];
                    if (t && t.workspace && t.workspace.id === ws.id) return false;
                }
                return true;
            }

            // 0. macOS-style Top Menu Bar Window (dedicated 24px layer so Hyprland blurs only the bar)
            PanelWindow {
                id: menuBarWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen && !screenScope.hideIslandForFullscreen
                color: "transparent"

                anchors {
                    top: true
                    left: true
                    right: true
                }

                implicitHeight: ThemeService.barHeight
                exclusiveZone: 0
                exclusionMode: ExclusionMode.Ignore

                WlrLayershell.namespace: "dynamite-menubar"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                mask: Region {
                    Region { item: topMenuBar.leftHitItem }
                    Region { item: topMenuBar.rightHitItem }
                }

                MacMenuBar {
                    id: topMenuBar
                    anchors.fill: parent
                }
            }

            // 1. Unified Morphing Dynamic Island Window (stable full-height transparent layer, Region-masked!)
            PanelWindow {
                id: islandWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen && !screenScope.hideIslandForFullscreen
                color: "transparent"

                anchors {
                    top: true
                    left: true
                    right: true
                }

                implicitHeight: screenScope.modelData.height
                exclusiveZone: (ThemeService.reserveSpace && !screenScope.activeWsFullscreen && ThemeService.islandMode !== "notch")
                    ? 46
                    : 0
                exclusionMode: (ThemeService.reserveSpace && !screenScope.activeWsFullscreen && ThemeService.islandMode !== "notch")
                    ? ExclusionMode.Normal
                    : ExclusionMode.Ignore

                WlrLayershell.namespace: "dynamite-island"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: ShellState.needsKeyboard
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                // Only intercept pointer events inside the exact capsule bounds unless an interactive panel is open
                mask: Region {
                    item: (ShellState.isInteractiveOpen || ShellState.calendarPopupOpen || ShellState.trayMenuOpen || ShellState.downloadsFanOpen || ShellState.mediaPopupPinned)
                        ? backdropDismissArea
                        : islandWidget
                    Region { item: islandWidget }
                    Region { item: edgeSensor }
                    Region { item: clusterBridge }
                    Region { item: notifBellPill }
                    Region { item: downloadsFanOverlay }
                    Region { item: vinylPopup.hitItem }
                }

                // Full-screen fullBackdrop MouseArea handles click-outside dismissal cleanly

                Item {
                    id: fullBackdrop
                    anchors.fill: parent

                    readonly property bool bellActive: NotificationService.unreadCount > 0
                        && !ShellState.isInteractiveOpen
                        && !screenScope.hideIslandForFullscreen
                    readonly property real bellGap: islandWidget.tucked ? 6 : 8
                    readonly property real bellLiveSize: Math.max(12, Math.min(36, islandWidget.height))
                    property real bellCenterShift: bellActive ? ((bellGap + bellLiveSize) / 2.0) : 0.0

                    Behavior on bellCenterShift {
                        enabled: !ThemeService.reducedMotion
                        SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.1 }
                    }

                    // Click-outside dismissal layer when interactive open (leaves bottom 62px Dock uncovered when Fan is open)
                    MouseArea {
                        id: backdropDismissArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: ShellState.downloadsFanOpen ? 62 : 0
                        enabled: ShellState.isInteractiveOpen || ShellState.calendarPopupOpen || ShellState.trayMenuOpen || ShellState.downloadsFanOpen || ShellState.mediaPopupPinned
                        onClicked: ShellState.closeAll()
                    }

                    // Invisible hover strip living inside Hyprland's top gap (screen edge ↔ windows).
                    // Hovering it reveals both the tucked island and the notification bell as one unit.
                    Item {
                        id: edgeSensor
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(islandWidget.width + (fullBackdrop.bellActive ? (fullBackdrop.bellGap + fullBackdrop.bellLiveSize) : 0) + 160, 300)
                        height: Math.max(4, ThemeService.barHeight)

                        HoverHandler {
                            id: topGapHover
                            onHoveredChanged: ShellState.setEdgeHover(hovered || bridgeHover.hovered || bellHoverHandler.hovered)
                        }
                    }

                    // Seamless hover bridge across the gap between Island and Notification Bell so they act as one element
                    Item {
                        id: clusterBridge
                        visible: fullBackdrop.bellActive && !islandWidget.tucked
                        x: islandWidget.x + islandWidget.width
                        y: notifBellPill.y
                        width: visible ? (fullBackdrop.bellGap + notifBellPill.width) : 0
                        height: notifBellPill.height

                        HoverHandler {
                            id: bridgeHover
                            onHoveredChanged: ShellState.setEdgeHover(topGapHover.hovered || hovered || bellHoverHandler.hovered)
                        }
                    }

                    DynamicIsland {
                        id: islandWidget
                        x: Math.round((fullBackdrop.width - width) / 2.0 - fullBackdrop.bellCenterShift)
                        availWidth: screenScope.modelData.width
                        availHeight: screenScope.modelData.height
                        focus: ShellState.needsKeyboard && !ShellState.calendarPopupOpen && !ShellState.downloadsFanOpen && !ShellState.mediaPopupPinned
                    }

                    // Vinyl now-playing popover hanging under the menubar audio module (music only)
                    VinylPopup {
                        id: vinylPopup
                        readonly property point pillPos: topMenuBar.mediaHitItem.mapToItem(topMenuBar, 0, 0)
                        anchorX: pillPos.x
                        topY: ThemeService.barHeight + 6
                        screenWidth: fullBackdrop.width
                    }

                    // Calendar popover anchored below the Date module in MacMenuBar
                    ClippingRectangle {
                        id: calendarPopover
                        readonly property point datePos: topMenuBar.dateHitItem.mapToItem(topMenuBar, topMenuBar.dateHitItem.width / 2, topMenuBar.height)
                        readonly property real desiredX: datePos.x - width / 2
                        x: Math.max(12, Math.min(fullBackdrop.width - width - 12, desiredX))
                        y: ThemeService.barHeight + 6
                        width: 320
                        height: 288
                        radius: ThemeService.radiusLarge
                        antialiasing: true
                        contentInsideBorder: true
                        color: ThemeService.islandBg
                        border.pixelAligned: true
                        border.width: 1
                        border.color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.55)

                        visible: opacity > 0.01
                        opacity: ShellState.calendarPopupOpen ? 1.0 : 0.0
                        scale: ShellState.calendarPopupOpen ? 1.0 : 0.94
                        transformOrigin: Item.Top

                        Behavior on opacity {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            enabled: !ThemeService.reducedMotion
                            SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.01 }
                        }

                        // Absorb clicks inside the popover so backdrop doesn't dismiss it
       MouseArea { anchors.fill: parent }

                        CalendarView {
                            anchors.fill: parent
                            anchors.margins: 14
                        }
                    }

                    // Right-click "Quit" popover anchored below Background Apps Capsule
                    ClippingRectangle {
                        id: trayQuitPopover
                        readonly property real desiredX: ShellState.trayMenuX - width / 2
                        x: Math.max(12, Math.min(fullBackdrop.width - width - 12, desiredX))
                        y: ThemeService.barHeight + 5
                        width: Math.max(132, quitRow.implicitWidth + 28)
                        height: 60
                        radius: ThemeService.radiusMedium
                        antialiasing: true
                        contentInsideBorder: true
                        color: ThemeService.islandBg
                        border.pixelAligned: true
                        border.width: 1
                        border.color: ThemeService.subtleBorder

                        visible: opacity > 0.01
                        opacity: ShellState.trayMenuOpen ? 1.0 : 0.0
                        scale: ShellState.trayMenuOpen ? 1.0 : 0.92
                        transformOrigin: Item.Top

                        Behavior on opacity {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            enabled: !ThemeService.reducedMotion
                            SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.01 }
                        }

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                Layout.leftMargin: 6
                                elide: Text.ElideRight
                                text: ShellState.trayMenuLabel
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: ThemeService.textSecondary
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: ThemeService.radiusSmall
                                color: quitItemMouse.containsMouse
                                    ? Qt.rgba(ThemeService.error.r, ThemeService.error.g, ThemeService.error.b, 0.18)
                                    : ThemeService.surface

                                Row {
                                    id: quitRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰅖"
                                        font.family: ThemeService.iconFont
                                        font.pixelSize: 12
                                        color: ThemeService.error
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Quit"
                                        font.family: ThemeService.uiFont
                                        font.pixelSize: ThemeService.fontSmall
                                        font.weight: Font.Medium
                                        color: quitItemMouse.containsMouse ? ThemeService.error : ThemeService.text
                                    }
                                }

                                MouseArea {
                                    id: quitItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const tgt = ShellState.trayMenuTarget;
                                        ShellState.closeAll();
                                        Quickshell.execDetached(["bash", "/home/dan/dotfiles/scripts/tray-quit.sh", tgt]);
                                    }
                                }
                            }
                        }
                    }

                    // macOS-style Left-Curving Downloads Fan Stack anchored above the 5th Dock slot
                    DownloadsFanView {
                        id: downloadsFanOverlay
                        anchorCenterX: fullBackdrop.width / 2 + dockWidget.downloadsCenterOffset
                        dockTopY: fullBackdrop.height - 62
                    }
                }
                // Independent Notification Bell Circle locked in 1:1 sync beside the Island (zero overlap, unified motion)
                Rectangle {
                    id: notifBellPill
                    readonly property bool tucked: islandWidget.tucked
                    visible: fullBackdrop.bellActive
                    width: Math.round(fullBackdrop.bellLiveSize)
                    height: Math.round(fullBackdrop.bellLiveSize)
                    x: Math.round(islandWidget.x + islandWidget.width + fullBackdrop.bellGap)
                    y: Math.round(islandWidget.y + (islandWidget.height - height) / 2.0)
                    radius: height / 2.0
                    color: tucked
                        ? Qt.rgba(ThemeService.islandBg.r, ThemeService.islandBg.g, ThemeService.islandBg.b, 0.0)
                        : (bellHover.containsMouse ? ThemeService.surfaceHover : ThemeService.islandBg)
                    border.width: 1
                    border.color: tucked
                        ? Qt.rgba(ThemeService.subtleBorder.r, ThemeService.subtleBorder.g, ThemeService.subtleBorder.b, 0.0)
                        : (bellHover.containsMouse ? ThemeService.accent : ThemeService.subtleBorder)

                    Behavior on color { ColorAnimation { duration: ThemeService.animMed } }

                    HoverHandler {
                        id: bellHoverHandler
                        onHoveredChanged: ShellState.setEdgeHover(topGapHover.hovered || bridgeHover.hovered || hovered)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰂚"
                        font.family: ThemeService.iconFont
                        font.pixelSize: notifBellPill.tucked ? 12 : 15
                        color: notifBellPill.tucked ? ThemeService.text : ThemeService.accent

                        Behavior on font.pixelSize {
                            enabled: !ThemeService.reducedMotion
                            NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic }
                        }
                    }

                    // Small badge dot showing unread notification count
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: notifBellPill.tucked ? 2 : -2
                        anchors.rightMargin: notifBellPill.tucked ? 0 : -2
                        height: notifBellPill.tucked ? 11 : 14
                        width: Math.max(height, bellCntTxt.implicitWidth + (notifBellPill.tucked ? 4 : 6))
                        radius: height / 2
                        color: ThemeService.accent
                        border.width: notifBellPill.tucked ? 0 : 1
                        border.color: ThemeService.islandBg

                        Text {
                            id: bellCntTxt
                            anchors.centerIn: parent
                            text: NotificationService.unreadCount > 9 ? "9+" : String(NotificationService.unreadCount)
                            font.family: ThemeService.monoFont
                            font.pixelSize: notifBellPill.tucked ? 7 : 9
                            font.weight: Font.Bold
                            color: ThemeService.accentText
                        }
                    }

                    MouseArea {
                        id: bellHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.openState("control", "")
                    }
                }

            }

            // 1b. Wallpaper carousel / theme selector overlay (only mapped while open or fading)
            PanelWindow {
                id: pickerWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen && (ShellState.wallpaperPickerOpen || pickerContent.visible)
                color: "transparent"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.namespace: "dynamite-picker"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: ShellState.wallpaperPickerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                WallpaperCarousel { id: pickerContent }
            }

            // 2. Secondary Click-Through OSD Pill (only shown if hardware keys pressed while an interactive panel is already open)
            PanelWindow {
                id: osdWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen && ShellState.osdVisible
                color: "transparent"

                anchors {
                    bottom: true
                    left: true
                    right: true
                }
                margins.bottom: 28
                implicitHeight: 52
                exclusionMode: ExclusionMode.Ignore

                WlrLayershell.namespace: "dynamite-osd"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                mask: Region {}

                OsdOverlay {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                }
            }

            // 3. Bottom App Dock (shown when workspace is empty, revealed via touch, or Downloads Fan is open)
            PanelWindow {
                id: dockWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen
                    && (!screenScope.activeWsFullscreen || ShellState.downloadsFanOpen)
                    && (screenScope.activeWsEmpty || ShellState.dockTouchRevealed || ShellState.downloadsFanOpen || dockWidget.opacity > 0.01)
                color: "transparent"

                anchors {
                    bottom: true
                    left: true
                    right: true
                }
                margins.bottom: 0
                implicitHeight: 96
                exclusiveZone: 0
                exclusionMode: ExclusionMode.Ignore

                WlrLayershell.namespace: "dynamite-dock"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                mask: Region { item: dockWidget }

                AppDock {
                    id: dockWidget
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    shown: (screenScope.activeWsEmpty || ShellState.dockTouchRevealed || ShellState.downloadsFanOpen) && !ShellState.overviewOpen
                }
            }

            // 4. macOS-style Mission Control Overview (4-finger swipe up / SUPER + Tab)
            PanelWindow {
                id: overviewWindow
                screen: screenScope.modelData
                visible: screenScope.shouldShowOnScreen && (ShellState.overviewOpen || overviewFadeHost.opacity > 0.01)
                color: "transparent"

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusiveZone: 0
                exclusionMode: ExclusionMode.Ignore

                WlrLayershell.namespace: "dynamite-overview"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: ShellState.overviewOpen
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                Item {
                    id: overviewFadeHost
                    anchors.fill: parent
                    opacity: ShellState.overviewOpen ? 1.0 : 0.0
                    scale: ShellState.overviewOpen ? 1.0 : 0.965

                    Behavior on opacity {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    Loader {
                        id: overviewLoader
                        anchors.fill: parent
                        active: overviewWindow.visible
                        sourceComponent: MissionControlView {
                            anchors.fill: parent
                        }
                    }
                }
            }
        }
    }
}

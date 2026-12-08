pragma Singleton

import QtQuick
import Quickshell
import "../theme"

Singleton {
    id: root

    // Primary Dynamic Island states:
    // "collapsed" | "osd" | "notification" | "preview" | "expanded" | "control" | "launcher" | "calendar" | "settings"
    property string current: "collapsed"
    property string launcherTab: "apps"     // "apps" | "themes" | "wallpapers"
    property string searchQuery: ""
    property bool powerMenuOpen: false
    property bool sinkSelectorOpen: false
    property bool wifiSelectorOpen: false
    property bool btSelectorOpen: false
    property bool calendarPopupOpen: false
    property bool trayMenuOpen: false
    property string trayMenuTarget: ""
    property string trayMenuLabel: ""
    property real trayMenuX: 0
    property bool overviewOpen: false
    property int overviewWorkspaceId: 1     // -1 = All Spaces, -99 = Scratchpad, 1..8 = Workspace ID
    property string overviewQuery: ""
    property bool dockTouchRevealed: false  // Temporarily reveals AppDock over open windows on bottom-edge short swipe
    property bool downloadsFanOpen: false   // macOS-style left-curving Downloads Fan Stack above the 5th Dock slot
    property bool pointerInside: false

    // ── Edge tuck (island hidden inside the top gap between screen edge and windows) ──
    property bool edgeHover: false          // pointer over the invisible sensor strip in the gap
    property bool pinnedReveal: false       // toggled by Super+N (`qs ipc call island reveal`)
    property bool tuckReady: false          // becomes true after the collapse animation settled
    readonly property bool wantsTuck: current === "collapsed"
        && !pointerInside
        && !edgeHover
        && !pinnedReveal
    readonly property bool tucked: wantsTuck && tuckReady

    onWantsTuckChanged: {
        if (wantsTuck) {
            tuckTimer.interval = Math.max(0, ThemeService.tuckDelayMs);
            tuckTimer.restart();
        } else {
            tuckTimer.stop();
            root.tuckReady = false;     // reveal immediately
        }
    }

    function setEdgeHover(inside) {
        root.edgeHover = inside;
    }

    function toggleReveal() {
        if (root.isInteractiveOpen) {
            closeAll();
            root.pinnedReveal = false;
            return;
        }
        root.pinnedReveal = !root.pinnedReveal;
    }

    Timer {
        id: tuckTimer
        interval: 900
        repeat: false
        onTriggered: root.tuckReady = root.wantsTuck
    }

    Component.onCompleted: if (wantsTuck) tuckTimer.restart()
    readonly property bool isCollapsed: current === "collapsed"
    readonly property bool isOsdState: current === "osd"
    readonly property bool isNotifState: current === "notification"
    readonly property bool isPreview: current === "preview"
    readonly property bool isInteractiveOpen: current === "expanded"
        || current === "control"
        || current === "launcher"
        || current === "settings"
    readonly property bool needsKeyboard: isInteractiveOpen || calendarPopupOpen || downloadsFanOpen

    // Transient OSD payload (volume / brightness)
    property bool osdVisible: false         // Secondary pill only when interactive panel is already open
    property string osdKind: "volume"       // "volume" | "brightness"
    property int osdValue: 0
    property bool osdMuted: false
    property string osdLabel: ""

    signal stateChangedExplicitly(string newState)

    function toggleCalendarPopup() {
        root.calendarPopupOpen = !root.calendarPopupOpen;
    }

    function openState(target, subTab) {
        hoverEnterTimer.stop();
        hoverExitTimer.stop();
        osdHideTimer.stop();
        root.osdVisible = false;
        if (subTab && subTab.length > 0) {
            root.launcherTab = subTab;
        }
        if (target === "launcher") {
            root.searchQuery = "";
        }
        root.powerMenuOpen = false;
        root.pinnedReveal = false;
        root.calendarPopupOpen = false;
        root.downloadsFanOpen = false;
        root.overviewOpen = false;
        root.overviewQuery = "";
        root.dockTouchRevealed = false;
        dockHideTimer.stop();
        root.current = target;
        root.stateChangedExplicitly(target);
    }

    function openDownloadsFan() {
        hoverEnterTimer.stop();
        hoverExitTimer.stop();
        osdHideTimer.stop();
        dockHideTimer.stop();
        root.osdVisible = false;
        root.powerMenuOpen = false;
        root.sinkSelectorOpen = false;
        root.wifiSelectorOpen = false;
        root.btSelectorOpen = false;
        root.calendarPopupOpen = false;
        root.trayMenuOpen = false;
        root.overviewOpen = false;
        root.overviewQuery = "";
        root.searchQuery = "";
        root.current = "collapsed";
        root.downloadsFanOpen = true;
    }

    function closeDownloadsFan() {
        root.downloadsFanOpen = false;
    }

    function toggleDownloadsFan() {
        if (root.downloadsFanOpen) {
            closeDownloadsFan();
        } else {
            openDownloadsFan();
        }
    }

    function showDockReveal() {
        root.dockTouchRevealed = true;
        dockHideTimer.restart();
    }

    function hideDockReveal() {
        dockHideTimer.stop();
        root.dockTouchRevealed = false;
    }

    function toggleDockReveal() {
        if (root.dockTouchRevealed) {
            hideDockReveal();
        } else {
            showDockReveal();
        }
    }

    Timer {
        id: dockHideTimer
        interval: 4800
        repeat: false
        onTriggered: root.dockTouchRevealed = false
    }

    function openOverview(initialWsId) {
        hoverEnterTimer.stop();
        hoverExitTimer.stop();
        osdHideTimer.stop();
        root.osdVisible = false;
        root.powerMenuOpen = false;
        root.sinkSelectorOpen = false;
        root.wifiSelectorOpen = false;
        root.btSelectorOpen = false;
        root.calendarPopupOpen = false;
        root.trayMenuOpen = false;
        root.downloadsFanOpen = false;
        root.pinnedReveal = false;
        root.dockTouchRevealed = false;
        dockHideTimer.stop();
        root.searchQuery = "";
        root.current = "collapsed";
        root.overviewQuery = "";
        if (initialWsId !== undefined && initialWsId !== null) {
            root.overviewWorkspaceId = initialWsId;
        }
        root.overviewOpen = true;
    }

    function closeOverview() {
        root.overviewQuery = "";
        root.overviewOpen = false;
    }

    function toggleOverview(initialWsId) {
        if (root.overviewOpen) {
            closeOverview();
        } else {
            openOverview(initialWsId);
        }
    }

    function toggleState(target, subTab) {
        if (root.current === target && (!subTab || root.launcherTab === subTab)) {
            closeAll();
        } else {
            openState(target, subTab || "");
        }
    }

    function closeAll() {
        hoverEnterTimer.stop();
        hoverExitTimer.stop();
        osdHideTimer.stop();
        root.osdVisible = false;
        root.powerMenuOpen = false;
        root.sinkSelectorOpen = false;
        root.wifiSelectorOpen = false;
        root.btSelectorOpen = false;
        root.calendarPopupOpen = false;
        root.trayMenuOpen = false;
        root.downloadsFanOpen = false;
        root.overviewOpen = false;
        root.overviewQuery = "";
        root.dockTouchRevealed = false;
        dockHideTimer.stop();
        root.searchQuery = "";
        root.current = "collapsed";
        root.stateChangedExplicitly("collapsed");
    }

    function openTrayMenu(target, label, centerX) {
        if (root.trayMenuOpen && root.trayMenuTarget === target) {
            root.trayMenuOpen = false;
            return;
        }
        root.calendarPopupOpen = false;
        root.trayMenuTarget = target;
        root.trayMenuLabel = label;
        root.trayMenuX = centerX;
        root.trayMenuOpen = true;
    }

    function handleEscape() {
        if (root.overviewOpen) {
            if (root.overviewQuery.length > 0) {
                root.overviewQuery = "";
            } else {
                closeOverview();
            }
            return;
        }
        if (root.downloadsFanOpen) {
            closeDownloadsFan();
            hideDockReveal();
            return;
        }
        if (root.trayMenuOpen) {
            root.trayMenuOpen = false;
            return;
        }
        if (root.powerMenuOpen) {
            root.powerMenuOpen = false;
            return;
        }
        if (root.sinkSelectorOpen) {
            root.sinkSelectorOpen = false;
            return;
        }
        if (root.wifiSelectorOpen) {
            root.wifiSelectorOpen = false;
            return;
        }
        if (root.current === "launcher" && root.searchQuery.length > 0) {
            root.searchQuery = "";
            return;
        }
        closeAll();
    }

    function setPointerInside(inside) {
        root.pointerInside = inside;
        if (inside) {
            hoverExitTimer.stop();
            if (root.current === "collapsed" && ThemeService.hoverPreview) {
                hoverEnterTimer.interval = Math.max(60, ThemeService.hoverDelayMs);
                hoverEnterTimer.restart();
            }
        } else {
            hoverEnterTimer.stop();
            if (root.current === "preview") {
                hoverExitTimer.restart();
            }
        }
    }

    function triggerNotificationMorph() {
        if (root.isInteractiveOpen) return;
        hoverEnterTimer.stop();
        hoverExitTimer.stop();
        osdHideTimer.stop();
        root.osdVisible = false;
        root.current = "notification";
    }

    function endNotificationMorph() {
        if (root.current === "notification") {
            root.current = (root.pointerInside && ThemeService.hoverPreview) ? "preview" : "collapsed";
        }
    }

    function triggerOsd(kind, value, muted, label) {
        root.osdKind = kind;
        root.osdValue = Math.max(0, Math.min(150, Math.round(value)));
        root.osdMuted = Boolean(muted);
        root.osdLabel = label || "";

        if (!root.isInteractiveOpen && root.current !== "notification") {
            hoverEnterTimer.stop();
            hoverExitTimer.stop();
            root.osdVisible = false;
            root.current = "osd";
        } else {
            root.osdVisible = true;
        }
        osdHideTimer.restart();
    }

    function cycleLauncherTab(forward) {
        const order = ["apps", "themes", "wallpapers"];
        const idx = order.indexOf(root.launcherTab);
        const nextIdx = forward ? (idx + 1) % order.length : (idx - 1 + order.length) % order.length;
        root.launcherTab = order[nextIdx];
    }

    Timer {
        id: hoverEnterTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (root.pointerInside && root.current === "collapsed" && ThemeService.hoverPreview) {
                root.current = "preview";
            }
        }
    }

    Timer {
        id: hoverExitTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!root.pointerInside && root.current === "preview") {
                root.current = "collapsed";
            }
        }
    }

    Timer {
        id: osdHideTimer
        interval: 1750
        repeat: false
        onTriggered: {
            root.osdVisible = false;
            if (root.current === "osd") {
                root.current = (root.pointerInside && ThemeService.hoverPreview) ? "preview" : "collapsed";
            }
        }
    }
}

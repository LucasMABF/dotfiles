pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../theme"
import "../state"

Singleton {
    id: root

    property ListModel historyModel: ListModel {}
    property ListModel toastModel: ListModel {}

    property var _rawMap: ({})
    property int unreadCount: 0

    // Active Dynamic Island Morphing Alert state
    property bool hasActiveAlert: false
    property int activeId: -1
    property string activeAppName: ""
    property string activeSummary: ""
    property string activeBody: ""
    property string activeAppIcon: ""
    property string activeImage: ""
    property int activeUrgency: 1
    property string activeTimestamp: ""
    property var activeActions: []
    property int activeTotalMs: 5000
    property int activeRemainingMs: 5000

    readonly property bool activePaused: ShellState.isNotifState && ShellState.pointerInside
    readonly property real activeProgress: activeTotalMs > 0
        ? Math.max(0.0, Math.min(1.0, activeRemainingMs / activeTotalMs))
        : 0.0

    function pushEntry(entry, rawNotif, rawTimeoutMs) {
        historyModel.insert(0, entry);
        while (historyModel.count > 50) {
            historyModel.remove(historyModel.count - 1);
        }

        if (ShellState.current !== "control") {
            root.unreadCount += 1;
        }

        if (!ThemeService.dnd && ShellState.current !== "control") {
            const timeoutMs = (rawTimeoutMs && rawTimeoutMs > 0)
                ? Math.min(12000, Math.max(2800, rawTimeoutMs))
                : (entry.urgency === 2 ? 8000 : 5000);

            let parsed = [];
            try { parsed = JSON.parse(entry.actionsJson || "[]"); } catch (e) { parsed = []; }

            root.activeId = entry.notifId;
            root.activeAppName = entry.appName;
            root.activeSummary = entry.summary;
            root.activeBody = entry.body;
            root.activeAppIcon = entry.appIcon;
            root.activeImage = entry.image;
            root.activeUrgency = entry.urgency;
            root.activeTimestamp = entry.timestamp;
            root.activeActions = parsed;
            root.activeTotalMs = timeoutMs;
            root.activeRemainingMs = timeoutMs;
            root.hasActiveAlert = true;

            ShellState.triggerNotificationMorph();
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: function(notif) {
            notif.tracked = true;
            const nid = Number(notif.id);
            root._rawMap[nid] = notif;

            const actionList = [];
            if (notif.actions) {
                for (let i = 0; i < notif.actions.length; i++) {
                    const a = notif.actions[i];
                    if (a) {
                        actionList.push({
                            identifier: String(a.identifier || i),
                            label: String(a.text || "Abrir")
                        });
                    }
                }
            }

            const nowStr = Qt.formatTime(new Date(), "HH:mm");
            const entry = {
                notifId: nid,
                appName: String(notif.appName || "Sistema"),
                summary: String(notif.summary || "Notificação"),
                body: String(notif.body || ""),
                appIcon: String(notif.appIcon || ""),
                image: String(notif.image || ""),
                urgency: Number(notif.urgency !== undefined ? notif.urgency : 1),
                timestamp: nowStr,
                actionsJson: JSON.stringify(actionList)
            };

            root.pushEntry(entry, notif, notif.expireTimeout);

            notif.closed.connect(function() {
                if (root.activeId === nid) {
                    root.hasActiveAlert = false;
                    ShellState.endNotificationMorph();
                }
                root.removeToastById(nid);
                delete root._rawMap[nid];
            });
        }
    }

    Connections {
        target: ShellState
        function onCurrentChanged() {
            if (ShellState.current === "control") {
                root.unreadCount = 0;
                root.hasActiveAlert = false;
            } else if (ShellState.isInteractiveOpen && root.hasActiveAlert) {
                // Keep unread badge visible in header without forcing morph when user opens another view
            }
        }
    }

    function expireActiveAlert() {
        const nid = root.activeId;
        root.hasActiveAlert = false;
        ShellState.endNotificationMorph();
        if (nid >= 0) {
            const raw = root._rawMap[nid];
            if (raw) {
                try { raw.expire(); } catch (e) {}
            }
        }
    }

    function dismissActiveAlert() {
        const nid = root.activeId;
        root.hasActiveAlert = false;
        ShellState.endNotificationMorph();
        if (nid >= 0) {
            const raw = root._rawMap[nid];
            if (raw) {
                try { raw.expire(); } catch (e) {}
            }
        }
    }

    function openActiveInCenter() {
        root.hasActiveAlert = false;
        root.unreadCount = 0;
        ShellState.openState("control", "");
    }

    function setToastHovered(nid, isHovered) {
        for (let i = 0; i < toastModel.count; i++) {
            if (toastModel.get(i).notifId === nid) {
                toastModel.setProperty(i, "hovered", Boolean(isHovered));
                break;
            }
        }
    }

    function removeToastById(nid) {
        for (let i = toastModel.count - 1; i >= 0; i--) {
            if (toastModel.get(i).notifId === nid) {
                toastModel.remove(i);
            }
        }
    }

    function dismissToast(nid) {
        if (root.activeId === nid) {
            dismissActiveAlert();
            return;
        }
        removeToastById(nid);
        const raw = root._rawMap[nid];
        if (raw) {
            try { raw.expire(); } catch (e) {}
        }
    }

    function dismissHistoryItem(nid) {
        if (root.activeId === nid) {
            root.hasActiveAlert = false;
            ShellState.endNotificationMorph();
        }
        removeToastById(nid);
        for (let i = historyModel.count - 1; i >= 0; i--) {
            if (historyModel.get(i).notifId === nid) {
                historyModel.remove(i);
            }
        }
        const raw = root._rawMap[nid];
        if (raw) {
            try { raw.dismiss(); } catch (e) {}
            delete root._rawMap[nid];
        }
    }

    function clearHistory() {
        root.hasActiveAlert = false;
        ShellState.endNotificationMorph();
        toastModel.clear();
        historyModel.clear();
        root.unreadCount = 0;
        for (const k in root._rawMap) {
            try { root._rawMap[k].dismiss(); } catch (e) {}
        }
        root._rawMap = ({});
    }

    function invokeAction(nid, identifier) {
        const raw = root._rawMap[nid];
        if (raw && raw.actions) {
            for (let i = 0; i < raw.actions.length; i++) {
                const a = raw.actions[i];
                if (a && String(a.identifier) === String(identifier)) {
                    try { a.invoke(); } catch (e) {}
                    break;
                }
            }
        }
        if (root.activeId === nid) {
            root.hasActiveAlert = false;
            ShellState.endNotificationMorph();
        }
        removeToastById(nid);
    }

    // Smooth 60ms countdown for Dynamic Island Notification Morph (pauses on hover)
    Timer {
        interval: 60
        repeat: true
        running: root.hasActiveAlert
        onTriggered: {
            if (root.activePaused) return;
            const nextRem = root.activeRemainingMs - 60;
            if (nextRem <= 0) {
                root.expireActiveAlert();
            } else {
                root.activeRemainingMs = nextRem;
            }
        }
    }
}

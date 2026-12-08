import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../services"
import "../state"

// Screen-time analyzer: daily total + comparison, hourly chart, 7-day summary,
// apps sorted by time and per-app detail (selecting an app re-focuses both charts on it).
// Keyboard: ←/→ day · Home today · ↑/↓ app · Esc-free deselect with Backspace · P pause
FocusScope {
    id: root

    readonly property bool active: visible
    readonly property real contentHeight: 424
    readonly property var sum: ActivityService.summary
    readonly property string today: sum && sum.today ? sum.today : isoDate(new Date())
    property string day: ""
    property string selectedApp: ""
    property bool confirmClear: false

    readonly property var apps: sum && sum.day === shownDay ? (sum.apps || []) : []
    readonly property string shownDay: day || today
    readonly property real total: sum && sum.day === shownDay ? sum.total : 0
    readonly property real prevTotal: sum && sum.day === shownDay ? sum.prevTotal : 0
    readonly property var hours: {
        if (!sum || sum.day !== shownDay) return new Array(24).fill(0);
        if (selectedApp && sum.appHours && sum.appHours[selectedApp]) return sum.appHours[selectedApp];
        return sum.hours || new Array(24).fill(0);
    }
    readonly property var week: {
        if (!sum || sum.day !== shownDay) return [];
        const w = sum.week || [];
        if (selectedApp && sum.appWeek && sum.appWeek[selectedApp])
            return w.map((d, i) => ({ day: d.day, seconds: sum.appWeek[selectedApp][i] }));
        return w;
    }
    readonly property var selectedEntry: {
        for (let i = 0; i < apps.length; i++) if (apps[i].app === selectedApp) return apps[i];
        return null;
    }

    function isoDate(d) {
        const p = n => (n < 10 ? "0" : "") + n;
        return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate());
    }
    function shiftDay(delta) {
        const p = shownDay.split("-");
        const d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]) + delta);
        const iso = isoDate(d);
        if (iso > today) return;
        day = iso === today ? "" : iso;
        selectedApp = "";
        ActivityService.query(day);
    }
    function fmt(sec) {
        const s = Math.round(Number(sec) || 0);
        if (s < 60) return s > 0 ? "<1m" : "0m";
        const m = Math.round(s / 60);
        if (m < 60) return m + "m";
        return Math.floor(m / 60) + "h " + (m % 60 < 10 ? "0" : "") + (m % 60) + "m";
    }
    function dayTitle(iso) {
        if (iso === today) return "Today";
        const p = iso.split("-");
        const d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
        const y = new Date(); y.setDate(y.getDate() - 1);
        if (iso === isoDate(y)) return "Yesterday";
        return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()] + ", " + d.getDate() + " "
            + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()];
    }

    // Desktop entry lookup for a friendly name + icon (falls back to the raw app id)
    function entryFor(appId) {
        try {
            if (DesktopEntries.heuristicLookup) return DesktopEntries.heuristicLookup(appId);
        } catch (e) {}
        return null;
    }
    function appName(appId) {
        const e = entryFor(appId);
        return e && e.name ? e.name : appId;
    }
    function appIcon(appId) {
        const e = entryFor(appId);
        return e && e.icon ? Quickshell.iconPath(e.icon, true) : "";
    }

    focus: active
    onActiveChanged: if (active) { confirmClear = false; ActivityService.query(day); }

    // keep "today" fresh while visible (and across midnight)
    Timer {
        interval: 60000
        repeat: true
        running: root.active
        onTriggered: ActivityService.query(root.day)
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Left) { shiftDay(-1); event.accepted = true; }
        else if (event.key === Qt.Key_Right) { shiftDay(1); event.accepted = true; }
        else if (event.key === Qt.Key_Home) { day = ""; selectedApp = ""; ActivityService.query(""); event.accepted = true; }
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            if (apps.length === 0) return;
            let i = apps.findIndex(a => a.app === selectedApp);
            i = event.key === Qt.Key_Down ? Math.min(apps.length - 1, i + 1) : Math.max(-1, i - 1);
            selectedApp = i < 0 ? "" : apps[i].app;
            appList.positionViewAtIndex(Math.max(0, i), ListView.Contain);
            event.accepted = true;
        }
        else if (event.key === Qt.Key_Backspace) { selectedApp = ""; event.accepted = true; }
        else if (event.key === Qt.Key_P) { ActivityService.setTracking(!ActivityService.trackingEnabled); event.accepted = true; }
    }

    component Card: Rectangle {
        radius: ThemeService.radiusMedium
        color: ThemeService.cardBg
        border.width: 1
        border.color: ThemeService.subtleBorder
    }

    component IconBtn: Rectangle {
        id: ib
        property string icon: ""
        property string tip: ""
        property bool highlighted: false
        property color tint: ThemeService.textSecondary
        signal activated()
        implicitWidth: 30
        implicitHeight: 30
        radius: 15
        color: highlighted ? ThemeService.accentMuted : (ibMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Text {
            anchors.centerIn: parent
            text: ib.icon
            font.family: ThemeService.iconFont
            font.pixelSize: 14
            color: ib.tint
        }
        MouseArea {
            id: ibMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.activated()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ── header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            IconBtn { icon: Icons.chevronLeft; tip: "Previous day"; onActivated: root.shiftDay(-1) }
            ColumnLayout {
                spacing: 0
                Layout.preferredWidth: 120
                Text {
                    text: root.dayTitle(root.shownDay)
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.textSecondary
                }
                Text {
                    text: root.fmt(root.total)
                    font.family: ThemeService.monoFont
                    font.pixelSize: 24
                    font.weight: Font.Bold
                    color: ThemeService.text
                }
            }
            IconBtn {
                icon: Icons.chevronRight; tip: "Next day"
                opacity: root.shownDay < root.today ? 1 : 0.35
                onActivated: root.shiftDay(1)
            }

            // comparison with the previous day
            Rectangle {
                visible: root.prevTotal > 0 || root.total > 0
                implicitHeight: 24
                implicitWidth: cmpTxt.implicitWidth + 16
                radius: 12
                readonly property real diff: root.prevTotal > 0 ? (root.total - root.prevTotal) / root.prevTotal : 0
                color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.14)
                Text {
                    id: cmpTxt
                    anchors.centerIn: parent
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.text
                    text: root.prevTotal <= 0 ? "no data the day before"
                        : ((parent.diff >= 0 ? "▲ " : "▼ ") + Math.abs(Math.round(parent.diff * 100)) + "% vs "
                           + root.fmt(root.prevTotal) + " the day before")
                }
            }

            Item { Layout.fillWidth: true }

            // tracking status / pause
            Rectangle {
                implicitHeight: 28
                implicitWidth: trkRow.implicitWidth + 18
                radius: 14
                color: trkMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder
                Accessible.role: Accessible.CheckBox
                Accessible.name: "Activity tracking"
                Accessible.checked: ActivityService.trackingEnabled
                RowLayout {
                    id: trkRow
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle {
                        width: 8; height: 8; radius: 4
                        color: !ActivityService.trackingEnabled ? ThemeService.textSecondary
                            : (ActivityService.active ? ThemeService.success : ThemeService.warning)
                    }
                    Text {
                        text: !ActivityService.trackingEnabled ? "Paused"
                            : (ActivityService.locked ? "Locked" : (ActivityService.idle ? "Idle" : "Tracking"))
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontTiny
                        color: ThemeService.text
                    }
                    Text {
                        text: ActivityService.trackingEnabled ? Icons.pause : Icons.play
                        font.family: ThemeService.iconFont
                        font.pixelSize: 11
                        color: ThemeService.textSecondary
                    }
                }
                MouseArea {
                    id: trkMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ActivityService.setTracking(!ActivityService.trackingEnabled)
                }
            }

            // clear history (two-step)
            Rectangle {
                implicitHeight: 28
                implicitWidth: root.confirmClear ? clrTxt.implicitWidth + 20 : 28
                radius: 14
                color: root.confirmClear ? Qt.rgba(ThemeService.error.r, ThemeService.error.g, ThemeService.error.b, 0.2)
                    : (clrMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                border.width: 1
                border.color: root.confirmClear ? ThemeService.error : ThemeService.subtleBorder
                Behavior on implicitWidth { NumberAnimation { duration: ThemeService.animFast } }
                Accessible.role: Accessible.Button
                Accessible.name: "Clear history"
                Text {
                    id: clrTxt
                    anchors.centerIn: parent
                    text: root.confirmClear ? "Delete all history?" : Icons.trash
                    font.family: root.confirmClear ? ThemeService.uiFont : ThemeService.iconFont
                    font.pixelSize: root.confirmClear ? ThemeService.fontTiny : 13
                    color: root.confirmClear ? ThemeService.error : ThemeService.textSecondary
                }
                MouseArea {
                    id: clrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.confirmClear) { ActivityService.clearHistory(); root.confirmClear = false; root.selectedApp = ""; }
                        else { root.confirmClear = true; clearTimeout.restart(); }
                    }
                }
                Timer { id: clearTimeout; interval: 4000; onTriggered: root.confirmClear = false }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            // ── charts ──
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 10

                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        RowLayout {
                            Text {
                                text: root.selectedApp ? "By hour · " + root.appName(root.selectedApp) : "By hour"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                readonly property real peak: Math.max.apply(null, root.hours)
                                visible: peak > 0
                                text: "peak " + root.fmt(peak) + " at " + root.hours.indexOf(peak) + "h"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }
                        Item {
                            id: hourChart
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            readonly property real maxV: Math.max(60, Math.max.apply(null, root.hours))
                            readonly property int nowHour: root.shownDay === root.today ? new Date().getHours() : -1
                            Row {
                                anchors.fill: parent
                                anchors.bottomMargin: 14
                                spacing: 2
                                Repeater {
                                    model: 24
                                    delegate: Item {
                                        required property int index
                                        width: (hourChart.width - 23 * 2) / 24
                                        height: parent.height
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            radius: Math.min(3, width / 2)
                                            height: Math.max(root.hours[index] > 0 ? 2 : 1, parent.height * root.hours[index] / hourChart.maxV)
                                            color: index === hourChart.nowHour ? ThemeService.accent
                                                : (root.hours[index] > 0 ? ThemeService.accentSecondary : ThemeService.surface)
                                            opacity: root.hours[index] > 0 ? 0.9 : 1
                                            Behavior on height { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                                        }
                                        MouseArea {
                                            id: hb
                                            anchors.fill: parent
                                            hoverEnabled: true
                                        }
                                        Rectangle {
                                            visible: hb.containsMouse && root.hours[index] > 0
                                            z: 5
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: parent.height * root.hours[index] / hourChart.maxV + 4
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: tipT.implicitWidth + 10
                                            height: 18
                                            radius: 6
                                            color: ThemeService.bg
                                            Text {
                                                id: tipT
                                                anchors.centerIn: parent
                                                text: index + "h · " + root.fmt(root.hours[index])
                                                font.family: ThemeService.uiFont
                                                font.pixelSize: 10
                                                color: ThemeService.text
                                            }
                                        }
                                    }
                                }
                            }
                            Repeater {
                                model: [0, 6, 12, 18, 23]
                                delegate: Text {
                                    required property int modelData
                                    x: (hourChart.width / 24) * modelData
                                    anchors.bottom: parent.bottom
                                    text: modelData + "h"
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: 9
                                    color: ThemeService.textSecondary
                                }
                            }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 128

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        RowLayout {
                            Text {
                                text: "Last 7 days"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                readonly property real sumW: root.week.reduce((a, d) => a + d.seconds, 0)
                                text: "total " + root.fmt(sumW) + " · avg " + root.fmt(sumW / 7)
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }
                        Row {
                            id: weekRow
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8
                            readonly property real maxV: Math.max(60, Math.max.apply(null, root.week.map(d => d.seconds).concat([0])))
                            Repeater {
                                model: root.week
                                delegate: Item {
                                    required property var modelData
                                    required property int index
                                    width: (weekRow.width - 6 * 8) / 7
                                    height: weekRow.height
                                    readonly property bool sel: modelData.day === root.shownDay
                                    Rectangle {
                                        anchors.bottom: wl.top
                                        anchors.bottomMargin: 3
                                        width: parent.width
                                        radius: 4
                                        height: Math.max(2, (parent.height - 30) * modelData.seconds / weekRow.maxV)
                                        color: parent.sel ? ThemeService.accent : (wdMa.containsMouse ? ThemeService.accentSecondary : ThemeService.surfaceHover)
                                        Behavior on height { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                                    }
                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 12
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        id: wl
                                        text: root.fmt(modelData.seconds)
                                        font.family: ThemeService.monoFont
                                        font.pixelSize: 9
                                        color: parent.sel ? ThemeService.text : ThemeService.textSecondary
                                    }
                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: {
                                            const p = modelData.day.split("-");
                                            return ["S", "M", "T", "W", "T", "F", "S"][new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])).getDay()];
                                        }
                                        font.family: ThemeService.uiFont
                                        font.pixelSize: 9
                                        font.weight: parent.sel ? Font.Bold : Font.Normal
                                        color: ThemeService.textSecondary
                                    }
                                    MouseArea {
                                        id: wdMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.day = modelData.day === root.today ? "" : modelData.day;
                                            ActivityService.query(root.day);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── apps ──
            Card {
                Layout.preferredWidth: 262
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    // detail of the selected app
                    RowLayout {
                        Layout.fillWidth: true
                        visible: !!root.selectedEntry
                        spacing: 8
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.selectedEntry
                                ? root.appName(root.selectedApp) + " · " + root.fmt(root.selectedEntry.seconds)
                                  + " · " + (root.total > 0 ? Math.round(100 * root.selectedEntry.seconds / root.total) : 0) + "% of the day"
                                : ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }
                        Text {
                            text: Icons.close
                            font.family: ThemeService.iconFont
                            font.pixelSize: 12
                            color: ThemeService.textSecondary
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedApp = "" }
                        }
                    }

                    Text {
                        visible: root.apps.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 20
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: ActivityService.error ? ActivityService.error
                            : (ActivityService.loading && !root.sum ? "Loading…"
                            : (ActivityService.trackingEnabled ? "No activity recorded for this day yet"
                                                              : "Tracking is paused"))
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ActivityService.error ? ThemeService.error : ThemeService.textSecondary
                    }

                    ListView {
                        id: appList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.apps
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool sel: root.selectedApp === modelData.app
                            width: appList.width
                            height: 36
                            radius: ThemeService.radiusSmall
                            color: sel ? ThemeService.accentMuted : (rowMa.containsMouse ? ThemeService.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 8
                                spacing: 8
                                Item {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    IconImage {
                                        id: ico
                                        anchors.fill: parent
                                        source: root.appIcon(modelData.app)
                                        visible: source.toString().length > 0 && status === Image.Ready
                                        asynchronous: true
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !ico.visible
                                        text: Icons.apps
                                        font.family: ThemeService.iconFont
                                        font.pixelSize: 14
                                        color: ThemeService.textSecondary
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: root.appName(modelData.app)
                                            font.family: ThemeService.uiFont
                                            font.pixelSize: ThemeService.fontTiny
                                            font.weight: sel ? Font.DemiBold : Font.Normal
                                            color: ThemeService.text
                                        }
                                        Text {
                                            text: root.fmt(modelData.seconds)
                                            font.family: ThemeService.monoFont
                                            font.pixelSize: ThemeService.fontTiny
                                            color: ThemeService.textSecondary
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 3
                                        radius: 1.5
                                        color: ThemeService.surface
                                        Rectangle {
                                            width: parent.width * (root.apps.length ? modelData.seconds / root.apps[0].seconds : 0)
                                            height: parent.height
                                            radius: 1.5
                                            color: sel ? ThemeService.accent : ThemeService.accentSecondary
                                        }
                                    }
                                }
                            }
                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedApp = parent.sel ? "" : modelData.app
                            }
                        }
                    }
                }
            }
        }
    }
}

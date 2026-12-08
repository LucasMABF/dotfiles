import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../services"
import "../state"

// Home: clock + date, navigable month calendar, current weather and forecasts.
// Layout idea inspired by ilyamiro's "Hyprland as fluid as it gets" home card (no code copied).
// Keyboard: PgUp/PgDn (or ,/.) change month, T = today, R = refresh weather.
FocusScope {
    id: root

    readonly property bool active: visible
    // natural height the island uses to size itself
    readonly property real contentHeight: 404

    focus: active

    onActiveChanged: if (active) {
        WeatherService.ensureFresh();
        calendar.goToday();
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_PageUp || event.key === Qt.Key_Comma) {
            calendar.prevMonth(); event.accepted = true;
        } else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_Period) {
            calendar.nextMonth(); event.accepted = true;
        } else if (event.key === Qt.Key_T) {
            calendar.goToday(); event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            WeatherService.refresh(true); event.accepted = true;
        }
    }

    SystemClock {
        id: clock
        enabled: root.active
        precision: SystemClock.Minutes
    }

    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"]
    readonly property var shortDays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    function dayLabel(isoDate, index) {
        if (index === 0) return "Today";
        const p = String(isoDate).split("-");
        const d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
        return shortDays[d.getDay()];
    }

    component Card: Rectangle {
        radius: ThemeService.radiusMedium
        color: ThemeService.cardBg
        border.width: 1
        border.color: ThemeService.subtleBorder
    }

    component Stat: RowLayout {
        property string icon: ""
        property string label: ""
        property string value: ""
        spacing: 6
        Text {
            text: parent.icon
            font.family: ThemeService.iconFont
            font.pixelSize: 13
            color: ThemeService.accentSecondary
        }
        Text {
            text: parent.label
            font.family: ThemeService.uiFont
            font.pixelSize: ThemeService.fontTiny
            color: ThemeService.textSecondary
        }
        Item { Layout.fillWidth: true }
        Text {
            text: parent.value
            font.family: ThemeService.monoFont
            font.pixelSize: ThemeService.fontSmall
            color: ThemeService.text
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // ── Left: clock + calendar ──
        ColumnLayout {
            Layout.fillWidth: false
            Layout.preferredWidth: 292
            Layout.minimumWidth: 292
            Layout.maximumWidth: 292
            Layout.fillHeight: true
            spacing: 10

            Card {
                Layout.fillWidth: true
                Layout.preferredHeight: 84

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 2
                    Text {
                        text: Qt.formatTime(clock.date, "HH:mm")
                        font.family: ThemeService.monoFont
                        font.pixelSize: 34
                        font.weight: Font.Bold
                        color: ThemeService.text
                    }
                    Text {
                        text: root.dayNames[clock.date.getDay()] + ", " + clock.date.getDate() + " "
                            + root.monthNames[clock.date.getMonth()] + " " + clock.date.getFullYear()
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ThemeService.textSecondary
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                CalendarView {
                    id: calendar
                    anchors.fill: parent
                    anchors.margins: 12
                }
            }
        }

        // ── Right: weather ──
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 1   // take only the space left by the calendar column
            Layout.fillHeight: true

            // Non-data states: no location / first load / error without cache
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 10
                visible: !WeatherService.hasData

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: !WeatherService.hasLocation ? Icons.mapMarker
                        : (WeatherService.status === "error" ? Icons.weather(3, true) : Icons.refresh)
                    font.family: ThemeService.iconFont
                    font.pixelSize: 30
                    color: WeatherService.status === "error" ? ThemeService.warning : ThemeService.textSecondary
                    RotationAnimator on rotation {
                        running: root.active && WeatherService.loading && WeatherService.hasLocation && !ThemeService.reducedMotion
                        from: 0; to: 360; duration: 1100; loops: Animation.Infinite
                    }
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontBase
                    color: ThemeService.text
                    text: !WeatherService.hasLocation ? "No location set"
                        : (WeatherService.loading || WeatherService.status === "idle") ? "Loading weather…"
                        : "Weather unavailable"
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.family: WeatherService.hasLocation ? ThemeService.uiFont : ThemeService.monoFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.textSecondary
                    text: !WeatherService.hasLocation
                        ? "dynamite-ctl settings set weatherLocation \"City, CC\""
                        : (WeatherService.status === "error" ? WeatherService.error : "")
                    visible: text.length > 0
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    visible: WeatherService.hasLocation && WeatherService.status === "error" && !WeatherService.loading
                    implicitWidth: retryLbl.implicitWidth + 24
                    implicitHeight: 28
                    radius: 14
                    color: retryMa.containsMouse ? ThemeService.surfaceHover : ThemeService.surface
                    activeFocusOnTab: true
                    Keys.onReturnPressed: WeatherService.refresh(true)
                    border.width: activeFocus ? 1 : 0
                    border.color: ThemeService.accent
                    Text {
                        id: retryLbl
                        anchors.centerIn: parent
                        text: "Retry"
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ThemeService.text
                    }
                    MouseArea {
                        id: retryMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WeatherService.refresh(true)
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                visible: WeatherService.hasData

                // Current conditions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Text {
                        text: WeatherService.current ? Icons.weather(WeatherService.current.code, WeatherService.current.isDay === 1) : ""
                        font.family: ThemeService.iconFont
                        font.pixelSize: 40
                        color: ThemeService.accent
                    }
                    ColumnLayout {
                        spacing: 0
                        Text {
                            text: WeatherService.current ? WeatherService.fmtTemp(WeatherService.current.temperature) : "—"
                            font.family: ThemeService.monoFont
                            font.pixelSize: 30
                            font.weight: Font.Bold
                            color: ThemeService.text
                        }
                        Text {
                            text: WeatherService.current ? WeatherService.label(WeatherService.current.code) : ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                    }
                    Item { Layout.fillWidth: true }
                    ColumnLayout {
                        spacing: 2
                        Text {
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: 150
                            elide: Text.ElideRight
                            text: WeatherService.placeName
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }
                        RowLayout {
                            Layout.alignment: Qt.AlignRight
                            spacing: 4
                            Rectangle {
                                visible: WeatherService.isStale
                                implicitWidth: staleLbl.implicitWidth + 10
                                implicitHeight: 16
                                radius: 8
                                color: Qt.rgba(ThemeService.warning.r, ThemeService.warning.g, ThemeService.warning.b, 0.18)
                                Text {
                                    id: staleLbl
                                    anchors.centerIn: parent
                                    text: "outdated"
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: 9
                                    color: ThemeService.warning
                                }
                            }
                            Text {
                                text: WeatherService.loading ? "updating…" : WeatherService.ageText()
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                            Text {
                                text: Icons.refresh
                                font.family: ThemeService.iconFont
                                font.pixelSize: 12
                                color: refreshMa.containsMouse ? ThemeService.accent : ThemeService.textSecondary
                                MouseArea {
                                    id: refreshMa
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: WeatherService.refresh(true)
                                }
                            }
                        }
                    }
                }

                // Breakdown
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 18
                    rowSpacing: 4
                    Stat {
                        Layout.fillWidth: true
                        icon: Icons.thermometer; label: "Feels like"
                        value: WeatherService.current ? WeatherService.fmtTemp(WeatherService.current.feelsLike) : "—"
                    }
                    Stat {
                        Layout.fillWidth: true
                        icon: Icons.humidity; label: "Humidity"
                        value: WeatherService.current ? WeatherService.fmtNum(WeatherService.current.humidity, "%") : "—"
                    }
                    Stat {
                        Layout.fillWidth: true
                        icon: Icons.wind; label: "Wind"
                        value: WeatherService.current
                            ? (WeatherService.fmtNum(WeatherService.current.windSpeed, " " + WeatherService.windUnit)
                               + " " + WeatherService.compass(WeatherService.current.windDirection)).trim()
                            : "—"
                    }
                    Stat {
                        Layout.fillWidth: true
                        icon: Icons.umbrella; label: "Rain chance"
                        value: WeatherService.current ? WeatherService.fmtNum(WeatherService.current.precipChance, "%") : "—"
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: ThemeService.subtleBorder }

                // Hourly (next 24 h)
                ListView {
                    id: hourlyList
                    Layout.fillWidth: true
                    Layout.preferredHeight: 66
                    orientation: ListView.Horizontal
                    spacing: 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: WeatherService.hourly
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: 44
                        height: 66
                        radius: ThemeService.radiusSmall
                        color: index === 0 ? ThemeService.accentMuted : "transparent"
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: index === 0 ? "Now" : String(modelData.time).substr(11, 2) + "h"
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                color: ThemeService.textSecondary
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: Icons.weather(modelData.code, modelData.isDay === 1)
                                font.family: ThemeService.iconFont
                                font.pixelSize: 15
                                color: ThemeService.text
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: WeatherService.fmtTemp(modelData.temperature)
                                font.family: ThemeService.monoFont
                                font.pixelSize: 11
                                color: ThemeService.text
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                visible: modelData.precipChance !== null && modelData.precipChance !== undefined && modelData.precipChance >= 20
                                text: WeatherService.fmtNum(modelData.precipChance, "%")
                                font.family: ThemeService.monoFont
                                font.pixelSize: 9
                                color: ThemeService.accentSecondary
                            }
                        }
                    }
                    WheelHandler {
                        // vertical wheel scrolls the horizontal strip
                        onWheel: function(ev) {
                            hourlyList.contentX = Math.max(0, Math.min(hourlyList.contentWidth - hourlyList.width,
                                hourlyList.contentX - ev.angleDelta.y));
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: ThemeService.subtleBorder }

                // Daily (7 days) with a min..max range bar
                ColumnLayout {
                    id: dailyCol
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 1

                    readonly property var range: {
                        let lo = Infinity, hi = -Infinity;
                        for (const d of WeatherService.daily) {
                            if (d.min !== null && d.min < lo) lo = d.min;
                            if (d.max !== null && d.max > hi) hi = d.max;
                        }
                        return isFinite(lo) && isFinite(hi) && hi > lo ? [lo, hi] : [0, 1];
                    }

                    Repeater {
                        model: WeatherService.daily
                        delegate: RowLayout {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.preferredHeight: 19
                            spacing: 8
                            Text {
                                Layout.preferredWidth: 40
                                text: root.dayLabel(modelData.date, index)
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                font.weight: index === 0 ? Font.DemiBold : Font.Normal
                                color: ThemeService.text
                            }
                            Text {
                                Layout.preferredWidth: 18
                                text: Icons.weather(modelData.code, true)
                                font.family: ThemeService.iconFont
                                font.pixelSize: 13
                                color: ThemeService.text
                            }
                            Text {
                                Layout.preferredWidth: 30
                                text: (modelData.precipChance !== null && modelData.precipChance !== undefined && modelData.precipChance >= 20)
                                    ? WeatherService.fmtNum(modelData.precipChance, "%") : ""
                                font.family: ThemeService.monoFont
                                font.pixelSize: 10
                                color: ThemeService.accentSecondary
                            }
                            Text {
                                Layout.preferredWidth: 30
                                horizontalAlignment: Text.AlignRight
                                text: WeatherService.fmtTemp(modelData.min)
                                font.family: ThemeService.monoFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 4
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: ThemeService.surface
                                }
                                Rectangle {
                                    readonly property real lo: dailyCol.range[0]
                                    readonly property real span: dailyCol.range[1] - dailyCol.range[0]
                                    visible: modelData.min !== null && modelData.max !== null
                                    x: parent.width * ((modelData.min - lo) / span)
                                    width: Math.max(4, parent.width * ((modelData.max - modelData.min) / span))
                                    height: parent.height
                                    radius: 2
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: ThemeService.accentSecondary }
                                        GradientStop { position: 1; color: ThemeService.accent }
                                    }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 30
                                text: WeatherService.fmtTemp(modelData.max)
                                font.family: ThemeService.monoFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.text
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}

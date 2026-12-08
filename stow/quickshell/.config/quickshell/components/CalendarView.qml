import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var weekDays: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    readonly property var dayCells: {
        const now = new Date();
        const firstDay = new Date(viewYear, viewMonth, 1);
        // Convert JS Sunday=0..Saturday=6 into Monday=0..Sunday=6
        const startOffset = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();

        const cells = [];
        for (let i = 0; i < 42; i++) {
            const dayNum = i - startOffset + 1;
            let num = dayNum;
            let inCurrent = true;
            if (dayNum <= 0) {
                num = daysInPrev + dayNum;
                inCurrent = false;
            } else if (dayNum > daysInMonth) {
                num = dayNum - daysInMonth;
                inCurrent = false;
            }
            const isToday = inCurrent
                && viewYear === now.getFullYear()
                && viewMonth === now.getMonth()
                && num === now.getDate();
            cells.push({ day: num, current: inCurrent, today: isToday });
        }
        return cells;
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    function goToday() {
        const now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Month Header & Navigation
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.monthNames[root.viewMonth] + " " + root.viewYear
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontMedium
                font.weight: Font.Bold
                color: ThemeService.text
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { label: "‹", act: "prev" },
                    { label: "Today", act: "today" },
                    { label: "›", act: "next" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: modelData.act === "today" ? 48 : 28
                    radius: ThemeService.radiusSmall
                    color: calBtn.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                    border.width: 1
                    border.color: ThemeService.subtleBorder

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ThemeService.text
                    }

                    MouseArea {
                        id: calBtn
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.act === "prev") root.prevMonth();
                            else if (modelData.act === "next") root.nextMonth();
                            else root.goToday();
                        }
                    }
                }
            }
        }

        // Weekday labels
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            columnSpacing: 4
            rowSpacing: 4

            Repeater {
                model: root.weekDays
                delegate: Text {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    font.weight: Font.DemiBold
                    color: ThemeService.textSecondary
                }
            }

            Repeater {
                model: root.dayCells
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: ThemeService.radiusSmall
                    color: modelData.today ? ThemeService.accent : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: String(modelData.day)
                        font.family: ThemeService.monoFont
                        font.pixelSize: ThemeService.fontSmall
                        font.weight: modelData.today ? Font.Bold : Font.Normal
                        color: modelData.today
                            ? ThemeService.accentText
                            : (modelData.current ? ThemeService.text : Qt.rgba(ThemeService.textSecondary.r, ThemeService.textSecondary.g, ThemeService.textSecondary.b, 0.42))
                    }
                }
            }
        }
    }
}

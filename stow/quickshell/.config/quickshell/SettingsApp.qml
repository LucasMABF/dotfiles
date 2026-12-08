import QtQuick
import QtQuick.Layouts
import Quickshell
import "./theme"
import "./components"

ShellRoot {
    FloatingWindow {
        id: win
        title: "Dynamite Settings"
        implicitWidth: 460
        implicitHeight: 620
        color: ThemeService.bg
        visible: true

        onClosed: Qt.quit()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "System Settings"
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTitle
                    font.weight: Font.Bold
                    color: ThemeService.text
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: closeBtn.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 14
                        color: ThemeService.textSecondary
                    }
                    MouseArea {
                        id: closeBtn
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Qt.quit()
                    }
                }
            }

            SettingsView {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}

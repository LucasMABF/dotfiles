import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

Item {
    id: root
    implicitWidth: 248
    implicitHeight: 44
    visible: opacity > 0.01
    opacity: ShellState.osdVisible ? 1.0 : 0.0

    Behavior on opacity {
        NumberAnimation { duration: ThemeService.animFast }
    }

    ClippingRectangle {
        anchors.fill: parent
        antialiasing: true
        contentInsideBorder: true
        border.pixelAligned: true
        radius: height / 2.0
        color: ThemeService.islandBg
        border.width: 1
        border.color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.55)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 15
            anchors.rightMargin: 15
            spacing: 10

            Text {
                text: ShellState.osdKind === "brightness"
                    ? BrightnessService.iconGlyph
                    : AudioService.iconGlyph
                font.family: ThemeService.iconFont
                font.pixelSize: 17
                color: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                    ? ThemeService.error
                    : ThemeService.accent
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: ThemeService.surfaceHover

                Rectangle {
                    width: Math.max(0, Math.min(1, ShellState.osdValue / 100.0)) * parent.width
                    height: parent.height
                    radius: 3
                    color: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                        ? ThemeService.textSecondary
                        : ThemeService.accent

                    Behavior on width {
                        NumberAnimation { duration: ThemeService.animFast }
                    }
                }
            }

            Text {
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
                text: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                    ? "Mudo"
                    : (ShellState.osdValue + "%")
                font.family: ThemeService.monoFont
                font.pixelSize: ThemeService.fontSmall
                font.weight: Font.Medium
                color: ThemeService.text
            }
        }
    }
}

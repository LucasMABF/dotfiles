import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../theme"
import "../services"

Column {
    id: root
    width: 332
    spacing: 8

    Repeater {
        model: NotificationService.toastModel
        delegate: ClippingRectangle {
            id: toastCard
            required property int notifId
            required property string appName
            required property string summary
            required property string body
            required property string timestamp
            required property string actionsJson
            required property int totalMs
            required property int remainingMs
            required property bool hovered

            readonly property var parsedActions: {
                try { return JSON.parse(actionsJson || "[]"); } catch (e) { return []; }
            }

            width: root.width
            height: contentCol.implicitHeight + 22
            antialiasing: true
            contentInsideBorder: false
            border.pixelAligned: true
            radius: ThemeService.radiusLarge
            color: ThemeService.islandBg
            border.width: 1
            border.color: hovered ? ThemeService.accent : ThemeService.subtleBorder

            MouseArea {
                id: toastHover
                anchors.fill: parent
                hoverEnabled: true
                onEntered: NotificationService.setToastHovered(toastCard.notifId, true)
                onExited: NotificationService.setToastHovered(toastCard.notifId, false)
            }

            ColumnLayout {
                id: contentCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "󰂚"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 13
                        color: ThemeService.accent
                    }

                    Text {
                        text: toastCard.appName
                        font.family: ThemeService.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: ThemeService.accent
                    }

                    Text {
                        visible: toastCard.hovered
                        text: "· pausado"
                        font.family: ThemeService.uiFont
                        font.pixelSize: 10
                        color: ThemeService.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "󰅖"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 13
                        color: ThemeService.textSecondary

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.dismissToast(toastCard.notifId)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: toastCard.summary
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontBase
                    font.weight: Font.DemiBold
                    color: ThemeService.text
                }

                Text {
                    visible: toastCard.body.length > 0
                    Layout.fillWidth: true
                    maximumLineCount: 3
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    text: toastCard.body
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.textSecondary
                }

                RowLayout {
                    visible: toastCard.parsedActions.length > 0
                    spacing: 6

                    Repeater {
                        model: toastCard.parsedActions
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: btnLbl.implicitWidth + 14
                            radius: 12
                            color: actHover.containsMouse ? ThemeService.accent : ThemeService.surfaceHover

                            Text {
                                id: btnLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: actHover.containsMouse ? ThemeService.accentText : ThemeService.text
                            }

                            MouseArea {
                                id: actHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.invokeAction(toastCard.notifId, modelData.identifier)
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                height: 3
                width: toastCard.totalMs > 0
                    ? Math.max(0, Math.min(1, toastCard.remainingMs / toastCard.totalMs)) * parent.width
                    : 0
                color: toastCard.hovered ? ThemeService.warning : ThemeService.accent
            }
        }
    }
}

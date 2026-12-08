import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../state"
import "../services"

Item {
    id: root

    readonly property var monitorChoices: {
        const list = [
            { id: "auto", label: "Auto" },
            { id: "all",  label: "All" }
        ];
        const screens = Quickshell.screens || [];
        for (let i = 0; i < screens.length; i++) {
            const s = screens[i];
            if (s && s.name) {
                list.push({ id: s.name, label: s.name });
            }
        }
        return list;
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: settingsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: 10

            // 3. Animations & Spring Bounce Slider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: animCol.implicitHeight + 20
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    id: animCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Spring Bounce"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: Math.round(ThemeService.bounce * 100) + "%"
                            font.family: ThemeService.monoFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.accent
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        opacity: ThemeService.reducedMotion ? 0.4 : 1.0

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 8
                            radius: 4
                            color: ThemeService.surfaceHover

                            Rectangle {
                                width: ThemeService.bounce * parent.width
                                height: parent.height
                                radius: 4
                                color: ThemeService.accent
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !ThemeService.reducedMotion
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            function setB(mx) {
                                const r = Math.round(Math.max(0, Math.min(1, mx / width)) * 20) / 20.0;
                                ThemeService.bounce = r;
                            }
                            onPressed: function(ev) { setB(ev.x); }
                            onPositionChanged: function(ev) { if (pressed) setB(ev.x); }
                            onReleased: ThemeService.updateSetting("bounce", ThemeService.bounce)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Reduce animations"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 20
                            radius: 10
                            color: ThemeService.reducedMotion ? ThemeService.accent : ThemeService.surfaceHover

                            Rectangle {
                                x: ThemeService.reducedMotion ? 20 : 2
                                y: 2
                                width: 16
                                height: 16
                                radius: 8
                                color: ThemeService.reducedMotion ? ThemeService.accentText : ThemeService.text

                                Behavior on x { NumberAnimation { duration: ThemeService.animFast } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ThemeService.updateSetting("reducedMotion", !ThemeService.reducedMotion)
                            }
                        }
                    }
                }
            }

            // 3b. Pac-Man Workspaces Preferences
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: pacCol.implicitHeight + 20
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    id: pacCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        text: "Pac-Man (Workspaces)"
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        font.weight: Font.DemiBold
                        color: ThemeService.text
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Arcade capsule background"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 20
                            radius: 10
                            color: ThemeService.pacmanBgEnabled ? ThemeService.accent : ThemeService.surfaceHover
                            Rectangle {
                                x: ThemeService.pacmanBgEnabled ? 20 : 2
                                y: 2
                                width: 16
                                height: 16
                                radius: 8
                                color: ThemeService.pacmanBgEnabled ? ThemeService.accentText : ThemeService.text
                                Behavior on x { NumberAnimation { duration: ThemeService.animFast } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ThemeService.updateSetting("pacmanBgEnabled", !ThemeService.pacmanBgEnabled)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Sound on workspace switch"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 20
                            radius: 10
                            color: ThemeService.pacmanSoundEnabled ? ThemeService.accent : ThemeService.surfaceHover
                            Rectangle {
                                x: ThemeService.pacmanSoundEnabled ? 20 : 2
                                y: 2
                                width: 16
                                height: 16
                                radius: 8
                                color: ThemeService.pacmanSoundEnabled ? ThemeService.accentText : ThemeService.text
                                Behavior on x { NumberAnimation { duration: ThemeService.animFast } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ThemeService.updateSetting("pacmanSoundEnabled", !ThemeService.pacmanSoundEnabled)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Sound volume"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: Math.round(ThemeService.pacmanSoundVolume * 100) + "%"
                            font.family: ThemeService.monoFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.accent
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 8
                            radius: 4
                            color: ThemeService.surfaceHover
                            Rectangle {
                                width: ThemeService.pacmanSoundVolume * parent.width
                                height: parent.height
                                radius: 4
                                color: ThemeService.pacmanSoundEnabled ? ThemeService.accent : ThemeService.textSecondary
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: ThemeService.pacmanSoundEnabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            function setVol(mx) {
                                const r = Math.round(Math.max(0, Math.min(1, mx / width)) * 20) / 20.0;
                                ThemeService.pacmanSoundVolume = r;
                            }
                            onPressed: function(ev) { setVol(ev.x); }
                            onPositionChanged: function(ev) { if (pressed) setVol(ev.x); }
                            onReleased: ThemeService.updateSetting("pacmanSoundVolume", ThemeService.pacmanSoundVolume)
                        }
                    }
                }
            }

            // 4. Primary Monitor & Behavior Preferences
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: behCol.implicitHeight + 20
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    id: behCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        text: "Primary Monitor"
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        font.weight: Font.DemiBold
                        color: ThemeService.text
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: root.monitorChoices
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: ThemeService.primaryMonitor === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 14
                                color: active ? ThemeService.accentMuted : ThemeService.surface
                                border.width: 1
                                border.color: active ? ThemeService.accent : ThemeService.subtleBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: ThemeService.monoFont
                                    font.pixelSize: ThemeService.fontTiny
                                    color: active ? ThemeService.accent : ThemeService.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ThemeService.updateSetting("primaryMonitor", modelData.id)
                                }
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { key: "hoverPreview",     label: "Expandir prévia ao passar o mouse", val: ThemeService.hoverPreview },
                            { key: "hideOnFullscreen", label: "Ocultar em aplicativos tela cheia", val: ThemeService.hideOnFullscreen },
                            { key: "reserveSpace",     label: "Reservar faixa superior na tela",   val: ThemeService.reserveSpace }
                        ]
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                color: ThemeService.textSecondary
                            }

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 20
                                radius: 10
                                color: modelData.val ? ThemeService.accent : ThemeService.surfaceHover

                                Rectangle {
                                    x: modelData.val ? 20 : 2
                                    y: 2
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: modelData.val ? ThemeService.accentText : ThemeService.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ThemeService.updateSetting(modelData.key, !modelData.val)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

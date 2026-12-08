import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "../theme"
import "../state"
import "../services"

Item {
    id: root

    // Natural height of the content, so the island can size itself to fit (no empty space)
    readonly property real contentHeight: mainCol.implicitHeight

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            width: parent.width
            spacing: 10

            // 1. 2x2 Quick Toggle Grid (Wi-Fi, Bluetooth, DND, Night Light)
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 8

                // Wi-Fi Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: ThemeService.radiusMedium
                    color: NetworkBluetoothService.wifiEnabled ? ThemeService.accentMuted : ThemeService.cardBg
                    border.width: 1
                    border.color: NetworkBluetoothService.wifiEnabled ? ThemeService.accent : ThemeService.subtleBorder

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NetworkBluetoothService.toggleWifi()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Canvas {
                            id: ccWifiCanvas
                            width: 20
                            height: 16
                            antialiasing: true
                            readonly property bool enabledOn: NetworkBluetoothService.wifiEnabled
                            readonly property color fg: enabledOn ? ThemeService.accent : ThemeService.textSecondary
                            onEnabledOnChanged: requestPaint()
                            onFgChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.strokeStyle = fg;
                                ctx.fillStyle = fg;
                                ctx.lineWidth = 1.9;
                                ctx.lineCap = "round";
                                const cx = width / 2;
                                const cy = height - 2.5;
                                ctx.beginPath();
                                ctx.arc(cx, cy, 1.7, 0, Math.PI * 2);
                                ctx.fill();
                                const radii = [5.0, 8.8, 12.6];
                                for (let i = 0; i < radii.length; i++) {
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, radii[i], -Math.PI * 0.78, -Math.PI * 0.22);
                                    ctx.stroke();
                                }
                                if (!enabledOn) {
                                    ctx.beginPath();
                                    ctx.moveTo(3, 2);
                                    ctx.lineTo(17, 14);
                                    ctx.stroke();
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkBluetoothService.toggleWifi()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: "Wi-Fi"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: !NetworkBluetoothService.wifiAvailable ? "Unavailable"
                                    : (!NetworkBluetoothService.wifiEnabled ? "Disabled"
                                    : (NetworkBluetoothService.wifiConnected ? NetworkBluetoothService.wifiSsid : "Disconnected"))
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }

                        Rectangle {
                            visible: NetworkBluetoothService.wifiEnabled
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
                            color: wifiExpMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface

                            Text {
                                anchors.centerIn: parent
                                text: ShellState.wifiSelectorOpen ? "󰅃" : "󰅀"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 14
                                color: ThemeService.text
                            }

                            MouseArea {
                                id: wifiExpMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ShellState.wifiSelectorOpen = !ShellState.wifiSelectorOpen;
                                    if (ShellState.wifiSelectorOpen && NetworkBluetoothService.wifiNetworks.length === 0) {
                                        NetworkBluetoothService.scanWifi();
                                    }
                                }
                            }
                        }
                    }
                }

                // Bluetooth Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: ThemeService.radiusMedium
                    opacity: NetworkBluetoothService.btAvailable ? 1.0 : 0.65
                    color: (NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled) ? ThemeService.accentMuted : ThemeService.cardBg
                    border.width: 1
                    border.color: (NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled) ? ThemeService.accent : ThemeService.subtleBorder

                    MouseArea {
                        anchors.fill: parent
                        enabled: NetworkBluetoothService.btAvailable
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NetworkBluetoothService.toggleBluetooth()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Text {
                            text: NetworkBluetoothService.btEnabled ? "󰂯" : "󰂲"
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: (NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled) ? ThemeService.accent : ThemeService.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: "Bluetooth"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: !NetworkBluetoothService.btAvailable
                                    ? (NetworkBluetoothService.btReason || "Unavailable")
                                    : (NetworkBluetoothService.btEnabled
                                        ? (NetworkBluetoothService.btConnectedName || "Enabled")
                                        : "Disabled")
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }

                        Rectangle {
                            visible: NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
                            color: btExpMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface

                            Text {
                                anchors.centerIn: parent
                                text: ShellState.btSelectorOpen ? "󰅃" : "󰅀"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 14
                                color: ThemeService.text
                            }

                            MouseArea {
                                id: btExpMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ShellState.btSelectorOpen = !ShellState.btSelectorOpen;
                                    if (ShellState.btSelectorOpen && NetworkBluetoothService.btDevices.length === 0) {
                                        NetworkBluetoothService.scanBluetooth();
                                    }
                                }
                            }
                        }
                    }
                }

                // Do Not Disturb Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: ThemeService.radiusMedium
                    color: ThemeService.dnd ? ThemeService.accentMuted : ThemeService.cardBg
                    border.width: 1
                    border.color: ThemeService.dnd ? ThemeService.accent : ThemeService.subtleBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Text {
                            text: ThemeService.dnd ? "󰂛" : "󰂚"
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: ThemeService.dnd ? ThemeService.accent : ThemeService.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: "Do Not Disturb"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Text {
                                text: ThemeService.dnd ? "Silenciado" : "Alertas ativos"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ThemeService.updateSetting("dnd", !ThemeService.dnd)
                    }
                }

                // Night Light Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: ThemeService.radiusMedium
                    opacity: NetworkBluetoothService.nightLightAvailable ? 1.0 : 0.65
                    color: (NetworkBluetoothService.nightLightAvailable && NetworkBluetoothService.nightLightEnabled) ? ThemeService.accentMuted : ThemeService.cardBg
                    border.width: 1
                    border.color: (NetworkBluetoothService.nightLightAvailable && NetworkBluetoothService.nightLightEnabled) ? ThemeService.accent : ThemeService.subtleBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Text {
                            text: "󰖔"
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: (NetworkBluetoothService.nightLightAvailable && NetworkBluetoothService.nightLightEnabled) ? ThemeService.accent : ThemeService.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: "Night Light"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: !NetworkBluetoothService.nightLightAvailable
                                    ? (NetworkBluetoothService.nightLightReason || "Unavailable")
                                    : (NetworkBluetoothService.nightLightEnabled ? "Warm filter active" : "Off")
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: NetworkBluetoothService.nightLightAvailable
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NetworkBluetoothService.toggleNightLight()
                    }
                }
            }

            // 2. Expandable Wi-Fi Network Picker (with live scan action)
            Rectangle {
                visible: ShellState.wifiSelectorOpen && NetworkBluetoothService.wifiEnabled
                Layout.fillWidth: true
                Layout.preferredHeight: wifiCol.implicitHeight + 18
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    id: wifiCol
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Wi-Fi Networks"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            font.weight: Font.DemiBold
                            color: ThemeService.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: scanLbl.implicitWidth + 14
                            radius: 11
                            color: scanMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface

                            Text {
                                id: scanLbl
                                anchors.centerIn: parent
                                text: NetworkBluetoothService.wifiScanning ? "Buscando…" : "󰑐 Buscar"
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                color: ThemeService.accent
                            }

                            MouseArea {
                                id: scanMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !NetworkBluetoothService.wifiScanning
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: NetworkBluetoothService.scanWifi()
                            }
                        }
                    }

                    Text {
                        visible: NetworkBluetoothService.wifiNetworks.length === 0
                        text: NetworkBluetoothService.wifiScanning ? "Scanning nearby networks…" : "No networks found"
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontTiny
                        color: ThemeService.textSecondary
                    }

                    Repeater {
                        model: NetworkBluetoothService.wifiNetworks.slice(0, 6)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: ThemeService.radiusSmall
                            color: modelData.active ? ThemeService.accentMuted : (netArea.containsMouse ? ThemeService.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                Text {
                                    text: modelData.active ? "󰄬" : "󰤨"
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 13
                                    color: modelData.active ? ThemeService.accent : ThemeService.textSecondary
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.ssid
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontSmall
                                    color: ThemeService.text
                                }
                                Text {
                                    visible: Boolean(modelData.security && modelData.security.length > 0 && modelData.security !== "--")
                                    text: "󰌾"
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 11
                                    color: ThemeService.textSecondary
                                }
                                Text {
                                    text: modelData.signal + "%"
                                    font.family: ThemeService.monoFont
                                    font.pixelSize: ThemeService.fontTiny
                                    color: ThemeService.textSecondary
                                }
                            }

                            MouseArea {
                                id: netArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkBluetoothService.connectWifi(modelData.ssid)
                            }
                        }
                    }
                }
            }

            // 2b. Collapsible Bluetooth Device Selector
            Rectangle {
                visible: ShellState.btSelectorOpen && NetworkBluetoothService.btAvailable && NetworkBluetoothService.btEnabled
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? (btListCol.implicitHeight + 20) : 0
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder
                clip: true

                ColumnLayout {
                    id: btListCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Bluetooth Devices"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: btScanTxt.implicitWidth + 14
                            radius: 11
                            color: btScanMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface
                            Text {
                                id: btScanTxt
                                anchors.centerIn: parent
                                text: NetworkBluetoothService.btScanning ? "Scanning…" : "Scan"
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                color: ThemeService.accent
                            }
                            MouseArea {
                                id: btScanMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !NetworkBluetoothService.btScanning
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: NetworkBluetoothService.scanBluetooth()
                            }
                        }
                    }

                    Text {
                        visible: NetworkBluetoothService.btDevices.length === 0
                        text: NetworkBluetoothService.btScanning ? "Searching for nearby devices…" : "No devices found"
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontTiny
                        color: ThemeService.textSecondary
                    }

                    Repeater {
                        model: NetworkBluetoothService.btDevices.slice(0, 6)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: ThemeService.radiusSmall
                            color: modelData.connected ? ThemeService.accentMuted : (btDevArea.containsMouse ? ThemeService.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8
                                Text {
                                    text: modelData.connected ? "󰄬" : "󰂯"
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 13
                                    color: modelData.connected ? ThemeService.accent : ThemeService.textSecondary
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.name || modelData.mac
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontSmall
                                    color: ThemeService.text
                                }
                            }
                            MouseArea {
                                id: btDevArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkBluetoothService.connectBluetooth(modelData.mac)
                            }
                        }
                    }
                }
            }

            // 3. Audio Volume, Output Sink & Screen Brightness Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: audioCol.implicitHeight + 20
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    id: audioCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: AudioService.iconGlyph
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: AudioService.muted ? ThemeService.error : ThemeService.accent

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioService.toggleMute(false)
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 8
                                radius: 4
                                color: ThemeService.surfaceHover

                                Rectangle {
                                    width: Math.min(1.0, AudioService.volumePercent / 100.0) * parent.width
                                    height: parent.height
                                    radius: 4
                                    color: AudioService.muted ? ThemeService.textSecondary : ThemeService.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function applyAt(mx) {
                                    const ratio = Math.max(0, Math.min(1, mx / width));
                                    AudioService.setVolume(Math.round(ratio * 100), false);
                                }
                                onPressed: function(ev) { applyAt(ev.x); }
                                onPositionChanged: function(ev) { if (pressed) applyAt(ev.x); }
                            }
                        }

                        Text {
                            Layout.preferredWidth: 38
                            horizontalAlignment: Text.AlignRight
                            text: AudioService.muted ? "Mudo" : (AudioService.volumePercent + "%")
                            font.family: ThemeService.monoFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                        }

                        Rectangle {
                            visible: AudioService.sinks.length > 0
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 12
                            color: ThemeService.surfaceHover

                            Text {
                                anchors.centerIn: parent
                                text: ShellState.sinkSelectorOpen ? "󰅃" : "󰓃"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 13
                                color: ThemeService.text
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.sinkSelectorOpen = !ShellState.sinkSelectorOpen
                            }
                        }
                    }

                    // Audio Output Device Selector
                    ColumnLayout {
                        visible: ShellState.sinkSelectorOpen
                        Layout.fillWidth: true
                        spacing: 4

                        Repeater {
                            model: AudioService.sinks
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSelected: AudioService.sink && modelData.id === AudioService.sink.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: ThemeService.radiusSmall
                                color: isSelected ? ThemeService.accentMuted : (sinkArea.containsMouse ? ThemeService.surfaceHover : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: parent.isSelected ? "󰄬" : "󰓃"
                                        font.family: ThemeService.iconFont
                                        font.pixelSize: 13
                                        color: parent.isSelected ? ThemeService.accent : ThemeService.textSecondary
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.description || modelData.nickname || modelData.name || "Saída de áudio"
                                        font.family: ThemeService.uiFont
                                        font.pixelSize: ThemeService.fontSmall
                                        color: ThemeService.text
                                    }
                                }

                                MouseArea {
                                    id: sinkArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudioService.selectSink(modelData)
                                }
                            }
                        }
                    }

                    // Brightness Slider (sysfs backlight)
                    RowLayout {
                        visible: BrightnessService.available
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: BrightnessService.iconGlyph
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: ThemeService.accent
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 8
                                radius: 4
                                color: ThemeService.surfaceHover

                                Rectangle {
                                    width: Math.min(1.0, BrightnessService.percent / 100.0) * parent.width
                                    height: parent.height
                                    radius: 4
                                    color: ThemeService.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function applyBr(mx) {
                                    const ratio = Math.max(0.02, Math.min(1, mx / width));
                                    BrightnessService.setPercent(Math.round(ratio * 100), false);
                                }
                                onPressed: function(ev) { applyBr(ev.x); }
                                onPositionChanged: function(ev) { if (pressed) applyBr(ev.x); }
                            }
                        }

                        Text {
                            Layout.preferredWidth: 38
                            horizontalAlignment: Text.AlignRight
                            text: BrightnessService.percent + "%"
                            font.family: ThemeService.monoFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                        }

                        Item { Layout.preferredWidth: AudioService.sinks.length > 0 ? 24 : 0 }
                    }
                }
            }

            // 4. Battery & Power Profile Strip
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: PowerBatteryService.batteryGlyph
                        font.family: ThemeService.iconFont
                        font.pixelSize: 16
                        color: PowerBatteryService.charging ? ThemeService.success : ThemeService.accent
                    }

                    Text {
                        text: PowerBatteryService.hasBattery
                            ? (PowerBatteryService.percentage + "% · " + PowerBatteryService.statusText)
                            : PowerBatteryService.statusText
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        color: ThemeService.text
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 4
                        Repeater {
                            model: [
                                { prof: PowerProfile.PowerSaver,  kind: "saver" },
                                { prof: PowerProfile.Balanced,    kind: "balanced" },
                                { prof: PowerProfile.Performance, kind: "perf" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSel: PowerProfiles.profile === modelData.prof
                                readonly property string fgHex: String(isSel ? ThemeService.accentText : ThemeService.textSecondary)
                                width: 28
                                height: 26
                                radius: 13
                                color: isSel ? ThemeService.accent : (pBtn.containsMouse ? ThemeService.surfaceHover : ThemeService.surface)

                                Image {
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    sourceSize: Qt.size(28, 28)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    source: {
                                        const c = parent.fgHex;
                                        let body = "";
                                        if (modelData.kind === "saver") {
                                            // Feather (Power Saver)
                                            body = `<path d="M20.24 12.24a6 6 0 0 0-8.49-8.49L5 10.5V19h8.5zM16 8L2 22M17.5 15H9" fill="none" stroke="${c}" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>`;
                                        } else if (modelData.kind === "balanced") {
                                            // Classic Balance Scale (Balanced)
                                            body = `
                                              <path d="M12 3v18M8 21h8M4 7h16" fill="none" stroke="${c}" stroke-width="2.1" stroke-linecap="round"/>
                                              <path d="M5 7L2.5 13.5h5L5 7z" fill="none" stroke="${c}" stroke-width="1.8" stroke-linejoin="round"/>
                                              <path d="M2.5 13.5a2.5 2.2 0 0 0 5 0z" fill="${c}"/>
                                              <path d="M19 7l-2.5 6.5h5L19 7z" fill="none" stroke="${c}" stroke-width="1.8" stroke-linejoin="round"/>
                                              <path d="M16.5 13.5a2.5 2.2 0 0 0 5 0z" fill="${c}"/>
                                            `;
                                        } else {
                                            // Lightning Bolt (Performance)
                                            body = `<path d="M13 2L4 14h7l-1 8 10-12h-7l1-8z" fill="${c}" stroke="${c}" stroke-width="1.2" stroke-linejoin="round"/>`;
                                        }
                                        return "data:image/svg+xml;utf8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="28" height="28">${body}</svg>`);
                                    }
                                }

                                MouseArea {
                                    id: pBtn
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: PowerProfiles.profile = modelData.prof
                                }
                            }
                        }
                    }
                }
            }

            // 5. Notifications History Section (shown only when there are notifications)
            Rectangle {
                visible: NotificationService.historyModel.count > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(196, notifHeader.implicitHeight + 6 + 20 + notifListCol.implicitHeight)
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        id: notifHeader
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "Notifications"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }

                        Rectangle {
                            visible: NotificationService.historyModel.count > 0
                            Layout.preferredHeight: 16
                            Layout.preferredWidth: Math.max(16, ccNotifCnt.implicitWidth + 8)
                            radius: 8
                            color: ThemeService.accent

                            Text {
                                id: ccNotifCnt
                                anchors.centerIn: parent
                                text: String(NotificationService.historyModel.count)
                                font.family: ThemeService.monoFont
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                color: ThemeService.accentText
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            visible: NotificationService.historyModel.count > 0
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: clearLbl.implicitWidth + 14
                            radius: 11
                            color: clearArea.containsMouse ? ThemeService.surfaceHover : "transparent"

                            Text {
                                id: clearLbl
                                anchors.centerIn: parent
                                text: "Clear all"
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontTiny
                                color: ThemeService.textSecondary
                            }

                            MouseArea {
                                id: clearArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.clearHistory()
                            }
                        }
                    }

                    Flickable {
                        visible: NotificationService.historyModel.count > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: notifListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: notifListCol
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: NotificationService.historyModel
                                delegate: Rectangle {
                                    required property int notifId
                                    required property string appName
                                    required property string summary
                                    required property string body
                                    required property int urgency
                                    required property string timestamp
                                    required property string actionsJson

                                    readonly property var parsedActions: {
                                        try { return JSON.parse(actionsJson || "[]"); } catch (e) { return []; }
                                    }

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: itemCol.implicitHeight + 14
                                    radius: ThemeService.radiusSmall
                                    color: ThemeService.surface
                                    border.width: urgency === 2 ? 1 : 0
                                    border.color: ThemeService.error

                                    ColumnLayout {
                                        id: itemCol
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: appName + " · " + timestamp
                                                font.family: ThemeService.monoFont
                                                font.pixelSize: 10
                                                color: urgency === 2 ? ThemeService.error : ThemeService.accent
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "󰅖"
                                                font.family: ThemeService.iconFont
                                                font.pixelSize: 12
                                                color: ThemeService.textSecondary

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: NotificationService.dismissHistoryItem(notifId)
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: summary
                                            font.family: ThemeService.uiFont
                                            font.pixelSize: ThemeService.fontSmall
                                            font.weight: Font.Medium
                                            color: ThemeService.text
                                        }

                                        Text {
                                            visible: body.length > 0
                                            Layout.fillWidth: true
                                            maximumLineCount: 2
                                            wrapMode: Text.Wrap
                                            elide: Text.ElideRight
                                            text: body
                                            font.family: ThemeService.uiFont
                                            font.pixelSize: ThemeService.fontTiny
                                            color: ThemeService.textSecondary
                                        }

                                        RowLayout {
                                            visible: parsedActions.length > 0
                                            spacing: 6

                                            Repeater {
                                                model: parsedActions
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.preferredHeight: 22
                                                    Layout.preferredWidth: actTxt.implicitWidth + 14
                                                    radius: 11
                                                    color: ThemeService.surfaceHover

                                                    Text {
                                                        id: actTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        font.family: ThemeService.uiFont
                                                        font.pixelSize: 10
                                                        color: ThemeService.text
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: NotificationService.invokeAction(notifId, modelData.identifier)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 6. Session & Power Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { icon: "󰌾", tip: "Lock",  act: "lock" },
                        { icon: "󰤄", tip: "Suspend", act: "suspend" },
                        { icon: "󰍃", tip: "Log out",      act: "logout" },
                        { icon: "󰜉", tip: "Reboot", act: "reboot" },
                        { icon: "󰐥", tip: "Shut down",  act: "shutdown", danger: true }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: ThemeService.radiusMedium
                        color: pwrArea.containsMouse
                            ? (modelData.danger ? Qt.rgba(ThemeService.error.r, ThemeService.error.g, ThemeService.error.b, 0.22) : ThemeService.surfaceHover)
                            : ThemeService.cardBg
                        border.width: 1
                        border.color: (pwrArea.containsMouse && modelData.danger) ? ThemeService.error : ThemeService.subtleBorder

                        // 1. Lock: realistic 3D swivel around fixed right post + vertical click-down into padlock body
                        Canvas {
                            visible: modelData.act === "lock"
                            anchors.centerIn: parent
                            width: 26
                            height: 22
                            antialiasing: true

                            property real lockProg: pwrArea.containsMouse ? 1.0 : 0.0
                            readonly property color fg: ThemeService.text
                            readonly property color keyholeCol: pwrArea.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg

                            Behavior on lockProg {
                                enabled: !ThemeService.reducedMotion
                                NumberAnimation { duration: 460; easing.type: Easing.OutQuart }
                            }

                            onLockProgChanged: requestPaint()
                            onFgChanged: requestPaint()
                            onKeyholeColChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();

                                function smoothstep(edge0, edge1, x) {
                                    const t = Math.max(0.0, Math.min(1.0, (x - edge0) / (edge1 - edge0)));
                                    return t * t * (3.0 - 2.0 * t);
                                }

                                const p = Math.max(0.0, Math.min(1.0, lockProg));
                                // Overlapping S-curves so the 3D swivel flows seamlessly into the downward glide
                                const easedSwivel = smoothstep(0.0, 0.78, p);
                                const theta = (1.0 - easedSwivel) * (Math.PI * 0.78);

                                const snapT = smoothstep(0.50, 1.0, p);
                                const lift = (1.0 - snapT) * 2.4;

                                const xPost = 13.1;
                                const R = 2.95;
                                const cosT = Math.cos(theta);
                                const xc = xPost - R * cosT;
                                const xFree = xPost - 2.0 * R * cosT;
                                const yArch = 7.4 - lift;

                                // Continuous U-shackle: fixed right leg -> smooth 3D arch -> free leg
                                ctx.strokeStyle = fg;
                                ctx.lineWidth = 1.85;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(xPost, 11.5);
                                ctx.lineTo(xPost, yArch);
                                const steps = 18;
                                for (let i = 1; i <= steps; i++) {
                                    const phi = (i / steps) * Math.PI;
                                    const px = xc + R * cosT * Math.cos(phi);
                                    const py = yArch - R * Math.sin(phi);
                                    ctx.lineTo(px, py);
                                }
                                // Free tip clears top of body (y=10.0) when lifted, plunges inside (y=11.0) when locked
                                const yFreeTip = yArch + 1.4 + snapT * 2.2;
                                ctx.lineTo(xFree, yFreeTip);
                                ctx.stroke();

                                // Padlock body
                                ctx.fillStyle = fg;
                                ctx.beginPath();
                                ctx.roundedRect(5.2, 9.8, 10.0, 8.2, 2.2, 2.2);
                                ctx.fill();

                                // Subtle keyhole detail
                                ctx.fillStyle = keyholeCol;
                                ctx.beginPath();
                                ctx.arc(10.2, 13.3, 1.05, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.fillRect(9.7, 13.8, 1.0, 2.0);
                            }
                        }

                        // 2. Suspend: moon + floating "zzz" sleeping bubbles on hover
                        Item {
                            visible: modelData.act === "suspend"
                            anchors.centerIn: parent
                            width: 26
                            height: 24

                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: pwrArea.containsMouse ? -2 : 0
                                text: "󰤄"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 16
                                color: ThemeService.text
                                rotation: pwrArea.containsMouse ? -12 : 0
                                Behavior on rotation {
                                    enabled: !ThemeService.reducedMotion
                                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                                }
                                Behavior on anchors.horizontalCenterOffset {
                                    enabled: !ThemeService.reducedMotion
                                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                                }
                            }

                            Repeater {
                                model: [
                                    { ch: "z", sx: 13, sy: 10, ex: 18, ey: 3,  sz: 7, delay: 0 },
                                    { ch: "z", sx: 14, sy: 9,  ex: 20, ey: 1,  sz: 8, delay: 300 },
                                    { ch: "Z", sx: 15, sy: 8,  ex: 22, ey: -2, sz: 9, delay: 600 }
                                ]
                                delegate: Text {
                                    id: zzzParticle
                                    required property var modelData
                                    visible: pwrArea.containsMouse && !ThemeService.reducedMotion
                                    text: modelData.ch
                                    font.family: ThemeService.uiFont
                                    font.weight: Font.Bold
                                    font.pixelSize: modelData.sz
                                    color: ThemeService.accent
                                    x: modelData.sx
                                    y: modelData.sy
                                    opacity: 0.0
                                    scale: 0.75

                                    SequentialAnimation {
                                        running: pwrArea.containsMouse && !ThemeService.reducedMotion
                                        loops: Animation.Infinite
                                        PauseAnimation { duration: zzzParticle.modelData.delay }
                                        ParallelAnimation {
                                            NumberAnimation { target: zzzParticle; property: "x"; from: zzzParticle.modelData.sx; to: zzzParticle.modelData.ex; duration: 920; easing.type: Easing.OutSine }
                                            NumberAnimation { target: zzzParticle; property: "y"; from: zzzParticle.modelData.sy; to: zzzParticle.modelData.ey; duration: 920; easing.type: Easing.OutCubic }
                                            NumberAnimation { target: zzzParticle; property: "scale"; from: 0.75; to: 1.12; duration: 920; easing.type: Easing.OutSine }
                                            SequentialAnimation {
                                                NumberAnimation { target: zzzParticle; property: "opacity"; from: 0.0; to: 1.0; duration: 220 }
                                                NumberAnimation { target: zzzParticle; property: "opacity"; from: 1.0; to: 0.0; duration: 700 }
                                            }
                                        }
                                        PropertyAction { target: zzzParticle; property: "opacity"; value: 0.0 }
                                    }
                                }
                            }
                        }

                        // 3. Logout: arrow slides out of the door on hover
                        Canvas {
                            visible: modelData.act === "logout"
                            anchors.centerIn: parent
                            width: 20
                            height: 18
                            antialiasing: true

                            property real arrowShift: pwrArea.containsMouse ? 4.0 : 0.0
                            readonly property color fg: ThemeService.text

                            Behavior on arrowShift {
                                enabled: !ThemeService.reducedMotion
                                SpringAnimation { spring: 4.5; damping: 0.50 }
                            }

                            onArrowShiftChanged: requestPaint()
                            onFgChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.strokeStyle = fg;
                                ctx.lineWidth = 1.7;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";

                                // Door frame on the left
                                ctx.beginPath();
                                ctx.moveTo(9.5, 3.0);
                                ctx.lineTo(3.5, 3.0);
                                ctx.lineTo(3.5, 15.0);
                                ctx.lineTo(9.5, 15.0);
                                ctx.stroke();

                                // Arrow sliding out to the right
                                const sx = 7.5 + arrowShift;
                                ctx.beginPath();
                                ctx.moveTo(sx, 9.0);
                                ctx.lineTo(sx + 6.5, 9.0);
                                ctx.moveTo(sx + 4.0, 6.2);
                                ctx.lineTo(sx + 6.8, 9.0);
                                ctx.lineTo(sx + 4.0, 11.8);
                                ctx.stroke();
                            }
                        }

                        // 4. Reboot: continuous spin on hover
                        Text {
                            id: rebootIcon
                            visible: modelData.act === "reboot"
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: ThemeService.iconFont
                            font.pixelSize: 16
                            color: ThemeService.text

                            RotationAnimation on rotation {
                                running: pwrArea.containsMouse && !ThemeService.reducedMotion
                                from: 360
                                to: 0
                                duration: 1400
                                easing.type: Easing.OutCubic
                                loops: 1
                            }
                        }

                        // 5. Shutdown: subtle pulse on hover
                        Text {
                            visible: modelData.act === "shutdown"
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: ThemeService.iconFont
                            font.pixelSize: 16
                            color: ThemeService.error
                            scale: pwrArea.containsMouse ? 1.15 : 1.0
                            Behavior on scale {
                                enabled: !ThemeService.reducedMotion
                                SpringAnimation { spring: 4.5; damping: 0.48 }
                            }
                        }

                        MouseArea {
                            id: pwrArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const a = modelData.act;
                                if (a === "lock") PowerBatteryService.lockSession();
                                else if (a === "suspend") PowerBatteryService.suspendSession();
                                else if (a === "logout") PowerBatteryService.logoutSession();
                                else if (a === "reboot") PowerBatteryService.rebootSystem();
                                else if (a === "shutdown") PowerBatteryService.shutdownSystem();
                            }
                        }
                    }
                }
            }
        }
    }
}

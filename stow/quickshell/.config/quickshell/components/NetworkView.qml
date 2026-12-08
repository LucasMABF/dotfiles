import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../state"

// Connectivity panel: radial map (this device in the centre, networks / devices around it)
// plus a detail column. Wi-Fi: distance from the centre follows signal strength.
// Radial idea inspired by ilyamiro's "Hyprland as fluid as it gets" (no code copied).
//
// Keyboard: ←/→ select · Enter connect/disconnect · Del forget · 1/2 Wi-Fi/Bluetooth · S scan · Space radio on/off
FocusScope {
    id: root

    readonly property bool active: visible
    readonly property real contentHeight: 420
    readonly property bool isWifi: ShellState.networkTab !== "bluetooth"
    readonly property var svc: NetworkBluetoothService

    readonly property bool radioAvailable: isWifi ? svc.wifiAvailable : svc.btAvailable
    readonly property bool radioOn: isWifi ? svc.wifiEnabled : svc.btEnabled
    readonly property bool scanning: isWifi ? svc.wifiScanning : svc.btScanning
    readonly property var items: isWifi ? svc.wifiNetworks : svc.btDevices
    readonly property int maxNodes: 16

    property string selectedKey: ""
    readonly property var selected: {
        for (let i = 0; i < items.length; i++) if (keyOf(items[i]) === selectedKey) return items[i];
        return null;
    }

    function keyOf(it) { return isWifi ? it.ssid : it.mac; }

    focus: active
    onActiveChanged: {
        if (active) {
            root.forceActiveFocus();
            if (!isWifi) svc.scanBluetooth();
            resync(true);
        }
    }
    onIsWifiChanged: {
        selectedKey = "";
        if (active && !isWifi) svc.scanBluetooth();
        resync(true);
    }
    onItemsChanged: if (active) Qt.callLater(root.resync, false)

    function switchTab(tab) { ShellState.networkTab = tab; }

    // a password request coming from the Control Center list lands here, pre-selected
    Connections {
        target: NetworkBluetoothService
        function onWifiPasswordForChanged() {
            if (NetworkBluetoothService.wifiPasswordFor.length > 0 && root.isWifi)
                root.selectedKey = NetworkBluetoothService.wifiPasswordFor;
        }
    }

    function primaryAction(it) {
        if (!it) return;
        if (isWifi) {
            if (it.connected) svc.disconnectWifi(it.ssid);
            else svc.connectWifi(it.ssid);
        } else {
            if (it.pairing) svc.cancelPairBluetooth(it.mac);
            else if (it.connected) svc.disconnectBluetooth(it.mac);
            else svc.connectBluetooth(it.mac);
        }
    }
    function forget(it) {
        if (!it) return;
        if (isWifi) { if (it.known) svc.forgetWifi(it.ssid); }
        else if (it.paired) svc.forgetBluetooth(it.mac);
    }
    function moveSelection(step) {
        const n = Math.min(items.length, maxNodes);
        if (n === 0) return;
        let i = -1;
        for (let k = 0; k < n; k++) if (keyOf(items[k]) === selectedKey) i = k;
        i = (i + step + n) % n;
        selectedKey = keyOf(items[i]);
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) { moveSelection(1); event.accepted = true; }
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) { moveSelection(-1); event.accepted = true; }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { primaryAction(selected); event.accepted = true; }
        else if (event.key === Qt.Key_Delete) { forget(selected); event.accepted = true; }
        else if (event.key === Qt.Key_1) { switchTab("wifi"); event.accepted = true; }
        else if (event.key === Qt.Key_2) { switchTab("bluetooth"); event.accepted = true; }
        else if (event.key === Qt.Key_S) { isWifi ? svc.scanWifi() : svc.scanBluetooth(); event.accepted = true; }
        else if (event.key === Qt.Key_Space) { isWifi ? svc.toggleWifi() : svc.toggleBluetooth(); event.accepted = true; }
    }

    // ── Radial placement ────────────────────────────────────────────────────
    // Stable ListModel keyed by SSID / MAC so nodes glide instead of being recreated.
    ListModel { id: nodeModel }

    function placement(list) {
        // Wi-Fi: connected + strong (≥ 60 %) on the inner ring, the rest outside.
        // Bluetooth: connected / paired inside, discovered outside.
        const inner = [], outer = [];
        for (let i = 0; i < list.length && i < maxNodes; i++) {
            const it = list[i];
            const close = isWifi ? (it.connected || it.signal >= 60) : (it.connected || it.paired);
            (close && inner.length < 6 ? inner : outer).push(it);
        }
        const out = [];
        const put = (arr, ring, phase) => {
            for (let i = 0; i < arr.length; i++) {
                const a = -Math.PI / 2 + phase + (2 * Math.PI * i) / Math.max(1, arr.length);
                out.push({ it: arr[i], ring: ring, angle: a });
            }
        };
        put(inner, 0, 0);
        put(outer, 1, outer.length > 1 ? Math.PI / Math.max(2, outer.length) : Math.PI / 3);
        return out;
    }

    function resync(reset) {
        if (reset) nodeModel.clear();
        const placed = radioOn ? placement(items) : [];
        const keys = {};
        for (const p of placed) keys[keyOf(p.it)] = p;
        for (let i = nodeModel.count - 1; i >= 0; i--)
            if (!keys[nodeModel.get(i).key]) nodeModel.remove(i);
        for (const p of placed) {
            const it = p.it;
            const row = {
                key: keyOf(it),
                label: isWifi ? it.ssid : it.name,
                ring: p.ring,
                angle: p.angle,
                connected: !!it.connected,
                known: isWifi ? !!it.known : !!it.paired,
                busy: !!it.busy || (isWifi && svc.wifiPendingSsid === it.ssid),
                glyph: isWifi ? Icons.wifi(it.signal, false) : Icons.bluetoothDevice(it.icon),
                secure: isWifi ? !!it.secure : false,
                battery: isWifi ? -1 : it.battery
            };
            let idx = -1;
            for (let i = 0; i < nodeModel.count; i++) if (nodeModel.get(i).key === row.key) { idx = i; break; }
            if (idx < 0) nodeModel.append(row);
            else nodeModel.set(idx, row);
        }
        if (selectedKey && !keys[selectedKey]) selectedKey = "";
        if (!selectedKey && placed.length > 0) {
            const cur = placed.find(p => p.it.connected);
            selectedKey = keyOf((cur || placed[0]).it);
        }
    }

    // ── UI ──────────────────────────────────────────────────────────────────
    component Pill: Rectangle {
        id: pill
        property string text: ""
        property string icon: ""
        property bool primary: false
        property bool danger: false
        property bool enabledAction: true
        signal activated()
        implicitHeight: 28
        implicitWidth: pillRow.implicitWidth + 22
        radius: 14
        opacity: enabledAction ? 1 : 0.45
        color: primary ? (pillMa.containsMouse ? ThemeService.accentSecondary : ThemeService.accent)
            : (pillMa.containsMouse ? ThemeService.surfaceHover : ThemeService.surface)
        border.width: activeFocus ? 1 : 0
        border.color: ThemeService.accent
        activeFocusOnTab: enabledAction
        Keys.onReturnPressed: if (enabledAction) activated()
        Keys.onSpacePressed: if (enabledAction) activated()
        Accessible.role: Accessible.Button
        Accessible.name: text
        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: 5
            Text {
                visible: pill.icon.length > 0
                text: pill.icon
                font.family: ThemeService.iconFont
                font.pixelSize: 12
                color: pill.primary ? ThemeService.accentText : (pill.danger ? ThemeService.error : ThemeService.text)
            }
            Text {
                text: pill.text
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontSmall
                color: pill.primary ? ThemeService.accentText : (pill.danger ? ThemeService.error : ThemeService.text)
            }
        }
        MouseArea {
            id: pillMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pill.enabledAction ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (pill.enabledAction) pill.activated()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header: segmented tabs + radio toggle + scan
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                id: seg
                implicitWidth: 236
                implicitHeight: 32
                radius: 16
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                Rectangle {
                    width: parent.width / 2 - 4
                    height: parent.height - 6
                    y: 3
                    x: root.isWifi ? 3 : parent.width / 2 + 1
                    radius: height / 2
                    color: ThemeService.accent
                    Behavior on x {
                        enabled: !ThemeService.reducedMotion
                        SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal }
                    }
                }
                Row {
                    anchors.fill: parent
                    Repeater {
                        model: [
                            { tab: "wifi", label: "Wi-Fi", icon: Icons.wifi(100, false) },
                            { tab: "bluetooth", label: "Bluetooth", icon: Icons.bluetooth }
                        ]
                        delegate: Item {
                            required property var modelData
                            readonly property bool on: (modelData.tab === "wifi") === root.isWifi
                            width: seg.width / 2
                            height: seg.height
                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: modelData.icon
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 13
                                    color: parent.parent.on ? ThemeService.accentText : ThemeService.textSecondary
                                }
                                Text {
                                    text: modelData.label
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontSmall
                                    font.weight: Font.DemiBold
                                    color: parent.parent.on ? ThemeService.accentText : ThemeService.textSecondary
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab(modelData.tab)
                            }
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: root.radioOn
                text: root.isWifi
                    ? (root.items.length + (root.items.length === 1 ? " network" : " networks"))
                    : (root.items.length + (root.items.length === 1 ? " device" : " devices"))
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontTiny
                color: ThemeService.textSecondary
            }

            // Scan
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                visible: root.radioOn
                color: scanMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                Accessible.role: Accessible.Button
                Accessible.name: "Scan"
                Text {
                    id: scanIcon
                    anchors.centerIn: parent
                    text: Icons.refresh
                    font.family: ThemeService.iconFont
                    font.pixelSize: 14
                    color: root.scanning ? ThemeService.accent : ThemeService.textSecondary
                    RotationAnimator on rotation {
                        running: root.active && root.scanning && !ThemeService.reducedMotion
                        from: 0; to: 360; duration: 1400; loops: Animation.Infinite
                        onRunningChanged: if (!running) scanIcon.rotation = 0
                    }
                }
                MouseArea {
                    id: scanMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.isWifi ? svc.scanWifi() : svc.scanBluetooth()
                }
            }

            // Radio switch
            Rectangle {
                implicitWidth: 46
                implicitHeight: 26
                radius: 13
                opacity: root.radioAvailable ? 1 : 0.4
                color: root.radioOn ? ThemeService.accent : ThemeService.surface
                border.width: 1
                border.color: ThemeService.subtleBorder
                Accessible.role: Accessible.CheckBox
                Accessible.name: root.isWifi ? "Wi-Fi" : "Bluetooth"
                Accessible.checked: root.radioOn
                Rectangle {
                    width: 20; height: 20; radius: 10
                    y: 3
                    x: root.radioOn ? parent.width - width - 3 : 3
                    color: root.radioOn ? ThemeService.accentText : ThemeService.textSecondary
                    Behavior on x { NumberAnimation { duration: ThemeService.animFast; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: root.radioAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.isWifi ? svc.toggleWifi() : svc.toggleBluetooth()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            // ── Radial stage ──
            Rectangle {
                id: stage
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder
                clip: true

                readonly property real cx: width / 2
                readonly property real cy: height / 2
                readonly property real rx: width / 2 - 46
                readonly property real ry: height / 2 - 40

                // tab switch: quick fade/scale of the whole map
                property real swap: 1
                Connections {
                    target: root
                    function onIsWifiChanged() { swapAnim.restart(); }
                }
                NumberAnimation {
                    id: swapAnim
                    target: stage; property: "swap"
                    from: 0; to: 1
                    duration: ThemeService.reducedMotion ? 0 : ThemeService.animMed
                    easing.type: Easing.OutCubic
                }

                // guide rings
                Repeater {
                    model: [0.55, 1.0]
                    delegate: Rectangle {
                        required property real modelData
                        width: stage.rx * 2 * modelData
                        height: stage.ry * 2 * modelData
                        x: stage.cx - width / 2
                        y: stage.cy - height / 2
                        radius: height / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(ThemeService.border.r, ThemeService.border.g, ThemeService.border.b, 0.45)
                        visible: root.radioOn
                    }
                }

                Item {
                    anchors.fill: parent
                    opacity: stage.swap
                    scale: 0.94 + 0.06 * stage.swap

                    Repeater {
                        model: nodeModel
                        delegate: Item {
                            id: node
                            required property string key
                            required property string label
                            required property int ring
                            required property real angle
                            required property bool connected
                            required property bool known
                            required property bool busy
                            required property string glyph
                            required property bool secure
                            required property int battery

                            readonly property bool isSel: root.selectedKey === key
                            readonly property real k: ring === 0 ? 0.55 : 1.0
                            property real px: Math.cos(angle) * stage.rx * k
                            property real py: Math.sin(angle) * stage.ry * k
                            Behavior on px { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                            Behavior on py { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }

                            x: stage.cx
                            y: stage.cy
                            width: 0
                            height: 0

                            // link to the centre
                            Rectangle {
                                readonly property real len: Math.sqrt(node.px * node.px + node.py * node.py)
                                width: Math.max(0, len - 40)
                                height: node.connected ? 2 : 1
                                x: 0
                                y: -height / 2
                                transformOrigin: Item.Left
                                rotation: Math.atan2(node.py, node.px) * 180 / Math.PI
                                color: node.connected ? ThemeService.accent
                                    : Qt.rgba(ThemeService.border.r, ThemeService.border.g, ThemeService.border.b, node.isSel ? 0.95 : 0.5)
                                transform: Translate {
                                    x: 40 * Math.cos(Math.atan2(node.py, node.px))
                                    y: 40 * Math.sin(Math.atan2(node.py, node.px))
                                }
                            }

                            Item {
                                id: bubble
                                readonly property real d: node.connected ? 48 : 40
                                x: node.px - d / 2
                                y: node.py - d / 2
                                width: d
                                height: d
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale {
                                    enabled: !ThemeService.reducedMotion
                                    SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: node.connected ? ThemeService.accent
                                        : (nodeMa.containsMouse ? ThemeService.surfaceHover
                                        : (node.known ? ThemeService.surfaceAlt : ThemeService.surface))
                                    border.width: node.isSel ? 2 : 1
                                    border.color: node.isSel ? ThemeService.accentSecondary : ThemeService.subtleBorder
                                }
                                // busy ring
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 2
                                    border.color: ThemeService.accentSecondary
                                    visible: node.busy
                                    SequentialAnimation on opacity {
                                        running: node.busy && root.active && !ThemeService.reducedMotion
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 1; to: 0.2; duration: 600 }
                                        NumberAnimation { from: 0.2; to: 1; duration: 600 }
                                    }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: node.glyph
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: node.connected ? 20 : 17
                                    color: node.connected ? ThemeService.accentText : ThemeService.text
                                }
                                // badge: lock (secured Wi-Fi) or battery % (BT, only when reported)
                                Rectangle {
                                    visible: node.secure || node.battery >= 0
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.rightMargin: -4
                                    anchors.bottomMargin: -2
                                    height: 15
                                    width: node.battery >= 0 ? batTxt.implicitWidth + 8 : 15
                                    radius: 7.5
                                    color: ThemeService.bg
                                    border.width: 1
                                    border.color: ThemeService.subtleBorder
                                    Text {
                                        id: batTxt
                                        anchors.centerIn: parent
                                        text: node.battery >= 0 ? node.battery + "%" : Icons.lock
                                        font.family: node.battery >= 0 ? ThemeService.monoFont : ThemeService.iconFont
                                        font.pixelSize: node.battery >= 0 ? 8 : 8
                                        color: ThemeService.textSecondary
                                    }
                                }
                                MouseArea {
                                    id: nodeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedKey = node.key
                                    onDoubleClicked: { root.selectedKey = node.key; root.primaryAction(root.selected); }
                                }
                            }
                            Text {
                                x: node.px - width / 2
                                // label on the outer side so the link line never crosses it
                                y: node.py < -4 ? node.py - bubble.d / 2 - height - 3 : node.py + bubble.d / 2 + 3
                                width: 84
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: node.label
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                font.weight: node.connected || node.isSel ? Font.DemiBold : Font.Normal
                                color: node.isSel || node.connected ? ThemeService.text : ThemeService.textSecondary
                            }
                        }
                    }
                }

                // centre: this machine's radio
                Item {
                    x: stage.cx - 38
                    y: stage.cy - 38
                    width: 76
                    height: 76

                    // scanning pulse (only while scanning and visible)
                    Rectangle {
                        id: pulse
                        anchors.centerIn: parent
                        width: 76; height: 76; radius: 38
                        color: "transparent"
                        border.width: 2
                        border.color: ThemeService.accent
                        opacity: 0
                        visible: root.scanning
                        ParallelAnimation {
                            running: root.active && root.scanning && !ThemeService.reducedMotion
                            loops: Animation.Infinite
                            NumberAnimation { target: pulse; property: "scale"; from: 1; to: 2.1; duration: 1600; easing.type: Easing.OutCubic }
                            NumberAnimation { target: pulse; property: "opacity"; from: 0.7; to: 0; duration: 1600 }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 38
                        color: root.radioOn ? ThemeService.accentMuted : ThemeService.surface
                        border.width: 2
                        border.color: root.radioOn ? ThemeService.accent : ThemeService.subtleBorder
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.isWifi ? svc.wifiGlyph : (root.radioOn ? Icons.bluetooth : Icons.bluetoothOff)
                        font.family: ThemeService.iconFont
                        font.pixelSize: 28
                        color: root.radioOn ? ThemeService.accent : ThemeService.textSecondary
                    }
                }

                // empty / off states
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 18
                    width: parent.width - 40
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.textSecondary
                    visible: text.length > 0
                    text: {
                        if (!root.radioAvailable)
                            return root.isWifi ? (svc.wifiHardwareBlocked ? "Wi-Fi is blocked by a hardware switch / rfkill" : "No Wi-Fi device")
                                               : (svc.btReason || "Bluetooth unavailable");
                        if (!root.radioOn) return (root.isWifi ? "Wi-Fi" : "Bluetooth") + " is off — Space to turn on";
                        if (root.items.length === 0) return root.scanning ? "Searching…" : "Nothing found — S to scan";
                        if (root.items.length > root.maxNodes) return "+" + (root.items.length - root.maxNodes) + " more in the list";
                        return "";
                    }
                }
            }

            // ── Detail column ──
            Rectangle {
                Layout.preferredWidth: 236
                Layout.fillHeight: true
                radius: ThemeService.radiusMedium
                color: ThemeService.cardBg
                border.width: 1
                border.color: ThemeService.subtleBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // selected item
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: !!root.selected

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.selected ? (root.isWifi ? root.selected.ssid : root.selected.name) : ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontMedium
                            font.weight: Font.Bold
                            color: ThemeService.text
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                            text: {
                                const it = root.selected;
                                if (!it) return "";
                                if (root.isWifi) {
                                    const st = it.connected ? "Connected" : (svc.wifiPendingSsid === it.ssid || it.busy ? "Connecting…" : (it.known ? "Saved" : "Not saved"));
                                    return st + " · " + it.signal + "% · " + it.security;
                                }
                                const st = it.pairing ? "Pairing…" : (it.connected ? "Connected" : (it.busy ? "Working…" : (it.paired ? "Paired" : "Not paired")));
                                return st + " · " + it.mac + (it.batteryAvailable ? " · battery " + it.battery + "%" : "");
                            }
                        }

                        // Wi-Fi password prompt
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 6
                            visible: root.isWifi && root.selected && svc.wifiPasswordFor === root.selected.ssid
                            onVisibleChanged: if (visible) pskInput.forceActiveFocus()

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 30
                                radius: ThemeService.radiusSmall
                                color: ThemeService.surface
                                border.width: 1
                                border.color: pskInput.activeFocus ? ThemeService.accent : ThemeService.subtleBorder
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    TextInput {
                                        id: pskInput
                                        Layout.fillWidth: true
                                        clip: true
                                        echoMode: showPsk.checked ? TextInput.Normal : TextInput.Password
                                        font.family: ThemeService.uiFont
                                        font.pixelSize: ThemeService.fontSmall
                                        color: ThemeService.text
                                        selectionColor: ThemeService.accent
                                        Text {
                                            visible: !pskInput.text && !pskInput.activeFocus
                                            text: "Password"
                                            font: pskInput.font
                                            color: ThemeService.textSecondary
                                        }
                                        Keys.onReturnPressed: submitPsk()
                                        Keys.onEnterPressed: submitPsk()
                                        Keys.onEscapePressed: { text = ""; svc.cancelWifiPassword(); root.forceActiveFocus(); }
                                        function submitPsk() {
                                            if (text.length < 8) return;   // WPA PSK minimum
                                            svc.connectWifiPsk(root.selected.ssid, text);
                                            text = "";
                                            root.forceActiveFocus();
                                        }
                                    }
                                    Text {
                                        id: showPsk
                                        property bool checked: false
                                        text: checked ? Icons.eyeOff : Icons.eye
                                        font.family: ThemeService.iconFont
                                        font.pixelSize: 13
                                        color: ThemeService.textSecondary
                                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: showPsk.checked = !showPsk.checked }
                                    }
                                }
                            }
                            RowLayout {
                                spacing: 6
                                Pill {
                                    text: "Join"; primary: true
                                    enabledAction: pskInput.text.length >= 8
                                    onActivated: pskInput.submitPsk()
                                }
                                Pill {
                                    text: "Cancel"
                                    onActivated: { pskInput.text = ""; svc.cancelWifiPassword(); root.forceActiveFocus(); }
                                }
                            }
                        }

                        // error
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            visible: text.length > 0
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.error
                            text: {
                                const it = root.selected;
                                if (!it) return "";
                                if (root.isWifi) return svc.wifiErrorSsid === it.ssid ? svc.wifiError : "";
                                return svc.btErrorMac === it.mac ? svc.btError : "";
                            }
                        }

                        // actions
                        Flow {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 6
                            visible: !(root.isWifi && root.selected && svc.wifiPasswordFor === root.selected.ssid)
                            Pill {
                                readonly property var it: root.selected
                                primary: !!it && !it.connected
                                icon: !it ? "" : (it.connected ? Icons.linkOff : Icons.link)
                                text: !it ? "" : (root.isWifi
                                    ? (it.connected ? "Disconnect" : "Connect")
                                    : (it.pairing ? "Cancel pairing" : (it.connected ? "Disconnect" : (it.paired ? "Connect" : "Pair & connect"))))
                                enabledAction: !!it && (!it.busy || (!root.isWifi && it.pairing))
                                onActivated: root.primaryAction(root.selected)
                            }
                            Pill {
                                readonly property var it: root.selected
                                visible: !!it && (root.isWifi ? it.known : it.paired)
                                icon: Icons.trash
                                text: "Forget"
                                danger: true
                                onActivated: root.forget(root.selected)
                            }
                        }
                    }

                    Text {
                        visible: !root.selected
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root.radioOn ? "Select a node to see details" : ""
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontTiny
                        color: ThemeService.textSecondary
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: ThemeService.subtleBorder; visible: root.items.length > 0 }

                    // full list (also covers more items than the map shows)
                    ListView {
                        id: list
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.radioOn ? root.items : []
                        delegate: Rectangle {
                            required property var modelData
                            readonly property string k: root.keyOf(modelData)
                            width: list.width
                            height: 26
                            radius: ThemeService.radiusSmall
                            color: root.selectedKey === k ? ThemeService.accentMuted : (rowMa.containsMouse ? ThemeService.surfaceHover : "transparent")
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 6
                                Text {
                                    text: root.isWifi ? Icons.wifi(modelData.signal, modelData.secure) : Icons.bluetoothDevice(modelData.icon)
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 12
                                    color: modelData.connected ? ThemeService.accent : ThemeService.textSecondary
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: root.isWifi ? modelData.ssid : modelData.name
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: ThemeService.fontTiny
                                    font.weight: modelData.connected ? Font.DemiBold : Font.Normal
                                    color: ThemeService.text
                                }
                                Text {
                                    text: modelData.connected ? Icons.check : ""
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 11
                                    color: ThemeService.accent
                                }
                            }
                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedKey = parent.k
                                onDoubleClicked: { root.selectedKey = parent.k; root.primaryAction(root.selected); }
                            }
                        }
                    }
                }
            }
        }
    }
}

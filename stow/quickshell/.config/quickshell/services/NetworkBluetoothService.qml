pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../state"

Singleton {
    id: root

    // Wi-Fi state
    property bool wifiAvailable: true
    property bool wifiEnabled: true
    property bool wifiConnected: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property var wifiNetworks: []
    property bool wifiScanning: false

    // Bluetooth state
    property bool btAvailable: false
    property bool btEnabled: false
    property string btConnectedName: ""
    property string btReason: ""
    property var btDevices: []
    property bool btScanning: false

    // Night Light state
    property bool nightLightAvailable: false
    property bool nightLightEnabled: false
    property string nightLightTool: ""
    property string nightLightReason: ""

    property bool busy: false

    readonly property string wifiGlyph: {
        if (!wifiAvailable || !wifiEnabled) return "󰤭";
        if (!wifiConnected) return "󰤯";
        if (wifiSignal >= 75) return "󰤨";
        if (wifiSignal >= 50) return "󰤥";
        if (wifiSignal >= 25) return "󰤢";
        return "󰤟";
    }

    function applyWifiDict(w) {
        if (!w) return;
        root.wifiAvailable = Boolean(w.available);
        root.wifiEnabled = Boolean(w.enabled);
        root.wifiConnected = Boolean(w.connected);
        root.wifiSsid = w.ssid || "";
        root.wifiSignal = Number(w.signal || 0);
        root.wifiNetworks = w.networks || [];
    }

    function parseStatusBundle(txt) {
        try {
            const d = JSON.parse(txt);
            if (d.wifi) root.applyWifiDict(d.wifi);
            if (d.bluetooth) {
                root.btAvailable = Boolean(d.bluetooth.available);
                root.btEnabled = Boolean(d.bluetooth.enabled);
                root.btConnectedName = d.bluetooth.connectedName || "";
                root.btReason = d.bluetooth.reason || "";
            }
            if (d.nightlight) {
                root.nightLightAvailable = Boolean(d.nightlight.available);
                root.nightLightEnabled = Boolean(d.nightlight.enabled);
                root.nightLightTool = d.nightlight.tool || "";
                root.nightLightReason = d.nightlight.reason || "";
            }
        } catch (e) {}
    }

    function refresh() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    function scanWifi() {
        if (!wifiAvailable || !wifiEnabled || scanProc.running) return;
        root.wifiScanning = true;
        scanProc.running = true;
    }

    function runAction(args) {
        if (actionProc.running) return;
        root.busy = true;
        actionProc.command = [ThemeService.ctlPath].concat(args);
        actionProc.running = true;
    }

    function toggleWifi() {
        if (!wifiAvailable) return;
        runAction(["wifi", "toggle"]);
    }

    function connectWifi(ssid) {
        if (!ssid) return;
        runAction(["wifi", "connect", String(ssid)]);
    }

    Process {
        id: btScanProc
        command: [ThemeService.ctlPath, "bluetooth", "scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.btScanning = false;
                try {
                    const d = JSON.parse(text);
                    if (d && Array.isArray(d.devices)) {
                        root.btDevices = d.devices;
                    }
                } catch (e) {}
            }
        }
    }

    function scanBluetooth() {
        if (!btAvailable || !btEnabled || btScanProc.running) return;
        root.btScanning = true;
        btScanProc.running = true;
    }

    function connectBluetooth(mac) {
        if (!mac) return;
        runAction(["bluetooth", "connect", String(mac)]);
    }

    function toggleBluetooth() {
        if (!btAvailable) return;
        runAction(["bluetooth", "toggle"]);
    }

    function toggleNightLight() {
        if (!nightLightAvailable) return;
        runAction(["nightlight", "toggle"]);
    }

    Component.onCompleted: refresh()

    Connections {
        target: ShellState
        function onCurrentChanged() {
            if (ShellState.current === "control" || ShellState.current === "expanded") {
                root.refresh();
            }
        }
    }

    Timer {
        interval: 20000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Process {
        id: statusProc
        command: [ThemeService.ctlPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.parseStatusBundle(text)
        }
    }

    Process {
        id: scanProc
        command: [ThemeService.ctlPath, "wifi", "scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiScanning = false;
                try {
                    const w = JSON.parse(text);
                    root.applyWifiDict(w);
                } catch (e) {}
            }
        }
        onExited: root.wifiScanning = false
    }

    Process {
        id: actionProc
        onExited: {
            root.busy = false;
            root.refresh();
        }
    }
}

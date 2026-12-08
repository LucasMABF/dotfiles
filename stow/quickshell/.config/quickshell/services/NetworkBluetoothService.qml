pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import "../theme"
import "../state"

// Connectivity state from the native Quickshell backends (NetworkManager + BlueZ over D-Bus):
// one source of truth, event driven, no nmcli/bluetoothctl polling. The public API predates
// this rewrite (ControlCenterView / MacMenuBar / DynamicIsland) and is kept intact.
// Night Light is not a D-Bus service, so it still goes through dynamite-ctl.
Singleton {
    id: root

    // ── Wi-Fi ───────────────────────────────────────────────────────────────
    readonly property var wifiDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++)
            if (devs[i].type === DeviceType.Wifi) return devs[i];
        return null;
    }
    readonly property var wiredDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++)
            if (devs[i].type === DeviceType.Wired) return devs[i];
        return null;
    }
    readonly property bool ethernetConnected: !!wiredDevice && wiredDevice.connected

    readonly property bool wifiAvailable: !!wifiDevice
    readonly property bool wifiHardwareBlocked: !Networking.wifiHardwareEnabled
    readonly property bool wifiEnabled: Networking.wifiEnabled && Networking.wifiHardwareEnabled

    // Snapshot of the scan results, one entry per SSID (NM can expose several APs per SSID).
    // Hidden networks (empty SSID) are not listed. Sorted: connected, known, signal, name.
    readonly property var wifiNetworks: {
        if (!wifiDevice || !wifiEnabled) return [];
        const raw = wifiDevice.networks ? wifiDevice.networks.values : [];
        const bySsid = {};
        for (let i = 0; i < raw.length; i++) {
            const n = raw[i];
            if (!n || !n.name) continue;
            const e = {
                ssid: n.name,
                signal: Math.round((n.signalStrength || 0) * 100),
                security: root.securityLabel(n.security),
                secure: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
                enterprise: n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap
                    || n.security === WifiSecurityType.Wpa3SuiteB192 || n.security === WifiSecurityType.Leap
                    || n.security === WifiSecurityType.DynamicWep,
                active: n.connected,
                connected: n.connected,
                known: n.known,
                busy: n.stateChanging,
                connState: n.state
            };
            const prev = bySsid[e.ssid];
            if (!prev || (e.connected && !prev.connected) || (!prev.connected && e.signal > prev.signal))
                bySsid[e.ssid] = e;
        }
        const list = Object.values(bySsid);
        list.sort((a, b) => (b.connected - a.connected) || (b.known - a.known)
            || (b.signal - a.signal) || a.ssid.localeCompare(b.ssid));
        return list;
    }
    readonly property var wifiCurrent: {
        for (let i = 0; i < wifiNetworks.length; i++) if (wifiNetworks[i].connected) return wifiNetworks[i];
        return null;
    }
    readonly property bool wifiConnected: !!wifiCurrent
    readonly property string wifiSsid: wifiCurrent ? wifiCurrent.ssid : ""
    readonly property int wifiSignal: wifiCurrent ? wifiCurrent.signal : 0
    readonly property bool wifiScanning: !!wifiDevice && wifiDevice.scannerEnabled

    // Password / error flow (consumed by NetworkView and the Control Center list)
    property string wifiPasswordFor: ""          // SSID waiting for a PSK
    property string wifiError: ""
    property string wifiErrorSsid: ""
    property string wifiPendingSsid: ""          // connect requested, waiting for NM

    readonly property string wifiGlyph: {
        if (!wifiAvailable || !wifiEnabled) return Icons.wifiOff;
        if (!wifiConnected) return ethernetConnected ? Icons.ethernet : Icons.wifiNone;
        return Icons.wifi(wifiSignal, false);
    }

    function securityLabel(sec) {
        switch (sec) {
        case WifiSecurityType.Open: return "Open";
        case WifiSecurityType.Owe: return "OWE";
        case WifiSecurityType.Sae: return "WPA3";
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3-Enterprise";
        case WifiSecurityType.Wpa2Psk: return "WPA2";
        case WifiSecurityType.WpaPsk: return "WPA";
        case WifiSecurityType.Wpa2Eap: return "WPA2-Enterprise";
        case WifiSecurityType.WpaEap: return "WPA-Enterprise";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP";
        case WifiSecurityType.Leap: return "LEAP";
        default: return "Unknown";
        }
    }

    function failReasonLabel(r) {
        switch (r) {
        case ConnectionFailReason.NoSecrets: return "Wrong or missing password";
        case ConnectionFailReason.WifiAuthTimeout: return "Authentication timed out";
        case ConnectionFailReason.WifiNetworkLost: return "Network went out of range";
        case ConnectionFailReason.WifiClientDisconnected: return "Disconnected by the network";
        default: return "Connection failed";
        }
    }

    function wifiObject(ssid) {
        if (!wifiDevice || !ssid) return null;
        const raw = wifiDevice.networks ? wifiDevice.networks.values : [];
        let best = null;
        for (let i = 0; i < raw.length; i++) {
            const n = raw[i];
            if (n.name !== ssid) continue;
            if (!best || n.connected || (!best.connected && n.signalStrength > best.signalStrength)) best = n;
        }
        return best;
    }

    function toggleWifi() {
        if (!wifiAvailable || wifiHardwareBlocked) return;
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    // Kept for the Control Center: a "scan" turns the scanner on for a while.
    // Panels that stay open hold it through scannerWanted instead.
    function scanWifi() {
        if (!wifiAvailable || !wifiEnabled) return;
        scanHold.restart();
    }

    // Known or open networks connect directly; secured unknown ones ask for a password first.
    function connectWifi(ssid) {
        const n = wifiObject(ssid);
        if (!n) return;
        root.wifiError = "";
        root.wifiErrorSsid = "";
        const e = wifiNetworks.find(x => x.ssid === ssid);
        if (!n.known && e && e.secure) {
            if (e.enterprise) {
                root.wifiErrorSsid = ssid;
                root.wifiError = "Enterprise (802.1X) networks must be set up in nm-connection-editor";
                return;
            }
            root.wifiPasswordFor = ssid;
            return;
        }
        root.wifiPasswordFor = "";
        root.wifiPendingSsid = ssid;
        n.connect();
    }

    function connectWifiPsk(ssid, psk) {
        const n = wifiObject(ssid);
        if (!n || !psk) return;
        root.wifiError = "";
        root.wifiErrorSsid = "";
        root.wifiPasswordFor = "";
        root.wifiPendingSsid = ssid;
        n.connectWithPsk(String(psk));
    }

    function cancelWifiPassword() { root.wifiPasswordFor = ""; }

    function disconnectWifi(ssid) {
        const n = wifiObject(ssid || wifiSsid);
        if (n) n.disconnect();
    }

    function forgetWifi(ssid) {
        const n = wifiObject(ssid);
        if (n && n.known) n.forget();
    }

    // connectionFailed is per-network: listen on every scanned network object
    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks : null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) {
                root.wifiErrorSsid = modelData.name;
                root.wifiError = root.failReasonLabel(reason);
                if (root.wifiPendingSsid === modelData.name) root.wifiPendingSsid = "";
                // wrong PSK on a network that isn't saved: ask again
                if (reason === ConnectionFailReason.NoSecrets && !modelData.known) root.wifiPasswordFor = modelData.name;
            }
            function onConnectedChanged() {
                if (modelData.connected && root.wifiPendingSsid === modelData.name) {
                    root.wifiPendingSsid = "";
                    if (root.wifiErrorSsid === modelData.name) { root.wifiError = ""; root.wifiErrorSsid = ""; }
                }
            }
        }
    }

    // Scanner: on while a connectivity UI is visible (or briefly after scanWifi()); off otherwise
    readonly property bool scannerWanted: wifiEnabled && (scanHold.running
        || ShellState.current === "network"
        || (ShellState.current === "control" && ShellState.wifiSelectorOpen))
    onScannerWantedChanged: if (wifiDevice) wifiDevice.scannerEnabled = scannerWanted
    onWifiDeviceChanged: if (wifiDevice) wifiDevice.scannerEnabled = scannerWanted
    Timer { id: scanHold; interval: 15000 }

    // ── Bluetooth ───────────────────────────────────────────────────────────
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: !!btAdapter && btAdapter.state !== BluetoothAdapterState.Blocked
    readonly property bool btEnabled: !!btAdapter && btAdapter.enabled
    readonly property bool btScanning: !!btAdapter && btAdapter.discovering
    readonly property string btReason: !btAdapter ? "No Bluetooth adapter"
        : (btAdapter.state === BluetoothAdapterState.Blocked ? "Blocked (rfkill)" : "")

    // One entry per address, from the default adapter only (a device seen by two adapters
    // doesn't show twice). Unnamed, unpaired advertisers are hidden: the user can't identify
    // them and they are the usual source of "ghost" entries during discovery.
    readonly property var btDevices: {
        if (!btAdapter) return [];
        const raw = btAdapter.devices ? btAdapter.devices.values : [];
        const seen = {};
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (!d || !d.address || seen[d.address]) continue;
            const named = !!d.deviceName && d.deviceName.length > 0
                && d.deviceName.replace(/-/g, ":").toUpperCase() !== d.address.toUpperCase();
            if (!named && !d.paired && !d.connected) continue;
            seen[d.address] = true;
            list.push({
                mac: d.address,
                name: d.name || d.address,
                icon: d.icon || "",
                connected: d.connected,
                paired: d.paired,
                pairing: d.pairing,
                trusted: d.trusted,
                busy: d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting,
                connState: d.state,
                batteryAvailable: d.batteryAvailable,
                battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1
            });
        }
        list.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name));
        return list;
    }
    readonly property string btConnectedName: {
        for (let i = 0; i < btDevices.length; i++) if (btDevices[i].connected) return btDevices[i].name;
        return "";
    }
    property string btError: ""
    property string btErrorMac: ""

    function btObject(mac) {
        if (!btAdapter || !mac) return null;
        const raw = btAdapter.devices ? btAdapter.devices.values : [];
        for (let i = 0; i < raw.length; i++) if (raw[i].address === mac) return raw[i];
        return null;
    }

    function toggleBluetooth() {
        if (!btAvailable) return;
        btAdapter.enabled = !btAdapter.enabled;
    }

    // Discovery runs for a bounded time (BlueZ discovery keeps the radio busy)
    function scanBluetooth() {
        if (!btAvailable || !btEnabled) return;
        btAdapter.discovering = true;
        btDiscoveryStop.restart();
    }
    function stopBluetoothScan() {
        btDiscoveryStop.stop();
        if (btAdapter && btAdapter.discovering) btAdapter.discovering = false;
    }
    Timer {
        id: btDiscoveryStop
        interval: 30000
        onTriggered: if (root.btAdapter) root.btAdapter.discovering = false
    }

    // Pair first when needed, then trust + connect once pairing completes
    property var btPendingConnect: ({})
    function connectBluetooth(mac) {
        const d = btObject(mac);
        if (!d) return;
        root.btError = "";
        root.btErrorMac = "";
        if (d.paired) {
            d.connect();
        } else {
            const p = Object.assign({}, root.btPendingConnect);
            p[mac] = true;
            root.btPendingConnect = p;
            d.pair();
        }
    }
    function disconnectBluetooth(mac) {
        const d = btObject(mac);
        if (d) d.disconnect();
    }
    function cancelPairBluetooth(mac) {
        const d = btObject(mac);
        if (d && d.pairing) d.cancelPair();
    }
    function forgetBluetooth(mac) {
        const d = btObject(mac);
        if (d) d.forget();
    }

    Instantiator {
        model: root.btAdapter ? root.btAdapter.devices : null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() {
                if (modelData.paired && root.btPendingConnect[modelData.address]) {
                    const p = Object.assign({}, root.btPendingConnect);
                    delete p[modelData.address];
                    root.btPendingConnect = p;
                    modelData.trusted = true;
                    modelData.connect();
                }
            }
            function onPairingChanged() {
                // pairing ended without a bond
                if (!modelData.pairing && !modelData.paired && root.btPendingConnect[modelData.address]) {
                    const p = Object.assign({}, root.btPendingConnect);
                    delete p[modelData.address];
                    root.btPendingConnect = p;
                    root.btErrorMac = modelData.address;
                    root.btError = "Pairing failed or was cancelled";
                }
            }
        }
    }

    Connections {
        target: ShellState
        function onCurrentChanged() {
            // discovery / password prompt never outlive the UI that started them
            if (ShellState.current !== "network" && ShellState.current !== "control") root.stopBluetoothScan();
            if (ShellState.current !== "network" && ShellState.current !== "control") root.wifiPasswordFor = "";
            if (ShellState.current === "control" || ShellState.current === "expanded") root.refresh();
        }
    }

    // ── Night Light (dynamite-ctl) ──────────────────────────────────────────
    property bool nightLightAvailable: false
    property bool nightLightEnabled: false
    property string nightLightTool: ""
    property string nightLightReason: ""
    readonly property bool busy: actionProc.running

    function applyNightLight(n) {
        if (!n) return;
        root.nightLightAvailable = Boolean(n.available);
        root.nightLightEnabled = Boolean(n.enabled);
        root.nightLightTool = n.tool || "";
        root.nightLightReason = n.reason || "";
    }

    // Wi-Fi / Bluetooth are live; refresh() only re-reads Night Light
    function refresh() {
        if (!nlProc.running) nlProc.running = true;
    }

    function toggleNightLight() {
        if (!nightLightAvailable || actionProc.running) return;
        actionProc.running = true;
    }

    Process {
        id: nlProc
        command: [ThemeService.ctlPath, "nightlight", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.applyNightLight(JSON.parse(text)); } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        command: [ThemeService.ctlPath, "nightlight", "toggle"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.applyNightLight(JSON.parse(text)); } catch (e) {}
            }
        }
    }

    Component.onCompleted: refresh()
}

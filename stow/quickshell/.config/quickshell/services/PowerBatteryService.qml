pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../state"

Singleton {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: dev !== null && Boolean(dev.isLaptopBattery) && Boolean(dev.isPresent)

    readonly property int percentage: {
        if (!dev || !dev.ready) return 100;
        const raw = Number(dev.percentage);
        if (isNaN(raw)) return 100;
        // Quickshell UPowerDevice exposes 0.0..1.0 normalized ratio
        const pct = raw <= 1.0 ? raw * 100.0 : raw;
        return Math.max(0, Math.min(100, Math.round(pct)));
    }

    readonly property bool charging: {
        if (!dev) return false;
        return dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge;
    }

    readonly property bool onBattery: UPower.onBattery

    readonly property string statusText: {
        if (!hasBattery) return "AC Power";
        if (dev.state === UPowerDeviceState.FullyCharged) return "Charged";
        if (dev.state === UPowerDeviceState.Charging) return "Charging";
        if (dev.state === UPowerDeviceState.Discharging) return "On battery";
        return onBattery ? "On battery" : "Plugged in";
    }

    readonly property string batteryGlyph: {
        if (!hasBattery) return "󰚥";
        if (charging) return "󰂄";
        if (percentage >= 90) return "󰁹";
        if (percentage >= 70) return "󰂀";
        if (percentage >= 50) return "󰁾";
        if (percentage >= 25) return "󰁼";
        return "󰁺";
    }

    readonly property string profileLabel: {
        const p = PowerProfiles.profile;
        if (p === PowerProfile.Performance) return "Performance";
        if (p === PowerProfile.PowerSaver) return "Power Saver";
        return "Balanced";
    }

    function cyclePowerProfile() {
        const p = PowerProfiles.profile;
        if (p === PowerProfile.PowerSaver) {
            PowerProfiles.profile = PowerProfile.Balanced;
        } else if (p === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile) {
            PowerProfiles.profile = PowerProfile.Performance;
        } else {
            PowerProfiles.profile = PowerProfile.PowerSaver;
        }
    }

    function lockSession() {
        ShellState.closeAll();
        Quickshell.execDetached(["hyprlock"]);
    }

    function suspendSession() {
        ShellState.closeAll();
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function logoutSession() {
        ShellState.closeAll();
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exit()"]);
    }

    function rebootSystem() {
        ShellState.closeAll();
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function shutdownSystem() {
        ShellState.closeAll();
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }
}

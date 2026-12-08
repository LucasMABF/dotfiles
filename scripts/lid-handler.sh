#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-close}"
VIRTUAL="macintosh"
INTERNAL="eDP-1"
CTL="/home/dan/dotfiles/scripts/dynamite-ctl"

case "$ACTION" in
    close)
        if ! hyprctl monitors all -j | grep -q "\"name\": \"${VIRTUAL}\""; then
            hyprctl output create headless "$VIRTUAL" >/dev/null 2>&1 || true
            sleep 0.2
        fi
        # Promote macintosh to standalone output BEFORE disabling eDP-1 so Wayland never drops to 0 outputs
        hyprctl eval 'hl.monitor({ output = "macintosh", mode = "2560x1600@60", position = "0x0", scale = 2 })' >/dev/null 2>&1 || true
        sleep 0.15
        hyprctl reload config-only >/dev/null 2>&1 || true
        sleep 0.2
        "$CTL" wallpaper restore >/dev/null 2>&1 || true
        loginctl lock-session || true
        pidof hyprlock >/dev/null 2>&1 || uwsm-app -- hyprlock &
        ;;
    open)
        # Wake eDP-1 first while macintosh is still active so Wayland never drops to 0 outputs
        hyprctl eval 'hl.monitor({ output = "eDP-1", mode = "3200x1800@60", position = "0x0", scale = 2 })' >/dev/null 2>&1 || true
        hyprctl dispatch 'hl.dsp.dpms("on")' >/dev/null 2>&1 || true
        sleep 0.35
        hyprctl reload config-only >/dev/null 2>&1 || true
        sleep 0.2
        "$CTL" wallpaper restore >/dev/null 2>&1 || true
        ;;
    *)
        echo "Usage: $0 [close|open]" >&2
        exit 1
        ;;
esac

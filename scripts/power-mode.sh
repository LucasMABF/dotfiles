#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${HOME}/.local/state/dynamite"
mkdir -p "$STATE_DIR"
MODE_FILE="${STATE_DIR}/power-mode"
MODE="${1:-toggle}"

if [[ "$MODE" == "toggle" ]]; then
    CUR="$(cat "$MODE_FILE" 2>/dev/null || echo "notebook")"
    if [[ "$CUR" == "server" ]]; then
        MODE="notebook"
    else
        MODE="server"
    fi
fi

case "$MODE" in
    server)
        echo "server" > "$MODE_FILE"
        powerprofilesctl set balanced 2>/dev/null || true
        systemctl --user start sunshine 2>/dev/null || true
        notify-send "Power Mode: Server" "Always-on lid-closed Moonlight mode active" 2>/dev/null || true
        ;;
    notebook)
        echo "notebook" > "$MODE_FILE"
        powerprofilesctl set power-saver 2>/dev/null || true
        notify-send "Power Mode: Notebook" "Power-saver profile active for battery life" 2>/dev/null || true
        ;;
    status)
        cat "$MODE_FILE" 2>/dev/null || echo "notebook"
        ;;
    *)
        echo "Usage: $0 [server|notebook|toggle|status]" >&2
        exit 1
        ;;
esac

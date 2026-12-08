#!/usr/bin/env bash
# Opens a local web dashboard (OpenClaw, Sunshine, etc.) in a SINGLE Zen Browser window:
#  1. If a window whose title matches MATCH_PATTERN is already open, focuses it instead of duplicating.
#  2. If Zen Browser is already running, opens a tab in the running instance (--new-tab).
#  3. If Zen Browser is closed (cold start), uses --new-window <URL> to bypass Zen's
#     Little-Window external router (which otherwise opens BOTH a blank main window AND Little Zen).
set -euo pipefail

MATCH="${1:-OpenClaw}"
URL="${2:-http://127.0.0.1:18789}"
ZEN_BIN="/home/dan/.local/bin/zen-browser"

if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    EXISTING="$(hyprctl clients -j 2>/dev/null | jq -r --arg m "$MATCH" '
        map(select((.title // "" | ascii_downcase) | contains($m | ascii_downcase)))
        | first // empty
        | "\(.address)|\(.workspace.id)|\(.workspace.name)"
    ')"
    if [[ -n "$EXISTING" ]]; then
        ADDR="${EXISTING%%|*}"
        REST="${EXISTING#*|}"
        WS_ID="${REST%%|*}"
        WS_NAME="${REST#*|}"
        if [[ "$WS_NAME" == special:* ]]; then
            SPEC="${WS_NAME#special:}"
            hyprctl dispatch "hl.dsp.workspace.toggle_special('${SPEC}')" >/dev/null 2>&1 || true
        elif [[ "$WS_ID" =~ ^[0-9]+$ ]] && (( WS_ID > 0 )); then
            hyprctl dispatch "hl.dsp.focus({ workspace = ${WS_ID} })" >/dev/null 2>&1 || true
        fi
        hyprctl dispatch "hl.dsp.window.focus({ address = '${ADDR}' })" >/dev/null 2>&1 || true
        exit 0
    fi

    HAS_ZEN="$(hyprctl clients -j 2>/dev/null | jq -r 'map(select(.class == "zen")) | length')"
    if [[ "${HAS_ZEN:-0}" -gt 0 ]]; then
        exec uwsm-app -- "$ZEN_BIN" --new-tab "$URL"
    fi
fi

exec uwsm-app -- "$ZEN_BIN" --new-window "$URL"

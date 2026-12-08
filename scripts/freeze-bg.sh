#!/usr/bin/env bash
set -euo pipefail

# Toggle SIGSTOP/SIGCONT on the currently focused window PID (or move to special:minimize & freeze)
PID="$(hyprctl activewindow -j | python3 -c 'import sys,json; print(json.load(sys.stdin).get("pid", ""))')"
TITLE="$(hyprctl activewindow -j | python3 -c 'import sys,json; print(json.load(sys.stdin).get("title", "App"))')"
[[ -z "$PID" ]] && exit 0

STATE="$(ps -o state= -p "$PID" | tr -d " ")"
if [[ "$STATE" == "T" ]]; then
    kill -CONT "$PID"
    notify-send "Process Resumed" "$TITLE (PID $PID)" 2>/dev/null || true
else
    hyprctl dispatch movetoworkspacesilent special:minimize >/dev/null 2>&1 || true
    kill -STOP "$PID"
    notify-send "Process Minimized & Paused" "$TITLE (PID $PID) frozen to save CPU/RAM" 2>/dev/null || true
fi

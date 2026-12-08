#!/usr/bin/env bash
set -euo pipefail

INTERNAL="eDP-1"
EXTERNAL="$(hyprctl monitors all -j | python3 -c '
import sys, json
mons = json.load(sys.stdin)
for m in mons:
    name = m.get("name", "")
    if name and name != "eDP-1" and not name.startswith("HEADLESS-"):
        print(name)
        break
')"

if [[ -z "${EXTERNAL}" ]]; then
    notify-send "Display" "Nenhum monitor externo conectado." 2>/dev/null || true
fi

CHOICE="$(printf "Estender (Extend)\nEspelhar (Mirror)\nSomente notebook (%s)\nSomente externo (%s)" "$INTERNAL" "${EXTERNAL:-N/A}" | rofi -dmenu -i -p "Display")"

case "$CHOICE" in
    "Estender (Extend)")
        hyprctl eval "hl.monitor({ output = \"$INTERNAL\", disabled = false, position = \"auto\", scale = 2 })"
        [[ -n "$EXTERNAL" ]] && hyprctl eval "hl.monitor({ output = \"$EXTERNAL\", disabled = false, position = \"auto\" })"
        ;;
    "Espelhar (Mirror)")
        [[ -n "$EXTERNAL" ]] && hyprctl eval "hl.monitor({ output = \"$EXTERNAL\", disabled = false, mirror = \"$INTERNAL\" })"
        ;;
    "Somente notebook"*)
        hyprctl eval "hl.monitor({ output = \"$INTERNAL\", disabled = false, position = \"auto\", scale = 2 })"
        [[ -n "$EXTERNAL" ]] && hyprctl eval "hl.monitor({ output = \"$EXTERNAL\", disabled = true })"
        ;;
    "Somente externo"*)
        if [[ -n "$EXTERNAL" ]]; then
            hyprctl eval "hl.monitor({ output = \"$EXTERNAL\", disabled = false, position = \"auto\" })"
            hyprctl eval "hl.monitor({ output = \"$INTERNAL\", disabled = true })"
        fi
        ;;
esac

#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-region}"
DIR="${HOME}/Pictures/screenshots"
mkdir -p "$DIR"
FILE="${DIR}/screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"

case "$MODE" in
    full)
        grim - | tee "$FILE" | wl-copy
        notify-send "Screenshot" "Tela salva e copiada: $(basename "$FILE")" 2>/dev/null || true
        ;;
    region)
        GEOM="$(slurp)" || exit 0
        [[ -z "$GEOM" ]] && exit 0
        grim -g "$GEOM" - | tee "$FILE" | wl-copy
        notify-send "Screenshot" "Região salva e copiada: $(basename "$FILE")" 2>/dev/null || true
        ;;
    annotate)
        GEOM="$(slurp)" || exit 0
        [[ -z "$GEOM" ]] && exit 0
        grim -g "$GEOM" - | satty --filename - --output-filename "$FILE" --copy-command wl-copy
        ;;
    *)
        echo "Usage: $0 [full|region|annotate]" >&2
        exit 1
        ;;
esac

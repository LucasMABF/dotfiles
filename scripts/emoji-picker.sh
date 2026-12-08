#!/usr/bin/env bash
set -euo pipefail

# emoji-picker.sh — Opens rofimoji (with Rofi styling + wl-copy + wtype auto-paste when available),
# or falls back gracefully to a built-in searchable Unicode emoji list via rofi -dmenu + wl-copy.

if command -v rofimoji >/dev/null 2>&1; then
    ACTION="copy"
    if command -v wtype >/dev/null 2>&1; then
        ACTION="type copy"
    fi
    # shellcheck disable=SC2086
    exec rofimoji --selector rofi --clipboarder wl-copy --action ${ACTION}
fi

# Built-in fallback before rofimoji package installation completes
CHOICE="$(python3 - <<'PY' | rofi -dmenu -i -p "Emoji"
import unicodedata

RANGES = [
    (0x1F600, 0x1F64F),  # Emoticons
    (0x1F300, 0x1F5FF),  # Misc Symbols and Pictographs
    (0x1F680, 0x1F6FF),  # Transport and Map
    (0x1F900, 0x1F9FF),  # Supplemental Symbols and Pictographs
    (0x2600,  0x26FF),   # Misc symbols
    (0x2700,  0x27BF),   # Dingbats
]
for start, end in RANGES:
    for cp in range(start, end + 1):
        ch = chr(cp)
        name = unicodedata.name(ch, "")
        if name:
            print(f"{ch}  {name.lower()}")
PY
)"

[[ -z "${CHOICE}" ]] && exit 0
EMOJI="${CHOICE%% *}"
printf '%s' "${EMOJI}" | wl-copy
if command -v wtype >/dev/null 2>&1; then
    wtype "${EMOJI}" 2>/dev/null || true
fi
notify-send "Emoji copiado" "${EMOJI} copiado para a área de transferência" 2>/dev/null || true

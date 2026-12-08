#!/usr/bin/env bash
set -euo pipefail

ADDR="$(hyprctl clients -j | python3 -c '
import sys, json
for c in json.load(sys.stdin):
    cls = (c.get("class") or "").lower()
    init = (c.get("initialClass") or "").lower()
    title = (c.get("title") or "").lower()
    if "spotify" in cls or "spotify" in init or title == "spotify":
        print(c.get("address", ""))
        break
')"

if [[ -n "$ADDR" ]]; then
    hyprctl dispatch focuswindow "address:$ADDR"
else
    uwsm-app -- spotify-launcher &
fi

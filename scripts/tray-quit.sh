#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:-}"
[[ -z "$TARGET" ]] && exit 0
KEY="$(printf '%s' "$TARGET" | tr '[:upper:]' '[:lower:]')"

case "$KEY" in
    sunshine)
        systemctl --user stop sunshine.service 2>/dev/null || true
        pkill -x sunshine 2>/dev/null || true
        ;;
    tailscale)
        if [[ -S "/run/user/$(id -u)/tailscaled.sock" && -x "$HOME/.local/opt/tailscale/tailscale" ]]; then
            "$HOME/.local/opt/tailscale/tailscale" --socket="/run/user/$(id -u)/tailscaled.sock" down 2>/dev/null || true
        else
            /usr/bin/tailscale down 2>/dev/null || true
        fi
        ;;
    openclaw)
        systemctl --user stop openclaw-gateway.service 2>/dev/null || true
        pkill -f "openclaw/dist/index.js gateway" 2>/dev/null || true
        ;;
    discord|vesktop)
        pkill -i discord 2>/dev/null || true
        pkill -i vesktop 2>/dev/null || true
        ;;
    spotify|spotify-client)
        pkill -i spotify 2>/dev/null || true
        ;;
    antigravity)
        pkill -f "Antigravity-x64/antigravity" 2>/dev/null || true
        ;;
    obs)
        pkill -x obs 2>/dev/null || true
        ;;
    *)
        pkill -i "$KEY" 2>/dev/null || true
        ;;
esac

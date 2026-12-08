#!/usr/bin/env bash
# Smart Tailscale CLI wrapper: targets active user-space tailscaled socket when running,
# falling back to system /usr/bin/tailscale seamlessly.
set -euo pipefail

USER_SOCK="/run/user/$(id -u)/tailscaled.sock"
USER_BIN="$HOME/.local/opt/tailscale/tailscale"

if [[ -S "$USER_SOCK" && -x "$USER_BIN" ]]; then
    exec "$USER_BIN" --socket="$USER_SOCK" "$@"
fi

exec /usr/bin/tailscale "$@"

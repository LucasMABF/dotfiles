#!/usr/bin/env bash
# dynamite-session.sh — Starts or reloads the Dynamite Quickshell environment cleanly.
# Ensures Wayland/Hyprland/D-Bus env vars, PNG thumbnails, active theme, awww wallpaper,
# notify-send CLI availability, and single-instance Quickshell with zero daemon conflicts.

set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/dotfiles/scripts:$PATH"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -S "$XDG_RUNTIME_DIR/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi

if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
    for sock in "$XDG_RUNTIME_DIR"/wayland-*; do
        [[ -S "$sock" ]] || continue
        export WAYLAND_DISPLAY="$(basename "$sock")"
        break
    done
fi

if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -d "$XDG_RUNTIME_DIR/hypr" ]]; then
    for inst in "$XDG_RUNTIME_DIR"/hypr/*; do
        [[ -S "$inst/.socket.sock" ]] || continue
        export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$inst")"
        break
    done
fi

# Ensure user-space notify-send wrapper exists only if neither system binary nor Stow symlink is present
if [[ ! -e "$HOME/.local/bin/notify-send" && ! -x /usr/bin/notify-send && -x "$HOME/dotfiles/scripts/notify-send" ]]; then
    mkdir -p "$HOME/.local/bin"
    ln -s "../../arch_dotfiles/stow/scripts/.local/bin/notify-send" "$HOME/.local/bin/notify-send"
fi

# Ensure single Polkit authentication agent and GNOME Keyring secrets component (when installed)
if systemctl --user list-unit-files hyprpolkitagent.service >/dev/null 2>&1; then
    systemctl --user start --no-block hyprpolkitagent.service 2>/dev/null || true
elif [[ -x /usr/lib/hyprpolkitagent/hyprpolkitagent ]]; then
    pgrep -x hyprpolkitagent >/dev/null || (/usr/lib/hyprpolkitagent/hyprpolkitagent >/dev/null 2>&1 &)
fi

if command -v gnome-keyring-daemon >/dev/null 2>&1; then
    pgrep -x gnome-keyring-d >/dev/null || (gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1 || true)
fi

# 1. Stop conflicting status bar and notification daemons so NotificationServer owns org.freedesktop.Notifications
systemctl --user stop waybar.service swaync.service mako.service dunst.service 2>/dev/null || true
systemctl --user disable waybar.service 2>/dev/null || true
pkill -x waybar 2>/dev/null || true
pkill -x swaync 2>/dev/null || true
pkill -x mako 2>/dev/null || true
pkill -x dunst 2>/dev/null || true

# 2. Ensure state, all 7 theme palettes & PNG thumbnails are synced
"$HOME/dotfiles/scripts/dynamite-ctl" sync-theme-files
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dynamite"
if [[ ! -f "$STATE_DIR/active-theme.json" ]]; then
    ACTIVE_T="$("$HOME/dotfiles/scripts/dynamite-ctl" theme get | python3 -c 'import sys,json; print(json.load(sys.stdin).get("activeTheme","sapphire"))' 2>/dev/null || echo "sapphire")"
    "$HOME/dotfiles/scripts/dynamite-ctl" theme apply "$ACTIVE_T" >/dev/null
fi

# 3. Ensure wallpaper daemon is running, ready, and displaying the active wallpaper on all outputs
pgrep -x awww-daemon >/dev/null || (awww-daemon >/dev/null 2>&1 &)
"$HOME/dotfiles/scripts/dynamite-ctl" wallpaper restore >/dev/null || true

# 4. Ensure clipboard history watchers (with critical-secret filter) & headless Wayland IME (fcitx5) are running
pgrep -f "cliphist-store-safe.sh" >/dev/null || {
    pkill -f "wl-paste --type text --watch cliphist store" 2>/dev/null || true
    wl-paste --type text --watch "$HOME/dotfiles/scripts/cliphist-store-safe.sh" >/dev/null 2>&1 &
}
pgrep -f "wl-paste --type image" >/dev/null || (wl-paste --type image --watch cliphist store >/dev/null 2>&1 &)
if command -v fcitx5 >/dev/null 2>&1; then
    pgrep -x fcitx5 >/dev/null || (fcitx5 -d --disable=classicui,notifications >/dev/null 2>&1 &)
fi
systemctl --user start hypr-touch-gestures.service 2>/dev/null || true

# 5. Start or restart Quickshell cleanly (idempotent with -n / --no-duplicate)
if command -v quickshell >/dev/null 2>&1; then
    if [[ "${1:-}" == "--restart" ]]; then
        quickshell kill 2>/dev/null || pkill -x quickshell 2>/dev/null || true
        sleep 0.35
    fi
    quickshell -n -d </dev/null >/dev/null 2>&1 || true
fi

# 6. Ensure headless macintosh output exists (mirrors eDP-1 when lid open, sole display when lid closed) & start Sunshine
if command -v hyprctl >/dev/null 2>&1; then
    if ! hyprctl monitors all -j 2>/dev/null | grep -q '"name": "macintosh"'; then
        hyprctl output create headless macintosh >/dev/null 2>&1 || true
        hyprctl reload config-only >/dev/null 2>&1 || true
    fi
fi

systemctl --user start sunshine.service 2>/dev/null || (pgrep -x sunshine >/dev/null || (WAYLAND_DISPLAY=wayland-1 sunshine >/dev/null 2>&1 &))

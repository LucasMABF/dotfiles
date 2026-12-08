#!/usr/bin/env bash
# install-dotfiles.sh — Idempotent symlink installer, validator, and backup helper
# Respects XDG_CONFIG_HOME, ZDOTDIR, relative symlinks, and safe backups.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
ZSH_DEST_DIR="${ZDOTDIR:-$HOME}"
BACKUP_ROOT="$STATE_HOME/dotfiles-backups/install-$(date +%Y%m%d-%H%M%S)"
BACKUP_CREATED=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [--apply | --verify | --restore <backup_dir>]

Options:
  --apply                 Create/update all symlinks idempotently (default)
  --verify                Verify all symlinks resolve cleanly with zero broken links
  --restore <backup_dir>  Restore files/links recorded in <backup_dir>
EOF
}

ensure_backup_dir() {
    if [[ $BACKUP_CREATED -eq 0 ]]; then
        mkdir -p "$BACKUP_ROOT"
        BACKUP_CREATED=1
        echo "[backup] Saving overwritten files/links to: $BACKUP_ROOT"
    fi
}

# link_item <abs_source_in_dotfiles> <abs_destination>
link_item() {
    local src="$1"
    local dst="$2"

    if [[ ! -e "$src" ]]; then
        echo "[error] Source does not exist: $src" >&2
        return 1
    fi

    mkdir -p "$(dirname "$dst")"
    local rel_src
    rel_src="$(realpath --relative-to="$(dirname "$dst")" "$src")"

    # Already points to the exact same resolved file -> idempotent no-op!
    if [[ -L "$dst" ]]; then
        local cur_resolved=""
        cur_resolved="$(readlink -f "$dst" 2>/dev/null || true)"
        local src_resolved
        src_resolved="$(readlink -f "$src")"
        if [[ "$cur_resolved" == "$src_resolved" ]]; then
            local cur_raw
            cur_raw="$(readlink "$dst")"
            if [[ "$cur_raw" == "$rel_src" ]]; then
                return 0
            fi
        fi
        ensure_backup_dir
        local safe_name="${dst#$HOME/}"
        safe_name="${safe_name//\//__}"
        echo "LINK|$dst|$(readlink "$dst")" >> "$BACKUP_ROOT/replaced_links.txt"
        rm -f "$dst"
    elif [[ -e "$dst" ]]; then
        ensure_backup_dir
        local rel_home="${dst#$HOME/}"
        mkdir -p "$BACKUP_ROOT/$(dirname "$rel_home")"
        mv "$dst" "$BACKUP_ROOT/$rel_home"
    fi

    ln -s "$rel_src" "$dst"
    echo "[linked] $dst -> $rel_src"
}

verify_links() {
    local active_theme="sapphire"
    if [[ -f "$STATE_HOME/dynamite/state.json" ]]; then
        active_theme="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("activeTheme","sapphire"))' "$STATE_HOME/dynamite/state.json" 2>/dev/null || echo "sapphire")"
    fi

    local targets=(
        "$ZSH_DEST_DIR/.zshrc"
        "$CONFIG_HOME/hypr/hyprland.lua"
        "$CONFIG_HOME/hypr/keybinds.lua"
        "$CONFIG_HOME/hypr/theme.lua"
        "$CONFIG_HOME/hypr/theme.conf"
        "$CONFIG_HOME/hypr/hyprlock.conf"
        "$CONFIG_HOME/hypr/hyprlock_init.conf"
        "$CONFIG_HOME/hypr/hyprlock_background.conf"
        "$CONFIG_HOME/hypr/hypridle.conf"
        "$CONFIG_HOME/hypr/.luarc.json"
        "$CONFIG_HOME/quickshell"
        "$CONFIG_HOME/kitty/kitty.conf"
        "$CONFIG_HOME/kitty/theme.conf"
        "$CONFIG_HOME/starship.toml"
        "$CONFIG_HOME/systemd/user/openclaw-always-on.service"
    )

    local errors=0
    for t in "${targets[@]}"; do
        if [[ ! -L "$t" ]]; then
            echo "[FAIL] Not a symlink: $t" >&2
            errors=$((errors + 1))
        elif [[ ! -e "$t" ]]; then
            echo "[FAIL] Broken symlink: $t -> $(readlink "$t")" >&2
            errors=$((errors + 1))
        else
            echo "[OK]   $t -> $(readlink "$t")"
        fi
    done

    if [[ $errors -gt 0 ]]; then
        echo "[verify] FAILED with $errors error(s)." >&2
        return 1
    fi
    echo "[verify] All ${#targets[@]} symlinks verified cleanly (active theme: $active_theme)."
    return 0
}

restore_backup() {
    local bdir="$1"
    if [[ ! -d "$bdir" ]]; then
        echo "[error] Backup directory not found: $bdir" >&2
        return 1
    fi

    echo "[restore] Stopping Quickshell if running..."
    pkill -x quickshell 2>/dev/null || true
    rm -f "$CONFIG_HOME/quickshell"

    if [[ -f "$bdir/meta/manifest.txt" ]]; then
        echo "[restore] Restoring from manifest $bdir/meta/manifest.txt..."
        [[ -d "$bdir/dotfiles_zshrc_orig" ]] && cp -a "$bdir/dotfiles_zshrc_orig/." "$DOTFILES_DIR/zshrc/"
        [[ -d "$bdir/dotfiles_hyprland_orig" ]] && cp -a "$bdir/dotfiles_hyprland_orig/." "$DOTFILES_DIR/hyprland/"
        [[ -d "$bdir/dotfiles_scripts_orig" ]] && cp -a "$bdir/dotfiles_scripts_orig/." "$DOTFILES_DIR/scripts/"

        while IFS='|' read -r kind path target; do
            [[ "$kind" =~ ^# || -z "$kind" ]] && continue
            case "$kind" in
                LINK|SUBLINK)
                    mkdir -p "$(dirname "$path")"
                    rm -rf "$path"
                    ln -s "$target" "$path"
                    ;;
            esac
        done < "$bdir/meta/manifest.txt"

        [[ -d "$bdir/config/gtk-3.0" ]] && cp -a "$bdir/config/gtk-3.0/." "$CONFIG_HOME/gtk-3.0/"
        [[ -d "$bdir/config/gtk-4.0" ]] && cp -a "$bdir/config/gtk-4.0/." "$CONFIG_HOME/gtk-4.0/"

        systemctl --user enable --now waybar.service 2>/dev/null || true
        pgrep -x swaync >/dev/null || (uwsm-app -- swaync >/dev/null 2>&1 &)
        command -v hyprctl >/dev/null && hyprctl reload >/dev/null 2>&1 || true
        echo "[restore] Pre-Dynamite environment restored."
        return 0
    fi

    echo "[error] No manifest.txt found in $bdir" >&2
    return 1
}

apply_all() {
    chmod +x "$DOTFILES_DIR/scripts/dynamite-ctl" "$DOTFILES_DIR/scripts/dynamite-session.sh" "$DOTFILES_DIR/scripts/notify-send"
    "$DOTFILES_DIR/scripts/dynamite-ctl" sync-theme-files

    if [[ ! -x /usr/bin/notify-send ]]; then
        link_item "$DOTFILES_DIR/scripts/notify-send" "$HOME/.local/bin/notify-send"
    fi

    local active_theme="sapphire"
    if [[ -f "$STATE_HOME/dynamite/state.json" ]]; then
        active_theme="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("activeTheme","sapphire"))' "$STATE_HOME/dynamite/state.json" 2>/dev/null || echo "sapphire")"
    fi
    [[ -d "$DOTFILES_DIR/dynamite/themes/$active_theme" ]] || active_theme="sapphire"

    # Zsh
    link_item "$DOTFILES_DIR/zshrc/.zshrc" "$ZSH_DEST_DIR/.zshrc"

    # Hyprland & Hyprlock
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/hyprland.lua" "$CONFIG_HOME/hypr/hyprland.lua"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/keybinds.lua" "$CONFIG_HOME/hypr/keybinds.lua"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/.luarc.json" "$CONFIG_HOME/hypr/.luarc.json"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/hyprlock.conf" "$CONFIG_HOME/hypr/hyprlock.conf"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/hyprlock_init.conf" "$CONFIG_HOME/hypr/hyprlock_init.conf"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/hyprlock_background.conf" "$CONFIG_HOME/hypr/hyprlock_background.conf"
    link_item "$DOTFILES_DIR/hyprland/.config/hypr/hypridle.conf" "$CONFIG_HOME/hypr/hypridle.conf"
    link_item "$DOTFILES_DIR/dynamite/themes/$active_theme/hypr-theme.lua" "$CONFIG_HOME/hypr/theme.lua"
    link_item "$DOTFILES_DIR/dynamite/themes/$active_theme/hyprlock-theme.conf" "$CONFIG_HOME/hypr/theme.conf"

    # Quickshell
    mkdir -p "$DOTFILES_DIR/quickshell/.config/quickshell"
    link_item "$DOTFILES_DIR/quickshell/.config/quickshell" "$CONFIG_HOME/quickshell"

    # Kitty
    link_item "$DOTFILES_DIR/kitty/.config/kitty/kitty.conf" "$CONFIG_HOME/kitty/kitty.conf"
    link_item "$DOTFILES_DIR/dynamite/themes/$active_theme/kitty-theme.conf" "$CONFIG_HOME/kitty/theme.conf"

    # Starship
    link_item "$DOTFILES_DIR/dynamite/themes/$active_theme/starship.toml" "$CONFIG_HOME/starship.toml"

    # Systemd user Always-On inhibitor unit
    link_item "$DOTFILES_DIR/systemd/.config/systemd/user/openclaw-always-on.service" "$CONFIG_HOME/systemd/user/openclaw-always-on.service"

    # Initialize runtime state & active theme payload
    "$DOTFILES_DIR/scripts/dynamite-ctl" theme apply "$active_theme" >/dev/null
}

case "${1:---apply}" in
    --apply)
        apply_all
        verify_links
        ;;
    --verify)
        verify_links
        ;;
    --restore)
        if [[ $# -lt 2 ]]; then
            echo "[error] --restore requires <backup_dir>" >&2
            exit 1
        fi
        restore_backup "$2"
        ;;
    -h|--help)
        usage
        ;;
    *)
        usage >&2
        exit 1
        ;;
esac

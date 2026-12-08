#!/usr/bin/env bash
# Opens Dynamite Quickshell theme selector, falling back to Rofi + dynamite-ctl
if "$HOME/.local/bin/qs" ipc call island themes >/dev/null 2>&1 || qs ipc call island themes >/dev/null 2>&1; then
    exit 0
fi
theme=$(printf "obsidian\nemerald\nsapphire\n" | rofi -dmenu -i -p "Select theme:" 2>/dev/null)
[[ -n "$theme" ]] && "$HOME/dotfiles/scripts/dynamite-ctl" theme apply "$theme"

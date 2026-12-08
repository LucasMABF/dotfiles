#!/usr/bin/env bash
# Opens Dynamite Quickshell wallpaper picker, falling back to Rofi + dynamite-ctl
if "$HOME/.local/bin/qs" ipc call island wallpapers >/dev/null 2>&1 || qs ipc call island wallpapers >/dev/null 2>&1; then
    exit 0
fi
wallpaper=$(find "$HOME/dotfiles/wallpapers/" -maxdepth 1 -type f -printf "%f\n" | sort | rofi -dmenu -i -p "Select wallpaper:" 2>/dev/null)
[[ -n "$wallpaper" ]] && "$HOME/dotfiles/scripts/dynamite-ctl" wallpaper set "$wallpaper"

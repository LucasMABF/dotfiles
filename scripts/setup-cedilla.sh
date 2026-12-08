#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/fcitx5"
cat << 'EOF' > "$HOME/.config/fcitx5/profile"
[Groups/0]
Name=Default
Default Layout=us-intl
DefaultIM=keyboard-us-intl

[Groups/0/Items/0]
Name=keyboard-us-intl
Layout=

[Groups/0/Items/1]
Name=keyboard-br
Layout=

[GroupOrder]
0=Default
EOF

for flags_file in "$HOME/.config/electron-flags.conf" "$HOME/.config/chrome-flags.conf" "$HOME/.config/code-flags.conf"; do
    cat << 'EOF' > "$flags_file"
--ozone-platform-hint=auto
--enable-wayland-ime
EOF
done

if [[ -f "$HOME/.local/share/applications/antigravity.desktop" ]]; then
    sed -i 's|--ozone-platform=wayland |--ozone-platform=wayland --enable-wayland-ime |g' "$HOME/.local/share/applications/antigravity.desktop"
fi

hyprctl reload config-only

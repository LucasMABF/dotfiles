#!/usr/bin/env bash
# apply-always-on-etc.sh — Installs /etc drop-ins for Always-On Homelab Mode (requires sudo)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> [1/4] Garantindo Linger=yes para o usuário $USER..."
sudo loginctl enable-linger "$USER"

echo "==> [2/4] Instalando /etc/systemd/logind.conf.d/99-openclaw-always-on.conf..."
sudo install -Dm644 \
    "$DOTFILES_DIR/system/etc/systemd/logind.conf.d/99-openclaw-always-on.conf" \
    /etc/systemd/logind.conf.d/99-openclaw-always-on.conf

echo "==> [3/4] Recarregando systemd-logind via SIGHUP (sem derrubar a sessão gráfica)..."
sudo systemctl kill -s HUP systemd-logind

echo "==> [4/4] Instalando /etc/NetworkManager/conf.d/default-wifi-powersave-on.conf e recarregando NM..."
sudo install -Dm644 \
    "$DOTFILES_DIR/system/etc/NetworkManager/conf.d/default-wifi-powersave-on.conf" \
    /etc/NetworkManager/conf.d/default-wifi-powersave-on.conf
sudo nmcli general reload

echo ""
echo "=== Validação Final ==="
loginctl show-user "$USER" | grep Linger
echo "--- /etc/systemd/logind.conf.d/99-openclaw-always-on.conf ---"
cat /etc/systemd/logind.conf.d/99-openclaw-always-on.conf
echo "--- /etc/NetworkManager/conf.d/default-wifi-powersave-on.conf ---"
cat /etc/NetworkManager/conf.d/default-wifi-powersave-on.conf
systemctl --user is-active openclaw-gateway.service

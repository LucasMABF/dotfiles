#!/usr/bin/env bash
set -euo pipefail

# install-missing-packages.sh — Idempotent installer for missing packages across Etapas 02–12.
# Uses `sudo pacman -S --needed` for official Arch repositories and `yay -S --needed` for AUR packages.
# Preserves all existing packages and desktop shell (Quickshell Dynamite).

OFFICIAL_PKGS=(
    # Etapa 02 — Base, kernel LTS fallback, Intel Vulkan, Wayland Qt & Polkit/Keyring
    linux-lts
    vulkan-intel
    hyprpolkitagent
    gnome-keyring
    qt6-wayland
    qt5-wayland
    hypridle

    # Etapa 07 — Cursor packaging helpers
    xorg-xcursorgen
    python-pillow

    # Etapa 03 — Audio, Brightness & Bluetooth GUI helper
    pipewire-alsa
    brightnessctl
    blueman

    # Etapa 04 — Files, PDF, Archives, Thumbnails, Office & Flatpak
    okular
    yazi
    file-roller
    tumbler
    ffmpegthumbnailer
    poppler-glib
    libreoffice-fresh
    flatpak

    # Etapa 05 — Emoji picker
    rofimoji
    wtype

    # Etapa 06 — Fonts, Icons & Qt Theming
    noto-fonts
    ttf-jetbrains-mono-nerd
    papirus-icon-theme
    qt6ct
    kvantum

    # Etapa 08 — Screen recording & capture
    obs-studio

    # Etapa 10 — Cross-device integration (iPhone, iPad, macOS, Windows)
    kdeconnect
    syncthing

    # Etapa 11 — Vaultwarden container runtime
    docker
    docker-compose

    # Etapa 12 — Maintenance, snapshots, backups & useful add-ons
    snapper
    restic
    smartmontools
    pacman-contrib
    fzf
    fd
    zoxide
    hyprpicker
    easyeffects
    qpwgraph
)

AUR_PKGS=(
    # Etapa 04 — Cross-platform file manager requested for testing alongside Nautilus
    spacedrive-bin
    # Etapa 06 — Dynamic Material You wallpaper palette generator
    matugen-bin
    # Etapa 10 — Cross-platform local file transfer (Linux, iOS, iPadOS, macOS, Windows)
    localsend-bin
)

echo "==> [1/2] Instalando pacotes oficiais ausentes via pacman (--needed)..."
sudo pacman -S --needed "${OFFICIAL_PKGS[@]}"

if command -v yay >/dev/null 2>&1; then
    echo "==> [2/2] Instalando pacotes AUR ausentes via yay (--needed)..."
    yay -S --needed "${AUR_PKGS[@]}"
else
    echo "AVISO: yay não encontrado; pulei pacotes AUR: ${AUR_PKGS[*]}" >&2
fi

echo "==> Todos os pacotes solicitados estão instalados."

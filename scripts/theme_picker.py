# picks theme

import glob
import os
import subprocess
import sys
from pathlib import Path

if len(sys.argv) > 1:
    theme = sys.argv[1]
else:
    print("Themes:\n")
    themes_folder = Path.home() / "dotfiles/themes"
    themes = [f.relative_to(themes_folder) for f in themes_folder.iterdir()]

    for i, theme in enumerate(themes):
        print(f"{i}: {theme}")

    theme_option = int(input("\nChoose a theme: "))

    if theme_option >= len(themes) or theme_option < 0:
        print("Invalid option. Exiting.")
        sys.exit(1)

    theme = themes[theme_option]

theme_folder = Path.home() / f"dotfiles/themes/{theme}/"
configs = [c.relative_to(theme_folder) for c in theme_folder.iterdir() if c.is_dir()]

for config in configs:
    if len(sys.argv) == 1:
        confirm = input(f"Change {config}(Y/N):").lower().strip()
        if confirm != "y":
            continue

    path = Path.home() / f"dotfiles/themes/{theme}/{config}"
    for file in path.rglob("*"):
        if file.is_file():
            stow_location = Path.home() / file.relative_to(path)
            stow_location.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(["ln", "-sfn", file, stow_location], check=True)


try:
    with open(theme_folder / "wallpaper.txt") as f:
        wallpaper = f.readline().strip()
    subprocess.run(
        [
            "awww",
            "img",
            "--transition-type",
            "any",
            str(Path.home() / "dotfiles/wallpapers" / f"{wallpaper}"),
        ],
        stdout=subprocess.DEVNULL,
        check=True,
    )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Wallpaper not updated: {e}")

try:
    subprocess.run(
        ["systemctl", "--user", "restart", "waybar"],
        stdout=subprocess.DEVNULL,
        check=True,
    )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Waybar not updated: {e}")

try:
    subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, check=True)
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Hyprland not updated: {e}")

try:
    env_file = Path.home() / ".config/uwsm/env-theme"
    cursor_settings = []
    with open(env_file) as f:
        for line in f:
            key_value = line.strip().split(" ", 1)[1]
            key, value = key_value.split("=", 1)
            cursor_settings.append(value.strip())

    subprocess.run(
        ["hyprctl", "setcursor", cursor_settings[0], cursor_settings[1]],
        stdout=subprocess.DEVNULL,
        check=True,
    )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Cursor not updated: {e}")

try:
    subprocess.run(["nwg-look", "-a", "-x"], stdout=subprocess.DEVNULL, check=True)
    subprocess.run(["pkill", "nautilus"], stdout=subprocess.DEVNULL, check=False)
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"GTK not updated: {e}")

try:
    subprocess.run(
        ["systemctl", "--user", "restart", "swaync"],
        stdout=subprocess.DEVNULL,
        check=True,
    )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Swaync not updated: {e}")

try:
    spotify_running = (
        subprocess.run(
            ["pgrep", "-x", "spotify"], capture_output=True, check=False
        ).returncode
        == 0
    )
    if spotify_running:
        subprocess.run(["spicetify", "apply"], stdout=subprocess.DEVNULL, check=True)
    else:
        subprocess.run(
            ["spicetify", "apply", "-n"], stdout=subprocess.DEVNULL, check=True
        )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Spotify not updated: {e}")

runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
sockets = (
    glob.glob(f"{runtime_dir}/nvim-*.sock")
    + glob.glob(f"{runtime_dir}/nvim.*/0")
    + glob.glob(f"/tmp/nvim*.sock")
)
for socket in sockets:
    try:
        subprocess.run(
            [
                "nvim",
                "--server",
                socket,
                "--remote-send",
                '<CMD>lua package.loaded["nvconfig"] = nil; package.loaded["chadrc"] = nil; require("base46").load_all_highlights()<CR> ',
            ],
            timeout=3,
            check=False,
        )
        print(socket)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        pass

try:
    subprocess.run(
        [
            "nvim",
            "--headless",
            "-c",
            'lua require("base46").load_all_highlights()',
            "-c",
            "qa",
        ],
        check=True,
    )
except (FileNotFoundError, subprocess.CalledProcessError) as e:
    print(f"Neovim not updated: {e}")

subprocess.run(["pkill", "-USR1", "kitty"], check=False)

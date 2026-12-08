#!/usr/bin/env python3
"""Enforce a maximum of 4 tiled windows per Hyprland workspace.

When a 5th window opens (or is moved) onto a full workspace, it is
automatically moved to the next workspace with available space (< 4).
"""

import json
import os
import socket
import subprocess
import sys

MAX_WINDOWS = 4


def get_clients() -> list[dict]:
    res = subprocess.run(
        ["hyprctl", "clients", "-j"],
        capture_output=True,
        text=True,
    )
    if res.returncode != 0 or not res.stdout.strip():
        return []
    try:
        return json.loads(res.stdout)
    except json.JSONDecodeError:
        return []


def count_tiled_per_ws(clients: list[dict]) -> dict[int, int]:
    counts: dict[int, int] = {}
    for c in clients:
        if not c.get("mapped", False) or c.get("floating", False):
            continue
        ws_id = c.get("workspace", {}).get("id", -1)
        if ws_id >= 1:
            counts[ws_id] = counts.get(ws_id, 0) + 1
    return counts


def find_target_ws(counts: dict[int, int], from_ws: int) -> int | None:
    order = list(range(from_ws + 1, 11)) + list(range(1, from_ws))
    for ws in order:
        if counts.get(ws, 0) < MAX_WINDOWS:
            return ws
    return None


def handle_window(addr_hex: str) -> None:
    addr = addr_hex if addr_hex.startswith("0x") else f"0x{addr_hex}"
    clients = get_clients()
    win = next((c for c in clients if c.get("address", "").lower() == addr.lower()), None)
    if not win or win.get("floating", False) or not win.get("mapped", False):
        return

    ws_id = win.get("workspace", {}).get("id", -1)
    if ws_id < 1:
        return

    counts = count_tiled_per_ws(clients)
    if counts.get(ws_id, 0) <= MAX_WINDOWS:
        return

    target = find_target_ws(counts, ws_id)
    if target is None:
        return

    subprocess.run(
        ["hyprctl", "dispatch", "movetoworkspace", f"{target},address:{addr}"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    subprocess.Popen(
        [
            "notify-send",
            "-a",
            "Hyprland",
            f"Workspace {ws_id} cheio (máx. {MAX_WINDOWS})",
            f"Janela movida para o workspace {target}.",
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main() -> int:
    runtime = os.environ.get("XDG_RUNTIME_DIR", "")
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    sock_path = os.path.join(runtime, "hypr", sig, ".socket2.sock")
    if not os.path.exists(sock_path):
        print(f"Hyprland socket2 not found: {sock_path}", file=sys.stderr)
        return 1

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(sock_path)
        buf = ""
        while True:
            chunk = s.recv(4096)
            if not chunk:
                break
            buf += chunk.decode("utf-8", errors="replace")
            while "\n" in buf:
                line, buf = buf.split("\n", 1)
                if line.startswith("openwindow>>") or line.startswith("movewindow>>"):
                    payload = line.split(">>", 1)[1]
                    addr = payload.split(",", 1)[0].strip()
                    if addr:
                        handle_window(addr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

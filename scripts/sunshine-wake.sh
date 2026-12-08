#!/usr/bin/env bash
# Religa o monitor (DPMS) quando um cliente Moonlight conecta, inclusive ao retomar a sessao.
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

wake() {
    local sig
    sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n1)
    [ -n "$sig" ] || return 1
    HYPRLAND_INSTANCE_SIGNATURE="$sig" hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })'
}

watch_clients() {
    while IFS= read -r line; do
        case "$line" in
            *"CLIENT CONNECTED"*) echo "cliente conectado: religando monitor"; wake || echo "falha ao religar" ;;
        esac
    done
}

case "${1:-}" in
    --stdin) watch_clients ;;
    *) journalctl --user -u sunshine.service -f -n 0 -o cat | watch_clients ;;
esac

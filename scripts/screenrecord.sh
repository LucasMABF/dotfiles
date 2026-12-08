#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-full}"
DIR="${HOME}/Videos/recordings"
mkdir -p "$DIR"

if pgrep -x wf-recorder >/dev/null 2>&1; then
    pkill -SIGINT -x wf-recorder
    notify-send "Gravação de Tela" "Gravação salva em ~/Videos/recordings" 2>/dev/null || true
    exit 0
fi

FILE="${DIR}/recording_$(date +%Y-%m-%d_%H-%M-%S).mp4"
export LIBVA_DRIVER_NAME=iHD

CODEC_ARGS=(-c libx264 -p preset=ultrafast)
if [[ -e /dev/dri/renderD128 ]] && vainfo --display drm --device /dev/dri/renderD128 >/dev/null 2>&1; then
    CODEC_ARGS=(-c h264_vaapi -d /dev/dri/renderD128)
fi

case "$MODE" in
    full)
        OUT="$(hyprctl monitors -j | python3 -c 'import sys,json; ms=json.load(sys.stdin); print(next((m["name"] for m in ms if m.get("focused")), ms[0]["name"]))')"
        notify-send "Gravação de Tela" "Gravando $OUT (aperte o atalho novamente para parar)" 2>/dev/null || true
        nohup wf-recorder -o "$OUT" "${CODEC_ARGS[@]}" -f "$FILE" >/tmp/wf-recorder.log 2>&1 </dev/null &
        disown
        ;;
    region)
        GEOM="$(slurp)" || exit 0
        [[ -z "$GEOM" ]] && exit 0
        notify-send "Gravação de Tela" "Gravando região (aperte o atalho novamente para parar)" 2>/dev/null || true
        nohup wf-recorder -g "$GEOM" "${CODEC_ARGS[@]}" -f "$FILE" >/tmp/wf-recorder.log 2>&1 </dev/null &
        disown
        ;;
    *)
        echo "Usage: $0 [full|region]" >&2
        exit 1
        ;;
esac

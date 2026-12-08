#!/usr/bin/env bash
set -euo pipefail

# restic-backup-verify.sh — Reproducible encrypted Restic backup + isolated restore & byte-level diff test.
# Usage:
#   restic-backup-verify.sh --self-test             # Runs a complete isolated local backup + restore + diff verification
#   RESTIC_REPOSITORY=... restic-backup-verify.sh   # Backs up arch_dotfiles & vaultwarden-backups to configured repo

if ! command -v restic >/dev/null 2>&1; then
    echo "ERRO: restic não está instalado. Execute ~/arch_dotfiles/scripts/install-missing-packages.sh primeiro." >&2
    exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO="$(cd -- "${SCRIPT_DIR}/.." && pwd -P)"

if [[ "${1:-}" == "--self-test" ]]; then
    TMP_WORK="$(mktemp -d "${TMPDIR:-/tmp}/restic-selftest.XXXXXX")"
    cleanup() {
        rm -rf "${TMP_WORK}"
    }
    trap cleanup EXIT

    export RESTIC_REPOSITORY="${TMP_WORK}/repo"
    export RESTIC_PASSWORD="ephemeral-selftest-only-not-a-real-secret"
    SRC_DIR="${TMP_WORK}/source"
    RST_DIR="${TMP_WORK}/restored"
    mkdir -p "${SRC_DIR}" "${RST_DIR}"

    cp -a "${REPO}/manifests" "${REPO}/README.md" "${SRC_DIR}/"
    restic init >/dev/null
    restic backup "${SRC_DIR}" >/dev/null
    restic check >/dev/null
    restic restore latest --target "${RST_DIR}" >/dev/null
    diff -ru "${SRC_DIR}" "${RST_DIR}${SRC_DIR}"
    echo "OK: Teste real de backup criptografado + check + restauração + diff (restic) aprovado."
    exit 0
fi

if [[ -z "${RESTIC_REPOSITORY:-}" ]]; then
    echo "Defina RESTIC_REPOSITORY (ex.: /run/media/$USER/BackupDrive/restic-arch) e RESTIC_PASSWORD_FILE." >&2
    exit 1
fi

TARGETS=("${REPO}")
[[ -d "${HOME}/.local/state/vaultwarden-backups" ]] && TARGETS+=("${HOME}/.local/state/vaultwarden-backups")
[[ -d "${HOME}/Documents" ]] && TARGETS+=("${HOME}/Documents")

restic backup --exclude-caches --exclude="*.mp4" --exclude="*.mkv" "${TARGETS[@]}"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
restic check

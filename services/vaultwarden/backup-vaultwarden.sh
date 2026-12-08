#!/usr/bin/env bash
set -euo pipefail

# backup-vaultwarden.sh — Consistent hot backup of Vaultwarden SQLite + attachments + RSA keys.
# Stores backups outside the Git repository with 0700 permissions.

VW_DATA_DIR="${VW_DATA_DIR:-${HOME}/.local/share/vaultwarden/data}"
BACKUP_ROOT="${VW_BACKUP_ROOT:-${HOME}/.local/state/vaultwarden-backups}"
STAMP="$(date +%Y%m%d-%H%M%S)"
DEST="${BACKUP_ROOT}/vw-backup-${STAMP}"

if [[ ! -f "${VW_DATA_DIR}/db.sqlite3" ]]; then
    echo "ERRO: Banco SQLite não encontrado em ${VW_DATA_DIR}/db.sqlite3" >&2
    exit 1
fi

umask 077
mkdir -p "${DEST}"

if command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 "${VW_DATA_DIR}/db.sqlite3" ".backup '${DEST}/db.sqlite3'"
elif command -v python3 >/dev/null 2>&1; then
    python3 - "${VW_DATA_DIR}/db.sqlite3" "${DEST}/db.sqlite3" <<'PY'
import sqlite3, sys
src = sqlite3.connect(sys.argv[1])
dst = sqlite3.connect(sys.argv[2])
with dst:
    src.backup(dst)
dst.close()
src.close()
PY
fi

for item in attachments sends rsa_key.pem rsa_key.pub.pem config.json; do
    if [[ -e "${VW_DATA_DIR}/${item}" ]]; then
        cp -a "${VW_DATA_DIR}/${item}" "${DEST}/"
    fi
done

tar -C "${BACKUP_ROOT}" -czf "${DEST}.tar.gz" "vw-backup-${STAMP}"
rm -rf "${DEST}"
chmod 600 "${DEST}.tar.gz"
echo "OK: Backup consistente criado em ${DEST}.tar.gz"

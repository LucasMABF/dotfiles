#!/usr/bin/env bash
set -euo pipefail

# verify-restore.sh — Non-destructive isolated restore & integrity verification of a Vaultwarden backup.
# Never overwrites the live production data directory.

ARCHIVE="${1:-}"
BACKUP_ROOT="${VW_BACKUP_ROOT:-${HOME}/.local/state/vaultwarden-backups}"

if [[ -z "${ARCHIVE}" ]]; then
    ARCHIVE="$(ls -1t "${BACKUP_ROOT}"/vw-backup-*.tar.gz 2>/dev/null | head -n 1 || true)"
fi

if [[ -z "${ARCHIVE}" || ! -f "${ARCHIVE}" ]]; then
    echo "ERRO: Nenhum arquivo de backup encontrado para validar." >&2
    exit 1
fi

TMP_RESTORE="$(mktemp -d "${TMPDIR:-/tmp}/vw-restore-verify.XXXXXX")"
cleanup() {
    rm -rf "${TMP_RESTORE}"
}
trap cleanup EXIT

tar -C "${TMP_RESTORE}" -xzf "${ARCHIVE}"
DB_FILE="$(find "${TMP_RESTORE}" -name 'db.sqlite3' | head -n 1)"

if [[ -z "${DB_FILE}" || ! -f "${DB_FILE}" ]]; then
    echo "FALHA: db.sqlite3 ausente dentro do backup extraído!" >&2
    exit 1
fi

python3 - "${DB_FILE}" <<'PY'
import sqlite3, sys
conn = sqlite3.connect(sys.argv[1])
cur = conn.cursor()
res = cur.execute("PRAGMA integrity_check;").fetchall()
assert res == [("ok",)], f"Falha de integridade SQLite: {res}"
tables = {r[0] for r in cur.execute("SELECT name FROM sqlite_master WHERE type='table';").fetchall()}
print(f"OK: SQLite PRAGMA integrity_check = ok | Tabelas encontradas: {len(tables)}")
conn.close()
PY

echo "OK: Restauração isolada validada com sucesso a partir de $(basename "${ARCHIVE}")."

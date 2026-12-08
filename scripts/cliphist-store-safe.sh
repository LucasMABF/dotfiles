#!/usr/bin/env bash
set -euo pipefail

# cliphist-store-safe.sh — Wrapper for `wl-paste --type text --watch`
# Avoids storing high-risk plaintext secrets (private keys, API tokens, JWTs,
# AWS keys, ADMIN_TOKENs, unencrypted Bitwarden exports) in persistent cliphist DB.

PAYLOAD="$(cat)"
[[ -z "${PAYLOAD}" ]] && exit 0

# Filter high-risk secret signatures without logging payload content anywhere
if python3 -c '
import re, sys
text = sys.stdin.read()
patterns = [
    r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----",
    r"\bADMIN_TOKEN\s*=\s*\S{12,}",
    r"\b(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{24,}\b",
    r"\bgithub_pat_[A-Za-z0-9_]{30,}\b",
    r"\bsk-(proj-|ant-|live-)?[A-Za-z0-9_-]{24,}\b",
    r"\bAKIA[0-9A-Z]{16}\b",
    r"\beyJ[A-Za-z0-9_-]{15,}\.eyJ[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\b",
    r"\"encrypted\"\s*:\s*false[\s\S]{0,400}\"login\"\s*:",
]
for pat in patterns:
    if re.search(pat, text):
        sys.exit(10)
sys.exit(0)
' <<<"${PAYLOAD}"; then
    printf '%s' "${PAYLOAD}" | cliphist store
else
    # Sensitive pattern matched: keep in volatile Wayland clipboard only, skip persistent DB
    exit 0
fi

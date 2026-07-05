#!/usr/bin/env bash
set -euo pipefail
# papervpn open cursor — launch Cursor IDE via local PaperVPN proxy

_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PAPERVPN_ROOT="$(cd "${_SCRIPT_DIR}/.." && pwd -P)"
CONFIG_PY="${PAPERVPN_ROOT}/lib/config.py"

read -r HOST PORT < <(python3 "${CONFIG_PY}" mixed 2>/dev/null || echo "127.0.0.1 12334")

export HTTP_PROXY="http://${HOST}:${PORT}"
export HTTPS_PROXY="http://${HOST}:${PORT}"
export ALL_PROXY="socks5h://${HOST}:${PORT}"
export NO_PROXY="localhost,127.0.0.1,::1"

python3 "${CONFIG_PY}" port-open || {
  echo "ERROR: proxy not listening at ${HOST}:${PORT} — run: papervpn on" >&2
  exit 5
}

[[ "${1:-}" == "--print-env" ]] && {
  echo "HTTP_PROXY=${HTTP_PROXY}"
  echo "HTTPS_PROXY=${HTTPS_PROXY}"
  echo "ALL_PROXY=${ALL_PROXY}"
  exit 0
}
[[ "${1:-}" == "--" ]] && shift

CURSOR_BIN=""
for c in cursor cursor-appimage; do
  command -v "${c}" >/dev/null 2>&1 && CURSOR_BIN="$(command -v "${c}")" && break
done
[[ -n "${CURSOR_BIN}" ]] || { echo "ERROR: cursor not found in PATH" >&2; exit 4; }

exec "${CURSOR_BIN}" "$@"

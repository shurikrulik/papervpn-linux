#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn env

Print shell exports for the local mixed proxy (source in your shell):
  eval "\$(papervpn env)"
EOF
}

[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
[[ $# -eq 0 ]] || { echo "ERROR: unexpected argument: $1" >&2; exit 2; }

if [[ ! -s "${PAPERVPN_CURRENT_CFG}" ]]; then
  echo "echo 'ERROR: run papervpn setup first' >&2" >&2
  exit 1
fi

read -r HOST PORT < <(pvpn_read_mixed)
cat <<EOF
export HTTP_PROXY="http://${HOST}:${PORT}"
export HTTPS_PROXY="http://${HOST}:${PORT}"
export ALL_PROXY="socks5h://${HOST}:${PORT}"
export NO_PROXY="localhost,127.0.0.1,::1"
EOF

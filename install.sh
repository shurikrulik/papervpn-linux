#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
BIN="${HOME}/.local/bin"

usage() {
  cat <<EOF
Install PaperVPN Linux CLI to ~/.local/bin

Usage:
  ./install.sh [--link-compat]

Options:
  --link-compat   Also symlink vpn-on, vpn-off, vpn-status (legacy names)
EOF
}

LINK_COMPAT=0
[[ "${1:-}" == "--link-compat" ]] && LINK_COMPAT=1
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
[[ $# -le 1 ]] || { echo "ERROR: unknown argument" >&2; usage >&2; exit 2; }

mkdir -p "${BIN}"
ln -sf "${ROOT}/papervpn" "${BIN}/papervpn"
chmod +x "${ROOT}/papervpn" "${ROOT}"/cmd/*.sh "${ROOT}"/extras/*.sh 2>/dev/null || true

if [[ "${LINK_COMPAT}" == "1" ]]; then
  for name in vpn-on vpn-off vpn-status launch_youtube_vpn_chrome.sh launch_cursor_papervpn.sh papervpn-proxy-env.sh; do
    ln -sf "${ROOT}/${name}" "${BIN}/${name}"
  done
  echo "Legacy symlinks: vpn-on, vpn-off, vpn-status, launch_*"
fi

echo "Installed: ${BIN}/papervpn"
echo "Next: papervpn setup \"<subscription_url>\""
echo "      papervpn on"

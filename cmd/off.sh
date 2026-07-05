#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn off

Stop and disable hiddifycli.service (user systemd).
Does not touch work WireGuard (${PAPERVPN_WORK_WG_IF}).
EOF
}

[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
[[ $# -eq 0 ]] || { echo "ERROR: unexpected argument: $1" >&2; exit 2; }

if ! pvpn_systemd_user_ok; then
  pvpn_err "user systemd not available"
  exit 3
fi

pvpn_hdr "Stopping PaperVPN"
systemctl --user daemon-reload >/dev/null 2>&1 || true
systemctl --user disable --now "${PAPERVPN_HIDDIFY_SERVICE}" >/dev/null 2>&1 || true
pvpn_ok "hiddify disabled and stopped"

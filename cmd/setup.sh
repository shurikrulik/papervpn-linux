#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn setup <subscription_or_vless_uri>

First-time install: HiddifyCli + systemd service + smoke test.
EOF
}

URL="${1:-}"
[[ "${URL}" == "-h" || "${URL}" == "--help" ]] && { usage; exit 0; }
[[ -n "${URL}" ]] || { echo "ERROR: missing subscription/URI" >&2; usage >&2; exit 2; }
shift || true
[[ $# -eq 0 ]] || { echo "ERROR: unexpected argument: $1" >&2; exit 2; }

pvpn_banner "papervpn setup"
"${PAPERVPN_ROOT}/cmd/apply.sh" "${URL}" || exit 4
"${PAPERVPN_ROOT}/cmd/doctor.sh" --rounds 3 || exit 8
pvpn_ok "setup complete — use: papervpn on"

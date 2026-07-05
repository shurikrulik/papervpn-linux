#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn on [--keep-work-vpn] [--no-smoke] [--no-color] [--rounds N]

Bring up PaperVPN (Hiddify local proxy):
  - Optionally down work WireGuard (${PAPERVPN_WORK_WG_IF})
  - Refresh subscription / apply config
  - Restart hiddifycli.service and verify tunnel
  - Run doctor + status (unless --no-smoke)
EOF
}

ROUNDS=3
DO_SMOKE=1
PAPERVPN_DOWN_WORK_WG=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --keep-work-vpn) PAPERVPN_DOWN_WORK_WG=0; shift ;;
    --no-smoke) DO_SMOKE=0; shift ;;
    --no-color) export PAPERVPN_NO_COLOR=1; shift ;;
    --rounds) ROUNDS="${2:-}"; shift 2 ;;
    *) pvpn_err "unknown option: $1"; usage >&2; exit 2 ;;
  esac
done

TOT=$((DO_SMOKE ? 4 : 3))
STEP=1

pvpn_banner "papervpn on"
pvpn_phase "${STEP}" "${TOT}" "Preflight"
if [[ ! -s "${PAPERVPN_CONFIG_FILE}" && ! -s "${PAPERVPN_SUBSCRIPTION_FILE}" ]]; then
  pvpn_err "no config — run: papervpn setup \"<subscription_url>\""
  exit 6
fi
pvpn_ok "config found"
STEP=$((STEP + 1))

pvpn_phase "${STEP}" "${TOT}" "Apply & start proxy"
APPLY_ARGS=(--no-smoke-test)
[[ "${PAPERVPN_DOWN_WORK_WG}" == "1" ]] && APPLY_ARGS+=(--down-work-vpn)
"${PAPERVPN_ROOT}/cmd/apply.sh" "${APPLY_ARGS[@]}" || exit 4
STEP=$((STEP + 1))

if [[ "${DO_SMOKE}" == "1" ]]; then
  pvpn_phase "${STEP}" "${TOT}" "Diagnostics"
  "${PAPERVPN_ROOT}/cmd/doctor.sh" --rounds "${ROUNDS}" || exit 8
  STEP=$((STEP + 1))
fi

pvpn_phase "${STEP}" "${TOT}" "Ready"
pvpn_ok "PaperVPN proxy is up"
pvpn_sub "YouTube:  papervpn open youtube"
pvpn_sub "Cursor:   papervpn open cursor"
pvpn_sub "Shell:    eval \"\$(papervpn env)\""

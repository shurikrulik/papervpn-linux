#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

INSTALLER="${PAPERVPN_ROOT}/cmd/install-hiddify.sh"
INPUT=""
DO_SMOKE_TEST=1
REFRESH_SUB=0

usage() {
  cat <<EOF
Usage: papervpn apply [options] ["<subscription_or_vless_uri>"]

Options:
  --down-work-vpn       Bring down work WireGuard before apply
  --no-smoke-test       Skip doctor smoke test after apply
  --refresh-subscription Prefer papervpn.subscription over papervpn.config
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --no-smoke-test) DO_SMOKE_TEST=0; shift ;;
    --refresh-subscription) REFRESH_SUB=1; shift ;;
    --down-work-vpn|--auto-down-work-vpn|--auto-down-work-wg) PAPERVPN_DOWN_WORK_WG=1; shift ;;
    -*)
      pvpn_err "unknown option: $1"
      usage >&2
      exit 2
      ;;
    *)
      [[ -z "${INPUT}" ]] || { pvpn_err "unexpected extra argument: $1"; exit 2; }
      INPUT="$1"
      shift
      ;;
  esac
done

[[ "${PAPERVPN_PREFER_SUBSCRIPTION:-0}" == "1" ]] && REFRESH_SUB=1

if [[ -z "${INPUT}" ]]; then
  INPUT="$(pvpn_resolve_saved_input "${REFRESH_SUB}" || true)"
fi
[[ -n "${INPUT}" ]] || { pvpn_err "missing subscription/URI"; usage >&2; exit 2; }

if [[ "${INPUT}" =~ ^https?:// ]]; then
  printf '%s\n' "${INPUT}" > "${PAPERVPN_SUBSCRIPTION_FILE}"
  chmod 600 "${PAPERVPN_SUBSCRIPTION_FILE}" 2>/dev/null || true
  pvpn_note "using subscription URL"
elif [[ "${INPUT}" =~ ^(vless|vmess|trojan|ss|hysteria2|tuic):// ]]; then
  printf '%s\n' "${INPUT}" > "${PAPERVPN_CONFIG_FILE}"
  chmod 600 "${PAPERVPN_CONFIG_FILE}" 2>/dev/null || true
  pvpn_note "using vless/config URI"
fi

pvpn_reapply_subscription() {
  local sub
  sub="$(head -n1 "${PAPERVPN_SUBSCRIPTION_FILE}" 2>/dev/null | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  [[ -n "${sub}" && "${sub}" =~ ^https?:// ]] || return 1
  pvpn_hdr "Fetching fresh node from subscription"
  rm -f "${PAPERVPN_CURRENT_CFG}" 2>/dev/null || true
  PAPERVPN_INSTALL_NO_AUTOSTART=1 "${INSTALLER}" "${sub}" || return 1
  pvpn_hiddify_restart || true
}

pvpn_ensure_tunnel() {
  local host="$1" port="$2"
  if pvpn_proxy_smoke_retries "${host}" "${port}"; then
    pvpn_ok "tunnel OK (google generate_204)"
    return 0
  fi
  pvpn_warn "proxy port open but tunnel failed"
  if [[ -s "${PAPERVPN_SUBSCRIPTION_FILE}" ]] && pvpn_reapply_subscription; then
    pvpn_wait_for_proxy "${host}" "${port}" && pvpn_proxy_smoke_retries "${host}" "${port}" 3 2 && {
      pvpn_ok "tunnel OK after subscription refresh"
      return 0
    }
  fi
  if pvpn_work_wg_present; then
    PAPERVPN_DOWN_WORK_WG=1
    pvpn_maybe_down_work_wg
    pvpn_hiddify_hard_restart
    pvpn_wait_for_proxy "${host}" "${port}" && pvpn_proxy_smoke_retries "${host}" "${port}" 3 2 && {
      pvpn_ok "tunnel OK after work WG down"
      return 0
    }
  fi
  pvpn_hiddify_hard_restart
  pvpn_wait_for_proxy "${host}" "${port}" && pvpn_proxy_smoke_retries "${host}" "${port}" 2 2 && {
    pvpn_ok "tunnel OK after hard restart"
    return 0
  }
  read -r up_host up_port < <(pvpn_read_upstream)
  pvpn_err "tunnel still failing"
  [[ -n "${up_host}" ]] && pvpn_note "upstream: ${up_host}:${up_port}"
  pvpn_note "refresh subscription in ${PAPERVPN_SUBSCRIPTION_FILE}"
  return 1
}

[[ -x "${INSTALLER}" ]] || { pvpn_err "missing ${INSTALLER}"; exit 3; }

pvpn_work_wg_status
pvpn_maybe_down_work_wg

pvpn_hdr "Installing / updating HiddifyCli"
pvpn_ensure_lo_ipv6 || pvpn_warn "could not enable lo IPv6 (may need sudo)"
rm -f "${PAPERVPN_CURRENT_CFG}" 2>/dev/null || true
PAPERVPN_INSTALL_NO_AUTOSTART=1 "${INSTALLER}" "${INPUT}"

if pvpn_systemd_user_ok; then
  systemctl --user daemon-reload >/dev/null 2>&1 || true
  systemctl --user enable --now "${PAPERVPN_HIDDIFY_SERVICE}" >/dev/null 2>&1 || true
  pvpn_hiddify_restart
  pvpn_ok "service restarted"
fi

read -r MIX_HOST MIX_PORT < <(pvpn_read_mixed)
pvpn_wait_for_proxy "${MIX_HOST}" "${MIX_PORT}" || {
  pvpn_err "proxy not listening on ${MIX_HOST}:${MIX_PORT}"
  exit 4
}

pvpn_ensure_tunnel "${MIX_HOST}" "${MIX_PORT}" || exit 4

if [[ "${DO_SMOKE_TEST}" == "1" ]]; then
  "${PAPERVPN_ROOT}/cmd/doctor.sh" --no-fix --rounds 2 || true
fi

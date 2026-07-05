#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn doctor [--rounds N] [--no-fix] [--open-youtube]

Diagnose and auto-fix common PaperVPN / Hiddify issues.
EOF
}

ROUNDS=3
DO_FIX=1
OPEN_YT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --rounds) ROUNDS="${2:-}"; shift 2 ;;
    --no-fix) DO_FIX=0; shift ;;
    --open-youtube) OPEN_YT=1; shift ;;
    *) echo "ERROR: unknown arg: $1" >&2; exit 2 ;;
  esac
done

pvpn_work_wg_status

[[ -s "${PAPERVPN_CURRENT_CFG}" ]] || {
  echo "ERROR: missing ${PAPERVPN_CURRENT_CFG}" >&2
  echo "Fix: papervpn setup \"<subscription_url>\"" >&2
  exit 3
}

read -r PROXY_HOST PROXY_PORT < <(pvpn_read_mixed)
read -r UPSTREAM_HOST UPSTREAM_PORT < <(pvpn_read_upstream)

echo "==> Local proxy: ${PROXY_HOST}:${PROXY_PORT}"
[[ -n "${UPSTREAM_HOST}" ]] && echo "==> Upstream: ${UPSTREAM_HOST}:${UPSTREAM_PORT}"
echo

if [[ -n "${UPSTREAM_HOST}" ]] && pvpn_have ip; then
  echo "==> Route to upstream"
  ip route get "${UPSTREAM_HOST}" 2>/dev/null || true
  echo
fi

if [[ "${DO_FIX}" == "1" ]]; then
  pvpn_ensure_lo_ipv6 && echo "ok: lo IPv6 checked" || true
  if pvpn_systemd_user_ok; then
    systemctl --user enable "${PAPERVPN_HIDDIFY_SERVICE}" >/dev/null 2>&1 || true
    pvpn_hiddify_restart || true
    sleep 1
    systemctl --user is-active "${PAPERVPN_HIDDIFY_SERVICE}" >/dev/null 2>&1 && echo "ok: ${PAPERVPN_HIDDIFY_SERVICE} active" || echo "WARN: service not active"
    echo
  fi
fi

pvpn_port_open || { echo "ERROR: proxy port not reachable" >&2; exit 5; }
echo "ok: proxy port reachable"
echo

PROXY_SOCKS5H="socks5h://${PROXY_HOST}:${PROXY_PORT}"
if pvpn_have curl; then
  echo "==> Quick proxy tests"
  set +e
  curl -fsS --max-time 20 --proxy "${PROXY_SOCKS5H}" https://www.google.com/generate_204 >/dev/null; RC_G=$?
  curl -fsS --max-time 25 --proxy "${PROXY_SOCKS5H}" https://www.youtube.com/generate_204 >/dev/null; RC_Y=$?
  curl -fsS --max-time 25 --proxy "${PROXY_SOCKS5H}" https://ifconfig.co/ip >/dev/null; RC_I=$?
  set -e
  echo "proxy google:  $([[ ${RC_G} -eq 0 ]] && echo OK || echo FAIL)"
  echo "proxy youtube: $([[ ${RC_Y} -eq 0 ]] && echo OK || echo FAIL)"
  echo "proxy ip:      $([[ ${RC_I} -eq 0 ]] && echo OK || echo FAIL)"
  echo
  PROXY_TUNNEL_OK=1
  [[ ${RC_G} -eq 0 && ${RC_Y} -eq 0 && ${RC_I} -eq 0 ]] || PROXY_TUNNEL_OK=0
  if [[ "${PROXY_TUNNEL_OK}" != "1" ]]; then
    echo "==> Diagnosis"
    [[ -s "${PAPERVPN_HLOG}" ]] && tail -n 120 "${PAPERVPN_HLOG}" | grep -E "closed pipe|i/o timeout|dial tcp" | tail -n 8 || true
    echo
    echo "Likely fix: refresh subscription → papervpn setup \"<url>\" or papervpn on"
    echo
  fi
else
  PROXY_TUNNEL_OK=1
fi

echo "==> Status summary"
PAPERVPN_ROOT="${PAPERVPN_ROOT}" "${PAPERVPN_ROOT}/cmd/status.sh" --rounds "${ROUNDS}" || true
echo

[[ "${PROXY_TUNNEL_OK}" == "1" ]] || exit 8

if [[ "${OPEN_YT}" == "1" ]]; then
  exec "${PAPERVPN_ROOT}/cmd/open-youtube.sh" "https://www.youtube.com/"
fi

echo "==> Done"

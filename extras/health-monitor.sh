#!/usr/bin/env bash
set -euo pipefail
# Optional background health monitor for hiddifycli.service — see README.

STATE_DIR="${HOME}/.local/state/hiddifycli"
LOG_DIR="${STATE_DIR}/diagnostics"
LOG_FILE="${LOG_DIR}/vpn-health-monitor.log"
PID_FILE="${STATE_DIR}/vpn-health-monitor.pid"
CONFIG_PY="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/config.py"

mkdir -p "${LOG_DIR}"

ts() { date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date; }
log() { printf '%s %s\n' "$(ts)" "$*" | tee -a "${LOG_FILE}" >/dev/null; }

HIDDIFY_SERVICE="hiddifycli.service"
INTERVAL_SEC="${VPN_HEALTH_INTERVAL_SEC:-20}"
TIMEOUT="${VPN_HEALTH_TIMEOUT:-18}"
MIN_AVAIL="${VPN_HEALTH_MIN_AVAIL:-0.8}"
FAIL_STREAK_TO_RESTART="${VPN_HEALTH_FAIL_STREAK_TO_RESTART:-2}"
BACKOFF_MAX_SEC="${VPN_HEALTH_BACKOFF_MAX_SEC:-180}"

write_pid() { echo "$$" > "${PID_FILE}" 2>/dev/null || true; }
cleanup() {
  pkill -P "$$" >/dev/null 2>&1 || true
  rm -f "${PID_FILE}" >/dev/null 2>&1 || true
  log "stopped"
}
trap cleanup EXIT INT TERM

have_systemctl_user() {
  command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1
}

ensure_lo_ipv6() {
  [[ -r /proc/sys/net/ipv6/conf/lo/disable_ipv6 ]] || return 0
  [[ "$(</proc/sys/net/ipv6/conf/lo/disable_ipv6)" == "1" ]] || return 0
  log "fix: enabling IPv6 on loopback (lo)"
  sudo -n sysctl -w net.ipv6.conf.lo.disable_ipv6=0 >/dev/null 2>&1 || true
}

restart_vpn() {
  ensure_lo_ipv6
  if have_systemctl_user; then
    log "action: systemctl --user restart ${HIDDIFY_SERVICE}"
    systemctl --user restart "${HIDDIFY_SERVICE}" >/dev/null 2>&1 || true
  fi
}

proxy_accepting() {
  python3 "${CONFIG_PY}" port-open 2>/dev/null
}

get_proxy() {
  read -r host port < <(python3 "${CONFIG_PY}" mixed 2>/dev/null || echo "127.0.0.1 12334")
  printf '%s:%s' "${host}" "${port}"
}

check_url() {
  local name="$1" url="$2" proxy="$3"
  local fmt='code=%{http_code} total=%{time_total}'
  local out code
  out="$(curl -sS -o /dev/null --max-time "${TIMEOUT}" --connect-timeout 15 --proxy "${proxy}" -w "${fmt}" "${url}" 2>/dev/null || true)"
  code="$(printf '%s' "${out}" | sed -n 's/.*code=\([0-9][0-9][0-9]\).*/\1/p')"
  [[ -n "${code}" ]] || code="000"
  printf '%s\t%s\n' "${name}" "${code}"
}

health_check() {
  [[ -s "${STATE_DIR}/data/current-config.json" ]] || { log "health: missing config"; return 1; }
  proxy_accepting || { log "health: proxy not accepting"; return 1; }
  local proxy_ep proxy_url
  proxy_ep="$(get_proxy)"
  proxy_url="socks5h://${proxy_ep}"

  local targets=(
    "youtube|https://www.youtube.com/generate_204"
    "cursor|https://cursor.sh/"
    "google|https://www.google.com/generate_204"
  )
  local ok=0 total=0 t name url code
  for t in "${targets[@]}"; do
    name="${t%%|*}"
    url="${t#*|}"
    total=$((total + 1))
    code="$(check_url "${name}" "${url}" "${proxy_url}" | awk -F'\t' '{print $2}')"
    [[ "${code}" != "000" ]] && ok=$((ok + 1)) || log "health: ${name} unreachable"
  done

  python3 - <<PY >/dev/null 2>&1 || return 1
ok=${ok}; total=${total}; min_avail=${MIN_AVAIL}
import sys
sys.exit(0 if total > 0 and (ok/total) >= min_avail else 1)
PY
}

write_pid
log "started interval=${INTERVAL_SEC}s min_avail=${MIN_AVAIL}"
fail_streak=0
backoff=0
sleep 3 || true

while true; do
  if have_systemctl_user && ! systemctl --user is-enabled "${HIDDIFY_SERVICE}" >/dev/null 2>&1; then
    log "vpn disabled; exiting"
    exit 0
  fi
  if health_check; then
    fail_streak=0
    backoff=0
    sleep "${INTERVAL_SEC}" || true
    continue
  fi
  fail_streak=$((fail_streak + 1))
  log "health: unhealthy streak=${fail_streak}"
  if [[ "${fail_streak}" -ge "${FAIL_STREAK_TO_RESTART}" ]]; then
    restart_vpn
    sleep 5 || true
  fi
  backoff=$((backoff + 10))
  [[ "${backoff}" -gt "${BACKOFF_MAX_SEC}" ]] && backoff="${BACKOFF_MAX_SEC}"
  sleep "${backoff}" || true
done
